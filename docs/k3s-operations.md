# K3s operations runbook

Connect to the control plane with `ssh ubuntu@192.168.1.89`. The following inventory commands are read-only.

```bash
sudo kubectl get nodes
sudo kubectl -n argocd get applications
sudo kubectl -n backstage get deploy,statefulset,pods,pvc
```

## Replace the K3s worker

VM `901` (`platform-worker-1`) was the Ubuntu 24.04 Proxmox agent with 2 vCPU, 2 GiB RAM and 30 GiB disk. The migration notes specify a separate host with 8 GB RAM and a 32 GB disk shared by Ubuntu and K3s. On 2026-12-11, Kubernetes reported `platform-worker-1-77e1593b` at `192.168.1.60` as Ready, running Ubuntu 26.04.1 LTS and `v1.37.3+k3s1`. It reported 4 CPUs, about 6.2 GiB memory capacity and 13.1 GiB ephemeral-storage capacity. Direct worker SSH authentication failed, so confirm the physical disk, partitions and installed RAM at the host console before budgeting more storage or memory.

The worker belongs in the infrastructure repository's [README](../README.md) and this runbook because provisioning, node credentials, scheduling and `local-path` volumes belong to K3s operations. The Backstage repository documents catalog and plugin behavior.

1. **Inventory on the server.** Run these commands over `ssh ubuntu@192.168.1.89`. Record the exact old and new names and IPs, the K3s version, labels and taints, and PV node affinity. If only the server and Ready replacement are present, skip directly to step 5.

    ```bash
    sudo kubectl get nodes -o wide
    sudo kubectl get nodes --show-labels
    sudo kubectl get nodes -o custom-columns=NAME:.metadata.name,TAINTS:.spec.taints,MEMORY:.status.allocatable.memory,DISK:.status.allocatable.ephemeral-storage
    sudo kubectl get pods -A -o wide
    sudo kubectl get pv -o custom-columns=NAME:.metadata.name,STORAGECLASS:.spec.storageClassName,CLAIM:.spec.claimRef.name,NODE-AFFINITY:.spec.nodeAffinity.required
    ```

2. **Retire the old identity if it still exists.** Set `old_node` to the exact confirmed VM 901 node name from step 1. If the old host is still running, first review PDBs, replicas, `emptyDir` data and node-local PVs, and drain it while it can respond. The drain below stops on local ephemeral data. Evacuate or back up that data before allowing any eviction. Power off the old agent before deleting its node record. If VM 901 is already permanently off, verify any bound local volume has an applicable recovery path before the deletion. Deleting its Node also removes K3s' associated node-password Secret. [K3s node registration](https://docs.k3s.io/architecture)

    ```bash
    read -r -p 'Confirmed old VM 901 Kubernetes node name: ' old_node
    sudo kubectl get node "$old_node" -o wide
    sudo kubectl get pods -A --field-selector "spec.nodeName=$old_node" -o wide
    ```

    Run the drain only if the old agent is still online. After a successful drain, shut down the old agent.

    ```bash
    sudo kubectl drain "$old_node" --ignore-daemonsets --timeout=5m
    ```

    Once the old host is permanently offline and its data dependencies have been checked, delete the confirmed Node.

    ```bash
    sudo kubectl delete node "${old_node:?Set the confirmed old node name first}"
    ```

