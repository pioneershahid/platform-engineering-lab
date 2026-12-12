# K3s operations runbook

Connect to the control plane with `ssh ubuntu@192.168.1.89`. The following inventory commands are read-only.

```bash
sudo kubectl get nodes
sudo kubectl -n argocd get applications
sudo kubectl -n backstage get deploy,statefulset,pods,pvc
```

## Check node-local workloads after a node replacement

Read scheduling events alongside the current Pod phase and PVC binding. A historical FailedScheduling event can remain after a successful rollout. PostgreSQL and Prometheus each use a local-path volume bound to platform-control-plane and require the exact CriticalAddonsOnly=true:NoExecute toleration in their GitOps Helm values. Check the original PVC is still bound before restarting an unscheduled Pod.

```bash
sudo kubectl get pods -A --field-selector=status.phase=Pending -o wide
sudo kubectl get events -A --field-selector reason=FailedScheduling --sort-by=.lastTimestamp
sudo kubectl -n monitoring get prometheus,sts,pods,pvc -o wide
sudo kubectl -n argocd get application platform-root backstage monitoring
```

## Recover Backstage PostgreSQL scheduling

`backstage-postgresql-0` uses PVC `data-backstage-postgresql-0`. The bound `local-path` PV has node affinity for `platform-control-plane`. The worker cannot host that volume. The control-plane taint is `CriticalAddonsOnly=true:NoExecute`, so PostgreSQL needs the exact matching toleration defined under `postgresql.primary.tolerations` in the [Backstage Application](https://github.com/pioneershahid/platform-engineering-lab/blob/main/gitops/argocd/apps/backstage.yaml). Leave the PVC bound to that node. Its PV reclaim policy is `Delete`.

After the scheduling change reaches platform `main` and Argo CD reconciles it, check the existing database and portal before promoting a new image.

```bash
sudo kubectl -n argocd get application platform-root backstage
sudo kubectl -n backstage rollout status statefulset/backstage-postgresql --timeout=180s
sudo kubectl -n backstage get pod backstage-postgresql-0 -o wide
sudo kubectl -n backstage get pvc data-backstage-postgresql-0
sudo kubectl -n backstage rollout status deployment/backstage --timeout=180s
curl --fail --silent --show-error http://backstage.platform.home.arpa/.backstage/health/v1/readiness
```

If the Pod schedules but does not become Ready, check its new events and storage access before changing the image. Verify a backup while the database is healthy.

## Retire the obsolete test application

The old `test-app` Application has no resources finalizer, and its Git path was missing while three tracked resources still ran. Retire it in two separate GitOps changes. First, restore an empty Kustomize source at `gitops/applications/test-app` and set `allowEmpty: true` only on `test-app`. Wait for that Application to reach Synced and verify its three tracked resources have been pruned.

```bash
sudo kubectl -n argocd get application test-app -o jsonpath='{.status.sync.status}{" "}{.status.sync.revision}{"\n"}'
sudo kubectl -n test-app get deployment/test-app service/test-app ingress/test-app --ignore-not-found
```

Proceed when the revision matches the first retirement change and the second command has no output. In the next GitOps change remove the empty source and the Application manifest. Confirm that `platform-root` is Synced and that `sudo kubectl -n argocd get application test-app --ignore-not-found` returns no resource. Leave the namespace in place. If the workload is ever needed again, recover its reviewed manifests from Git history and restore them together with the Application.

## Promote or roll back the Backstage image

1. Grant `pioneershahid/platform-engineering-lab` **Write** access under **Package settings → Manage Actions access** for the existing `platform-backstage-app` GHCR package. [GitHub package access settings](https://docs.github.com/en/packages/learn-github-packages/configuring-a-packages-access-control-and-visibility#ensuring-workflow-access-to-your-package)
2. Merge changes under `backstage/` into `platform-engineering-lab/main`, or dispatch [Build and publish Backstage](https://github.com/pioneershahid/platform-engineering-lab/actions/workflows/backstage-image.yml) on `main`. The workflow builds from `backstage/`, publishes to `ghcr.io/pioneershahid/platform-backstage-app` and reports the `sha-<commit>` tag and registry digest.
3. The workflow pushes the tag and digest under `backstage.image` in the [Backstage Application](https://github.com/pioneershahid/platform-engineering-lab/blob/main/gitops/argocd/apps/backstage.yaml) and opens or updates the promotion PR from `delivery/backstage-image`. The repository requires **Allow GitHub Actions to create and approve pull requests** for the workflow to open the PR. The Helm source revision `2.12.0` is the chart version. [GitHub Actions settings](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository#preventing-github-actions-from-creating-or-approving-pull-requests)
4. Merge the promotion PR into `main`. The `platform-root` Application watches `gitops/argocd/apps` on that branch. It reconciles the updated Backstage Application, which deploys the pinned image.

```bash
sudo kubectl -n argocd get application platform-root backstage
sudo kubectl -n backstage rollout status deployment/backstage --timeout=120s
sudo kubectl -n backstage get deployment backstage -o jsonpath='{.spec.template.spec.containers[0].image}'
```

If the image switches TechDocs to the external builder, publish a verified site first. Add the approved `TECHDOCS_BUCKET`, `TECHDOCS_REGION`, and `TECHDOCS_S3_ENDPOINT` values to the Backstage deployment and arrange read-only access. Confirm the Docs view when testing that image.

Compare the observed digest with the PR and confirm the catalog loads at [Backstage](http://backstage.platform.home.arpa). Roll back via an approved Git revert of the image change or a PR restoring the last known-good tag and digest. Check plugin database migration compatibility before rolling back across versions. Direct edits to the Deployment can be reverted by Argo CD self-healing.

## Promote or roll back an application digest

[Application delivery](architecture.md#add-an-application) runs on GitHub-hosted Actions. A pull request or a manual dry run builds and checks the image. A publish from application `main` pushes the SHA tag to GHCR and opens a digest PR using the source repository's scoped `GITOPS_PR_TOKEN`.

Review the source commit, image digest and target file in the promotion PR. For node-service, the file is `gitops/applications/<name>/deployment.yaml`. For XApplication, it is `platform-apis/xapplication/claim/<name>.yaml`. Merge after confirming K3s can pull the GHCR package. CI has no cluster access. Argo CD follows platform `main`.

```bash
app=inventory-api
namespace=platform-apps
argocd_app=platform-api-xapplication-claim
sudo kubectl -n argocd get application "$argocd_app"
sudo kubectl -n "$namespace" rollout status deployment/"$app" --timeout=120s
sudo kubectl -n "$namespace" get deployment "$app" -o jsonpath='{.spec.template.spec.containers[*].image}'
```

For the hand-written template, set `namespace` and `argocd_app` to the application's name. Compare the observed image with the PR and check the route. For rollback, start a branch from current platform `main`, run `git revert -m 1 <promotion-merge-commit>` for a merge commit or `git revert <promotion-commit>` for a squash or single commit, and open a PR. Review the reverse image diff, merge and repeat the rollout check. Confirm the old GHCR digest still exists.

## Back up and restore PostgreSQL

The [scheduled backup design](postgresql-backup-cronjob.md) includes a suspended CronJob manifest under `docs/drafts/`. Continue to use the approved manual procedure below until a separate rollout enables and tests scheduled backups.

Backstage uses PostgreSQL 15 in StatefulSet `backstage-postgresql`, database and role `backstage`. Its 5 GiB `local-path` PVC is pinned to `platform-control-plane`. The cluster inspection found no CronJobs. No backup process is documented in Git, and an external or manual backup is unverified.

An approved backup can use the container's PostgreSQL tools and its existing credentials. Run these commands on the Ubuntu control plane. The custom-format archive contains application data. Copy it to restricted, encrypted storage outside the VM and record the Backstage image digest and PostgreSQL major version with it.

```bash
umask 077
backup=$(mktemp /tmp/backstage-pg.XXXXXXXX)
sudo kubectl -n backstage exec backstage-postgresql-0 -c postgresql -- \
  sh -ec 'PGPASSWORD="$POSTGRES_PASSWORD" pg_dump -h 127.0.0.1 -U backstage -Fc backstage' \
  > "$backup"
test -s "$backup"
sudo kubectl -n backstage exec -i backstage-postgresql-0 -c postgresql -- \
  pg_restore --list < "$backup"
sha256sum "$backup"
printf 'Backup file: %s\n' "$backup"
```

Continue only if `pg_dump` exits successfully, the file is nonempty, and `pg_restore --list` can read it. Use `scp ubuntu@192.168.1.89:/tmp/<printed-file> <private-local-directory>` from the workstation. Compare the checksum after transfer, then remove the temporary copy under the approved backup procedure. A database dump covers the `backstage` database. Preserve credentials and recreation instructions through the platform's separate secret and infrastructure recovery process.

Restore first into a disposable PostgreSQL 15 server with an empty database owned by role `backstage`. Use a PostgreSQL client compatible with the source major version and supply credentials through a protected password file or interactive prompt. Set `RESTORE_HOST` to the approved disposable host and `BACKUP_FILE` to the transferred archive. A live restore requires separate approval, a maintenance window, and a fresh backup.

```bash
pg_restore --list "$BACKUP_FILE"
pg_restore --host "$RESTORE_HOST" --username backstage \
  --dbname backstage_restore --no-owner --no-acl --exit-on-error --single-transaction "$BACKUP_FILE"
psql --host "$RESTORE_HOST" --username backstage --dbname backstage_restore -c '\dt'
```

Verify the restored schemas and start an isolated instance using the matching Backstage image before planning a production recovery. The backup and restore commands are documented for an operator to execute with approval. Execution and recovery are unverified. [PostgreSQL 15 pg_dump](https://www.postgresql.org/docs/15/app-pgdump.html) · [PostgreSQL 15 pg_restore](https://www.postgresql.org/docs/15/app-pgrestore.html)

## Diagnose Argo CD and Vault/ESO

```bash
sudo kubectl -n argocd get application platform-root aws-buckets test-app vault-config
sudo kubectl -n argocd get application test-app -o jsonpath='{.status.conditions[*].message}'
sudo kubectl -n argocd get deployment argocd-applicationset-controller
sudo kubectl get crd applicationsets.argoproj.io clusterpolicies.kyverno.io
sudo kubectl -n default get secretstore vault
sudo kubectl -n default get externalsecret demo-secret
sudo kubectl -n default describe externalsecret demo-secret
sudo kubectl -n vault get pods
```

- **Argo CD:** Compare `platform-root`'s observed Git revision with GitHub `main`. Check the child Application's source path at that revision. Live `test-app` reports `ComparisonError` because `gitops/applications/test-app` does not exist. The ApplicationSet controller was Ready and its CRD was present during inspection.
- **Vault/ESO:** The `vault` SecretStore was Ready while `ExternalSecret/demo-secret` was `Ready=False` with `SecretSyncedError`. The store uses KV v2 mount `secret`, key `demo`, property `message`. Check the managed path and token configuration with an authorized operator without printing token or secret data. A stale Kubernetes Secret or a running consumer pod can coexist with a failed refresh. The chart runs memory-backed Vault dev mode, so a restart can remove data.
- **Policy and portal:** Kyverno is installed in Audit mode. Check policy readiness with `sudo kubectl get validatingpolicies` and the Argo CD Application `platform-kyverno-audit`. The portal uses guest access and an allow-all permission policy, and its Traefik route uses HTTP.
- **PostgreSQL:** The node-local volume has no verified backup. During the release check, the PostgreSQL Pod was Pending. The control-plane node carries `CriticalAddonsOnly=true:NoExecute`, and the worker did not match the Pod's scheduling constraints. Check Pod scheduling events before promoting a new Backstage digest.

## Restore the portal and release the remaining integrations

- **Backstage release.** Recover database scheduling and verify a restorable backup before promoting the pending Backstage digest. Start with the existing digest so recovery and image rollout have separate verification and rollback points.
- **Application delivery.** Use the portfolio as the first pilot. Request XApplication in `platform-apps` with `pioneershahid/portfolio:v1` and port 80. The pilot gets a separate lab request and source-workflow PR. Use a public GHCR package and the source repo's scoped `GITOPS_PR_TOKEN`. Review the first digest PR before enabling regular promotion. The source repo and package access still need verification.
- **TechDocs.** Generate review artifacts on GitHub-hosted CI and keep the portal's local builder for now. External publishing can follow with a dedicated private `platform-backstage-techdocs` bucket, a protected LAN runner, and separate publisher and reader identities.
- **Portal access.** Use a trusted internal TLS certificate for `backstage.platform.home.arpa` and switch both application URLs to HTTPS. Configure GitHub OAuth for explicitly allowed catalog users. Verify platform-team access and a denied-user case before retiring guest sign-in and the allow-all permission policy. The certificate and OAuth app inputs must be available before rollout.
- **Vault and ESO.** Configure persistent Vault storage and recover the authorized KV entry through the operator who owns it. Verify the Vault SecretStore and `ExternalSecret/demo-secret` are both Ready before treating the demo consumer as healthy. Keep credentials and values outside Git.

## Retire the temporary live recovery overrides

During a Git publishing pause, the bootstrap Application `platform-root` can preserve a temporary Helm override by ignoring `/spec/source/helm/parameters` only on `argocd/backstage` and using `RespectIgnoreDifferences=true`. The current recovery override pins the PostgreSQL taint toleration. An image promotion during the same window can also use this field. `platform-root` excludes `test-app.yaml` because the live demo Application and its three tracked resources were removed during recovery.

Before removing these settings, bring the Git manifests at `main` into line with live intent. The Backstage Application must specify the toleration and the approved running image digest. The obsolete test-app manifest must be absent. Verify that `platform-root` sees that revision and automatically syncs it. Then remove only the temporary Backstage Helm parameters, the matching root ignore entry and sync option, and the `test-app.yaml` source exclusion. Confirm the PostgreSQL Pod remains Ready on the existing PVC and the Backstage ingress readiness check returns HTTP 200.

The emergency backup covered the main database and 14 Backstage plugin databases. The encrypted `.dump.dpapi` files in the recovery workstation profile require the same Windows account and its DPAPI key to decrypt. Treat them as a short-term recovery copy while setting up independent backup storage. Include each database when scheduling backup and restore, since a dump of only the base `backstage` database misses plugin data.
