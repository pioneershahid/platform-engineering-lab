# Platform Engineering Lab architecture

Developers use Backstage to request infrastructure or deploy an image. GitHub stores the review record. Argo CD reconciles Git into K3s, and Crossplane reconciles platform APIs into Floci resources or Kubernetes workloads. The cluster lives on Proxmox and the control plane is reachable with `ssh ubuntu@192.168.1.89`.

```mermaid
flowchart LR
    Dev[Developer] --> Form[Backstage Create form]
    XRD[Crossplane XRD] --> Ingestor[Kubernetes Ingestor]
    Ingestor --> Template[XRD-generated template]
    Template --> Form
    Form --> Request[GitHub request PR]
    Request --> Main[platform-engineering-lab main]
    Main --> Argo[Argo CD]
    Argo --> XRD
    Argo --> XR[Crossplane request]
    XR --> Crossplane[Crossplane composition]
    Crossplane --> Floci[Floci S3, SQS or DynamoDB]
    Crossplane --> K3s[K3s workload]
    Argo --> K3s
    K3s --> Ingestor
    XR --> Ingestor
    Ingestor --> Catalog[Backstage catalog]
    Dev --> Source[Application source repo]
    Source --> CI[Reusable GitHub Actions workflow]
    CI --> GHCR[GHCR SHA tag and digest]
    GHCR --> Pin[GitHub digest PR]
    Pin --> Main
    GHCR --> K3s
    Docs[Backstage Markdown and MkDocs] --> TechDocs[TechDocs]
    Catalog --> TechDocs
```

## Who owns what

| Owner | Location | Responsibility |
| --- | --- | --- |
| Platform portal maintainers | [platform-backstage](https://github.com/pioneershahid/platform-backstage) / local `platformBackstage` | Backstage 1.57.0, catalog entries, plugins, hand-written Scaffolder templates, shared delivery workflow, TechDocs sources and application image. |
| Platform infrastructure maintainers | [platform-engineering-lab](https://github.com/pioneershahid/platform-engineering-lab) / local `platformProject` | Proxmox and K3s provisioning, Argo CD Applications, Crossplane functions, XRDs, compositions, requests, Vault/ESO, Kyverno, PostgreSQL and the [operations runbook](https://github.com/pioneershahid/platform-engineering-lab/blob/main/docs/k3s-operations.md). |
| Application maintainers | Each application source repository | Dockerfile, source checks, port, CI caller and GHCR package visibility. The workflow consumes an existing source repo with a `main` branch. |
| GitOps reviewers | Platform repo pull requests | Approve the resource path, ownership, digest, sync and prune impact before the merge. |
| Source build and runtime | GitHub-hosted Actions, GHCR, K3s, Floci | Actions builds and proposes; Argo CD syncs Git; Crossplane runs against Floci at `http://192.168.1.33:4566`. |

TechDocs starts from `catalog-info.yaml` and `mkdocs.yml`. [The external publishing PR](https://github.com/pioneershahid/platform-backstage/pull/2) is held until a LAN runner and credentials are available. Follow the [manual publishing guide](techdocs-publishing.md) when those inputs are ready.

## Add a platform API

1. Confirm the provider supports the operations you plan to expose. For a Floci-backed API, use disposable probes and delete them after checking.
2. In `platformProject` add the XRD, Composition, Kustomization and any narrowly scoped viewer RBAC under `platform-apis/<api>/definition`. Start with a small schema, defaults and enums. Review identity, update behavior and deletion policy.
3. Keep requests in `platform-apis/<api>/claim`. Add separate Argo CD Applications for the definition and the request path under `gitops/argocd/apps`. Review the existing parent source and prune settings before merging.
4. Opt in with `terasky.backstage.io/add-to-catalog: "true"` and set `terasky.backstage.io/target-path` to the request path. Use the [platform engineer guide](https://github.com/pioneershahid/platform-engineering-lab/blob/main/docs/platform-engineer-guide.md) to verify CRD establishment, composition output and the generated form.
5. Review and merge a disposable `backstage/` request PR. Check the owning Argo CD Application, Crossplane readiness and the corresponding catalog entity. To retire the test, remove its exact manifest and Kustomization reference in Git, check prune eligibility, then confirm the external resource is gone.

## Add an application

1. Put the Dockerfile and checks alongside the application. The local portfolio example uses `php:8.2-apache`, Composer 2 and port 80. The Dockerfile receives optional build args through the reusable workflow input. Keep runtime configuration and credentials outside the image.
2. Pick the [hand-written Kubernetes template](developer-guide.md) or [XApplication](request-xapplication.md). Supply an existing reachable image, owner and port. Enter the existing GitHub source repository for CI enrollment if you want Backstage to propose a workflow PR. The node-service template is in `templates/node-service`.
3. Merge the reviewed GitOps PR first. The hand-written path creates `gitops/applications/<name>/deployment.yaml` and an Argo CD Application. XApplication writes `platform-apis/xapplication/claim/<name>.yaml` and its Kustomization entry. Then review the second PR in the application repo. For the portfolio pattern, set container `web` and port `80` in a caller targeting an existing Deployment that uses those values.
4. Run **Application delivery** with `dry-run` enabled. The runner checks source, builds the Dockerfile and tests HTTP on the advertised port. A main-branch release tags `ghcr.io/<owner>/<repo>:sha-<commit>`, captures the registry digest, and proposes changing only the selected app's image to `ghcr.io/<owner>/<repo>@sha256:<digest>`. The GitOps job uses a source-repository Actions Secret named `GITOPS_PR_TOKEN`, scoped to Contents and Pull requests write on `pioneershahid/platform-engineering-lab`. The built-in GitHub token publishes GHCR packages.
5. Confirm the image is publicly pullable before merging. For a private package, agree a separate GitOps change to reference `ghcr-pull`, a `kubernetes.io/dockerconfigjson` Secret in the workload namespace for `ghcr.io`. Its credential must have `read:packages` and access to that package. XApplication needs an explicit Pod template reference added to the composition before it can consume that Secret.
6. Review the digest PR and merge it. Argo CD reconciles the desired state. Check rollout and the observed digest with the [K3s runbook](https://github.com/pioneershahid/platform-engineering-lab/blob/main/docs/k3s-operations.md). Revert the digest promotion through a new GitOps PR to roll back.

The [portfolio example](https://github.com/pioneershahid/platform-engineering-lab/blob/main/docs/portfolio-delivery.md) exercises the hosted build, GHCR digest, review PR and Argo CD deployment.

> Screenshot placeholder ? Backstage request form, Argo CD sync and image delivery run.

The strict JSON package manifests, Backstage version metadata and web app manifest are consumed by Yarn, Backstage tooling, and browsers respectively. Changes affect package resolution, framework version selection, and browser install metadata. Those formats do not accept header comments.