3. **Prepare the replacement.** On the server, run `sudo k3s --version` and get the configured agent token from `/var/lib/rancher/k3s/server/agent-token` in a private terminal. Use the existing server join token if no separate agent token is configured. On `192.168.1.60`, confirm the host's default route, that TCP 6443 reaches `192.168.1.89`, and that there is no conflicting K3s service. Choose the exact server K3s version for the installation. Keep the token out of Git, transcripts and shell history. The former VM's bootstrap is in [`terraform/worker-cloud-init.yaml.tftpl`](../terraform/worker-cloud-init.yaml.tftpl). [K3s token types](https://docs.k3s.io/cli/token)

4. **Install on the replacement only when it needs joining.** Run the following in Bash over worker SSH or from its console. The silent prompt accepts the actual join token and the installer writes the service environment. `--with-node-id` gives the replacement a distinct Kubernetes name. [K3s installation and agent options](https://docs.k3s.io/quick-start) · [K3s agent CLI](https://docs.k3s.io/cli/agent)

    ```bash
    (
      set -e
      installer=$(mktemp)
      trap 'rm -f -- "$installer"' EXIT
      curl --fail --silent --show-error --location https://get.k3s.io --output "$installer"
      read -r -p 'Exact server K3s version including leading v: ' INSTALL_K3S_VERSION
      read -r -s -p 'K3s agent join token: ' K3S_TOKEN
      printf '\n'
      test -n "$INSTALL_K3S_VERSION" && test -n "$K3S_TOKEN" || exit 1
      export INSTALL_K3S_VERSION K3S_TOKEN K3S_URL=https://192.168.1.89:6443
      sudo --preserve-env=INSTALL_K3S_VERSION,K3S_URL,K3S_TOKEN sh "$installer" \
        agent --node-name platform-worker-1 --with-node-id
    )
    sudo systemctl is-active k3s-agent
    ```

5. **Verify scheduling on the server.** Find the worker at `192.168.1.60` in the first command. Check Pending pods, failed scheduling events, workload rollouts and PVCs. The current worker has no custom labels or taints. Restore a label or taint only if a workload selector or placement policy depends on it. Replace any references to the retired hostname in node selectors or affinity. Review allocatable CPU, memory and disk alongside requested resources before changing capacity assumptions. The control-plane taint limits failover, and bound `local-path` storage follows its PV's node affinity.

    ```bash
    sudo kubectl get nodes -o wide
    read -r -p 'Replacement Kubernetes node name: ' worker_node
    sudo kubectl wait --for=condition=Ready "node/$worker_node" --timeout=180s
    sudo kubectl describe node "$worker_node"
    sudo kubectl get pods -A --field-selector "spec.nodeName=$worker_node" -o wide
    sudo kubectl get pods -A --field-selector=status.phase=Pending -o wide
    sudo kubectl get events -A --field-selector reason=FailedScheduling --sort-by=.lastTimestamp
    sudo kubectl -n backstage rollout status deployment/backstage --timeout=180s
    sudo kubectl -n backstage get pods,pvc -o wide
    sudo kubectl -n argocd get application platform-root backstage
    ```

The 2026-12-11 snapshot showed both nodes Ready, no stale node or Pending pod, Backstage running on the replacement, and PostgreSQL running on `platform-control-plane` with its PVC Bound. `platform-root` and `backstage` were Synced and Healthy. The snapshot verifies the resulting placement. It does not record how the old workloads were moved.

## Promote or roll back the Backstage image

The app repository's **Build and publish Backstage** GitHub Actions workflow publishes `ghcr.io/pioneershahid/platform-backstage-app` with a `sha-<commit>` tag and reports the digest. For an approved promotion, change both the tag and digest in [the Backstage Application](../gitops/argocd/apps/backstage.yaml), review the PR, and merge it into the platform repo's `main`. The Helm source revision `2.12.0` is the chart version. Argo CD picks up the image values through `platform-root`.

```bash
sudo kubectl -n argocd get application platform-root backstage
sudo kubectl -n backstage rollout status deployment/backstage --timeout=120s
sudo kubectl -n backstage get deployment backstage -o jsonpath='{.spec.template.spec.containers[0].image}'
```

If the image switches TechDocs to the external builder, publish a verified site first. Add the approved `TECHDOCS_BUCKET`, `TECHDOCS_REGION`, and `TECHDOCS_S3_ENDPOINT` values to the Backstage deployment and arrange read-only access. Confirm the Docs view when testing that image.

Compare the observed digest with the PR and confirm the catalog loads at [Backstage](http://backstage.platform.home.arpa). Roll back via an approved Git revert of the image change or a PR restoring the last known-good tag and digest. Check plugin database migration compatibility before rolling back across versions. Direct edits to the Deployment can be reverted by Argo CD self-healing.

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
sudo kubectl -n argocd get application platform-root aws-buckets vault-config
sudo kubectl -n argocd get deployment argocd-applicationset-controller
sudo kubectl get crd applicationsets.argoproj.io
sudo kubectl -n default get secretstore vault
sudo kubectl -n default get externalsecret demo-secret
sudo kubectl -n default describe externalsecret demo-secret
sudo kubectl -n vault get pods
```

- **Argo CD.** Compare `platform-root`'s observed Git revision with GitHub `main`. Check the affected child Application's source path at that revision and inspect its `.status.conditions` for render or sync errors. The former `test-app` Application was absent in the 2026-12-11 application inventory.
- **Vault/ESO:** The `vault` SecretStore was Ready while `ExternalSecret/demo-secret` was `Ready=False` with `SecretSyncedError`. The store uses KV v2 mount `secret`, key `demo`, property `message`. Check the managed path and token configuration with an authorized operator without printing token or secret data. A stale Kubernetes Secret or a running consumer pod can coexist with a failed refresh. The chart runs memory-backed Vault dev mode, so a restart can remove data.
- **Policy and portal.** See the [Kyverno audit inventory](kyverno-audit.md) for active policy and report types. The portal route uses Traefik's HTTP `web` entrypoint. Review the portal's guest access and allow-all permission policy when adding entity views.
