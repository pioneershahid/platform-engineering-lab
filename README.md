# Proxmox Internal Developer Platform

Terraform provisions a small K3s management cluster on Proxmox. Cloud-init bootstraps Argo CD, which reconciles the platform components and workloads from this public GitHub repository. The goal is to build a self-service platform, not to operate a highly available Kubernetes control plane.

Repository: [pioneershahid/platform-engineering-lab](https://github.com/pioneershahid/platform-engineering-lab)

## Target lab

| Resource | Configuration |
| --- | --- |
| Proxmox node | `VFIEVOX3` at `192.168.1.35` |
| K3s server | VM `900`, `platform-control-plane`, Ubuntu 24.04, 4 vCPU, 12 GiB RAM, 60 GiB disk |
| K3s agent | Separate Ubuntu host at `192.168.1.60`, registered as `platform-worker-1-77e1593b`. The migration notes list 8 GB RAM and a 32 GB disk. Kubernetes reports 4 CPUs. |
| VM network | `vmbr0`, DHCP by default |
| Floci | `192.168.1.33:4566` |

The single K3s server runs on Proxmox, and the active agent joins from a separate host. The server currently has a `CriticalAddonsOnly=true:NoExecute` taint. See the [worker replacement runbook](docs/k3s-operations.md#replace-the-k3s-worker) for capacity, scheduling and recovery checks.

Check current usage before applying; resource pressure may require reducing VM allocations or stopping other guests.

## What's managed

- **Terraform:** Ubuntu cloud image, cloud-init snippets and K3s server. The checked-out Terraform still declares the former VM 901. Review the plan before applying to this lab. The active worker was joined manually.
- **Argo CD:** installed by server cloud-init; the root Application loads child Applications from `gitops/argocd/apps`.
- **GitOps applications:** nginx with Prometheus exporter, kube-prometheus-stack, OpenTelemetry Collector, Vault (development mode), External Secrets Operator, Crossplane with AWS provider configuration for Floci, an `XBucket`, xdatabase, xqueue and xapplicatoin API/example, a Vault secret consumer, and Backstage with PostgreSQL.

Backstage runs a custom image built from the separate [platform-backstage](https://github.com/pioneershahid/platform-backstage) repository. The frontend includes Home, Search, Scaffolder, Kubernetes, Notifications, and Crossplane Resources; the backend includes search, Kubernetes Ingestor, and Crossplane Resources. Catalog entities, app configuration, and Scaffolder templates are owned by the Backstage repo. Ingested workload catalog entries are opt-in, Crossplane XRDs can generate claim templates, and Backstage's Kubernetes access remains read-only. PostgreSQL uses a persistent but node-local `local-path` volume. GitHub publishing requires the `backstage-github` Secret. Vault is intentionally ephemeral development mode with no persistent storage. Neither guest sign-in nor the Vault demo is suitable for real credentials or exposure outside a trusted LAN.

## Repository layout

See [cluster add-on ownership and demo compatibility](docs/cluster-addons.md) for Kyverno, Metrics Server and cert-manager.

```text
gitops/
  argocd/                     bootstrap root and child Applications
  applications/               nginx and Vault-secret consumer workloads
  crossplane/                 AWS provider and Floci ProviderConfig
  vault/                      SecretStore and ExternalSecret
platform-apis/
  xbucket/                    XRD, Floci Composition, demo claim
terraform/                    Proxmox VMs and K3s bootstrap
```

Backstage source, application configuration, catalog entities, Scaffolder templates/skeletons, and the image workflow are maintained in `platform-backstage`. This repository owns the Argo CD/Helm deployment, image tag and digest, runtime secret references, PostgreSQL, ServiceAccount, and Kubernetes RBAC. Backstage-specific catalog, auth, CSP, and plugin configuration stays in the app repo; the chart does not embed a second copy of `appConfig`.

## Provisioning

The steps below describe the two-VM Terraform configuration. For the existing lab, stop if the plan proposes recreating VM 901 or replacing the server. Review retirement of the old worker resources in [Terraform](terraform/main.tf) and the associated inputs and outputs before applying. Use the [worker replacement runbook](docs/k3s-operations.md#replace-the-k3s-worker) for the manually joined host.

The Terraform Proxmox provider uses username/password environment variables and the Windows OpenSSH agent for snippet uploads. No API token is required. Set credentials in a PowerShell session without putting the password in Terraform variables, command history, or Git:

```powershell
$env:PROXMOX_VE_ENDPOINT = "https://192.168.1.35:8006/"
$env:PROXMOX_VE_INSECURE = "true"
$credential = Get-Credential -UserName "root@pam"
$env:PROXMOX_VE_USERNAME = $credential.UserName
$env:PROXMOX_VE_PASSWORD = $credential.GetNetworkCredential().Password
```

The provider's SSH upload uses the agent. In an elevated PowerShell if needed:

```powershell
Set-Service -Name ssh-agent -StartupType Manual
Start-Service ssh-agent
ssh-add $env:USERPROFILE\.ssh\id_ed25519
ssh-add -l
```

Terraform defaults to the workstation's `~/.ssh/id_ed25519.pub`; use a public key only when its matching private key is available on this workstation. Never place private keys in the repository.

### Cloud-init snippet storage fix

The original error,
`failed to read file from "local:snippets/platform-control-plane-cloud-init.yaml"`,
occurred because Proxmox's `local` storage does not have the Snippets content type enabled. A file on disk under `/var/lib/vz/snippets` is not visible to Proxmox's storage API unless that content type is enabled. Terraform now uploads snippets to `mypool-backup`, which is configured to support Snippets. The local PowerShell `Test-Path` check only checks the workstation; Terraform renders the `.tftpl` files and uploads them to Proxmox.

If that storage name changes, choose a directory-backed storage with Snippets enabled and set `snippet_storage` accordingly. The Ubuntu image remains on `local` as `import` content; VM disks use `local-lvm`.

Before provisioning, verify VM IDs `900` and `901` are free and the host has adequate resources. Then ensure the GitHub `main` branch contains this repository before applying—the cloud-init bootstrap installs Argo CD and points it at that branch.

```powershell
Copy-Item .\terraform\terraform.tfvars.example .\terraform\terraform.tfvars
Set-Location .\terraform
terraform init
terraform fmt -check
terraform validate
terraform plan
```

On a fresh install, expect the Ubuntu image, two cloud-init snippets, and two VMs. On this existing cluster, expect no VM replacement unless you intentionally change an immutable setting. Review every proposed replacement or destruction; do not approve an unexpected VM replacement. Then:

```powershell
terraform apply
```

Cloud-init installs K3s on the server, installs Argo CD, applies the root Application, and joins the agent to the same cluster. Terraform generates the K3s join token; it is stored in Terraform state and the Proxmox cloud-init snippets. Protect both. Do not commit state or snippet contents.

Verify the nodes from the server:

```powershell
ssh ubuntu@<platform-server-ip>
sudo kubectl get nodes -o wide
sudo kubectl get applications -n argocd
```

Expect `platform-control-plane` and the registered worker name, which can include a suffix from `--with-node-id`, to become `Ready`. DHCP is used by default. Reserve leases if stable addresses are needed. The server IP can be read from `terraform output platform_vm_ipv4_address`. Keep the K3s kubeconfig private if copying it off the VM.

Argo CD begins reconciling as soon as cloud-init applies the root Application. After the server is reachable, create the runtime Secrets in this README's Backstage, Floci, and Vault sections as soon as their namespaces exist. Dependent child Applications may temporarily be degraded until their required Secrets are present; Argo CD retries reconciliation. These credentials are deliberately not committed to Git.

## GitOps checks

Argo CD automatically reconciles the root and child Applications from `main`. Verify:

```powershell
kubectl get applications -n argocd
kubectl get pods -A
kubectl port-forward service/nginx 8080:80 -n default
```

The nginx exporter and ServiceMonitor expose request metrics to Prometheus. The current check confirms the `nginx` target is `up` and the `nginx_up` query returns `1`. For example, port-forward Grafana with `kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80` and inspect the Prometheus data sources.

The External Secrets chart marks its CRDs for server-side apply. Monitoring uses replace only for out-of-sync resources, avoiding Kubernetes' 262144-byte client-side `last-applied` annotation limit on Prometheus Operator CRDs while minimizing replacement of already-synced chart resources. Both Applications retry transient sync failures.

## Browser access on the LAN

Traefik routes the browser-facing UIs over HTTP using the private `home.arpa` namespace. The control-plane node currently has address `192.168.1.89`; reserve that address in the router's DHCP settings before relying on it. Configure local DNS A records for the following names to resolve to that address:

| Service | URL |
| --- | --- |
| Argo CD | `http://argocd.platform.home.arpa` |
| Backstage | `http://backstage.platform.home.arpa` |
| Grafana | `http://grafana.platform.home.arpa` |
| Prometheus | `http://prometheus.platform.home.arpa` |
| Vault | `http://vault.platform.home.arpa` |
| nginx | `http://nginx.platform.home.arpa` |

If router DNS records are unavailable, add those hostnames to the Windows hosts file at `C:\Windows\System32\drivers\etc\hosts`, all mapped to `192.168.1.89`. GitOps manages these routes in `gitops/ingress`; Vault's chart UI is enabled by its Argo CD Application. Argo CD's self-signed in-cluster HTTPS endpoint is used behind Traefik, with certificate verification disabled only for that internal hop.

These HTTP endpoints are for a trusted private LAN only. Do not forward them to the Internet or expose them through an untrusted network. The server address above is DHCP-assigned; reserve it in the router and update DNS/hosts entries if it changes. Backstage's root URL redirects to its catalog page. Guest sign-in is enabled for this development lab, so anyone on the LAN can enter; configure a real identity provider and HTTPS before sharing the portal or storing sensitive data. Vault remains in ephemeral development mode; do not enter real secrets. Crossplane, External Secrets Operator, and the OpenTelemetry Collector are APIs/controllers rather than browser UIs and are intentionally not routed.

### Current live status

On **2026-12-11**, both nodes were Ready and no pods were Pending. Backstage ran on the replacement worker and its PostgreSQL pod ran on the control plane with the PVC Bound. The root, Backstage and Kyverno audit Argo CD Applications were Synced and Healthy. See the [worker inventory](docs/k3s-operations.md#replace-the-k3s-worker) and [cluster add-on checks](docs/cluster-addons.md).

Point-in-time check from the K3s server on **2026-12-09**; always recheck before applying changes:

- Both K3s nodes are `Ready` (`192.168.1.89` server, `192.168.1.60` worker). Backstage and its PostgreSQL pod are Ready; the `backstage-github` Secret exists in the cluster and is not stored in Git.
- Backstage, Crossplane, monitoring, nginx, and most other Argo CD Applications are `Synced` and `Healthy`.
- **Argo CD ApplicationSet is currently unhealthy:** its controller is in `CrashLoopBackOff`, and its logs report that the `ApplicationSet` kind has no REST mapping. The `applicationsets.argoproj.io` CRD is absent. Restarting the controller without restoring the CRD is not a root-cause fix.
- **Vault-to-ESO demo is currently unhealthy:** the `SecretStore` is Ready, but `ExternalSecret/demo-secret` is not Ready and reports `could not get secret data from provider`. Vault no longer has the `secret/demo` path. Vault is in dev mode and loses its data when its pod restarts.
- The OpenTelemetry Collector currently exports OTLP data to its `debug` exporter; application telemetry is not yet flowing into Prometheus/Grafana.

### Step-by-step troubleshooting

Use this order so each check narrows down a different layer. Run the `kubectl` commands on the K3s server (for example, after SSHing to `ubuntu@<platform-server-ip>`).

1. **Check name resolution.** On Windows, run `Resolve-DnsName backstage.platform.home.arpa`. If it does not resolve, add the host entry from the section above or configure router DNS. To test the route without changing DNS, use `curl.exe --resolve backstage.platform.home.arpa:80:192.168.1.89 http://backstage.platform.home.arpa/`.
2. **Check the HTTP response and route.** `curl.exe -I http://backstage.platform.home.arpa/` should return a response. On the K3s server, run `sudo kubectl get ingress -A` and confirm the Backstage ingress uses class `traefik` and the expected host.
3. **Check the service has ready endpoints.** Run `sudo kubectl get svc backstage -n backstage` and `sudo kubectl get endpointslice -n backstage -l kubernetes.io/service-name=backstage`. An empty EndpointSlice usually means the Service selector has no ready matching pods.
4. **Check the pod and application logs.** Run `sudo kubectl get pods -n backstage -o wide` and `sudo kubectl logs -n backstage deployment/backstage --tail=100`. If a pod is not Ready, inspect it with `sudo kubectl describe pod -n backstage <pod-name>`.
5. **Check the browser's actual assets.** Open Developer Tools, select **Network** and **Console**, then reload. A `200` for `/` only confirms that the HTML arrived; JavaScript and CSS must also load successfully. Inspect failed requests and their exact browser errors.
6. **Compare GitOps desired state with cluster state.** Run `sudo kubectl get applications -n argocd` and `sudo kubectl describe application backstage -n argocd`. Resolve sync or health errors in Git first; avoid making an untracked live edit that Argo CD will overwrite.
7. **Verify after a fix.** Wait for the Argo CD Application to become `Synced` and `Healthy`, hard-refresh the browser, and confirm the scripts and styles in Developer Tools load from the expected HTTP origin.

If `argocd-applicationset-controller` is in `CrashLoopBackOff`, inspect the previous container log, pod events, and required CRDs. Fix the cause before restarting it:

```shell
sudo kubectl logs -n argocd deployment/argocd-applicationset-controller --previous --tail=100
sudo kubectl describe pod -n argocd <applicationset-controller-pod>
```

For this Backstage route, the HTML returned `200`, but the browser console reported `ERR_CERT_AUTHORITY_INVALID` for every JavaScript and CSS asset. The response's `Content-Security-Policy` contained `upgrade-insecure-requests`, which made the browser request those assets over HTTPS even though this LAN route is HTTP. The Backstage chart now sets its public URLs and required app identity values, disables only that CSP directive, and enables the development guest provider; the remaining CSP directives stay enabled. The root route redirects to `/catalog`, since that is the app's working landing page. For a production deployment, use HTTPS with a trusted certificate and a real identity provider instead of these development-only settings.

The last live ApplicationSet failure was specifically caused by the missing CRD. Verify it first:

```shell
sudo kubectl get crd applicationsets.argoproj.io
sudo kubectl logs -n argocd deployment/argocd-applicationset-controller --previous --tail=80
```

If that CRD is absent, restore the CRD matching the installed Argo CD version (`v3.6.4` here), then restart and verify the controller:

```shell
sudo kubectl apply -f https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.4/manifests/crds/applicationset-crd.yaml
sudo kubectl rollout restart deployment/argocd-applicationset-controller -n argocd
sudo kubectl rollout status deployment/argocd-applicationset-controller -n argocd
sudo kubectl get crd applicationsets.argoproj.io
```

Keep the CRD in place during future Argo CD upgrades. Confirm the ApplicationSet controller stays Ready after restarting; a one-time rollout restart only helps if the required API is registered.

## Backstage catalog, Kubernetes integration, and Golden Path

The Backstage app repo owns `app-config.yaml`, `app-config.production.yaml`, `catalog-info.yaml`, example entities, and the `Deploy Kubernetes Application (GitOps)` Scaffolder template. Production config points to the catalog and template files in the app repo. `gitops/argocd/apps/backstage.yaml` owns the Helm release, pinned image, runtime environment, PostgreSQL, ServiceAccount, and cluster RBAC; it does not duplicate Backstage `appConfig`.

The custom Kubernetes Ingestor is configured to ingest workloads only when explicitly annotated; Crossplane XRD/claim ingestion is enabled for the platform API. The Kubernetes plugin uses the in-cluster `backstage` ServiceAccount and read-only RBAC; Crossplane reads are restricted to the platform XBucket API, its S3 bucket resource, the XRD/composition, CRD metadata, and events. It cannot read Kubernetes Secrets or write resources. Kubernetes metrics lookup is explicitly disabled in the Backstage configuration, so the Kubernetes plugin does not show resource usage.

The Kubernetes page is entity-linked, not a cluster-wide workload list. To add a workload, opt its Deployment into catalog ingestion and give the pod template a matching Kubernetes ID. `kubernetesIngestor.defaultOwner` takes the group name only (`platform-team`); the provider adds the `group:default/` reference prefix. The Nginx demo is configured as an example:

```yaml
metadata:
  annotations:
    terasky.backstage.io/add-to-catalog: "true"
    terasky.backstage.io/name: nginx
    terasky.backstage.io/component-annotations: backstage.io/kubernetes-id=nginx
spec:
  template:
    metadata:
      labels:
        backstage.io/kubernetes-id: nginx
```

Argo CD applies the Deployment change; after the Kubernetes Ingestor refreshes, open **Catalog → nginx → Kubernetes** to see its matching pod. Workloads without the opt-in annotation remain excluded.

Backstage uses PostgreSQL instead of the image's ephemeral default database. On a fresh install, create the database credentials Secret in the `backstage` namespace as soon as the namespace exists; Argo CD will retry Backstage until the Secret is available. The password is generated on the K3s server and is not stored in Git. **Run this password-generation example only for a new database.** Replacing the Kubernetes Secret later does not rotate the password inside an already-initialized PostgreSQL database and can break Backstage:

```shell
set -euo pipefail
sudo kubectl create namespace backstage --dry-run=client -o yaml | sudo kubectl apply -f -
umask 077
DB_PASSWORD=$(openssl rand -base64 32)
password_file=$(mktemp)
trap 'rm -f "$password_file"; unset DB_PASSWORD' EXIT
printf '%s' "$DB_PASSWORD" > "$password_file"
sudo kubectl create secret generic backstage-postgresql -n backstage \
  --from-file=admin-password="$password_file" \
  --from-file=user-password="$password_file" \
  --dry-run=client -o yaml | sudo kubectl apply -f -
unset DB_PASSWORD
rm -f "$password_file"
trap - EXIT
```

The PostgreSQL chart stores data in a 5 GiB `local-path` PVC on `platform-control-plane`. This survives container and pod replacement, but it is node-local: it does not protect data from losing/recreating that VM. Back up the database before treating the catalog as important, and migrate to replicated/remote storage before production use.

The template asks for an app name, description, image, port, replica count, and owner. It renders Kubernetes manifests under `gitops/applications/<name>` and an Argo CD `Application` under `gitops/argocd/apps`, then opens a pull request against this platform repo. After review and merge, the root Argo CD Application discovers the new child Application and reconciles it. The template does not create an app repository or build an image; the application image must already exist and be pullable by the cluster.

GitHub publishing requires a dedicated, expiring credential with permission to create branches and pull requests in `platform-engineering-lab`. Scope a fine-grained token to that repository and the minimum contents/pull-request permissions. Never put the token in Git, Terraform variables, or command-line literals. The live cluster currently has `backstage-github`; if you need to create or rotate it, use a private SSH session on the K3s server and pass the token through a protected temporary file rather than `--from-literal`. Verify presence without reading the Secret value using `sudo kubectl get secret backstage-github -n backstage`.

```shell
set -euo pipefail
umask 077
token_file=$(mktemp)
trap 'rm -f "$token_file"; unset GITHUB_TOKEN' EXIT
read -rsp 'GitHub token: ' GITHUB_TOKEN
printf '\n'
printf '%s' "$GITHUB_TOKEN" > "$token_file"
sudo kubectl create namespace backstage --dry-run=client -o yaml | sudo kubectl apply -f -
sudo kubectl create secret generic backstage-github -n backstage \
  --from-file=token="$token_file" \
  --dry-run=client -o yaml | sudo kubectl apply -f -
unset GITHUB_TOKEN
rm -f "$token_file"
trap - EXIT
sudo kubectl rollout restart deployment/backstage -n backstage
sudo kubectl rollout status deployment/backstage -n backstage
```

In Backstage, open **Create** → **Deploy Kubernetes Application (GitOps)**. Use a lowercase DNS-compatible name and an image that is already available to the cluster. Review the generated pull request before merging it. After merge, check the child Application and workload:

```shell
SERVICE=my-api
sudo kubectl get application "$SERVICE" -n argocd
sudo kubectl get pods,svc,ingress -n "$SERVICE"
```

Wait for the Argo CD Application to become `Synced` and `Healthy`, then confirm the pod is Ready. The template adds Backstage Kubernetes labels but does not yet add application health probes, metrics, or traces. Its hostname is `<service-name>.platform.home.arpa`; add a corresponding LAN DNS/hosts-file entry pointing to the Traefik address.

Backstage uses guest sign-in and the customized frontend, which registers the Scaffolder, Kubernetes, and Notifications plugins. Guest access is not authentication; keep the service on a trusted LAN. Select and configure an organizational identity provider before sharing this portal or storing sensitive data.

The frontend provides a Web Crypto `getRandomValues`-based `randomUUID` fallback because the current HTTP origin is not a secure context. This enables Search in the lab browser but does not encrypt traffic; configure HTTPS before exposing Backstage beyond the trusted LAN.

### Custom Backstage frontend image

The standalone Backstage app and its image workflow live in `pioneershahid/platform-backstage`. On pushes to `main`, that workflow installs dependencies, type-checks, builds the backend, and publishes `ghcr.io/pioneershahid/platform-backstage-app` with commit-specific and `latest` tags. It reports the image digest but does not deploy or write to this repository. The GHCR package is currently public; keep it public or configure image-pull credentials for unauthenticated cluster pulls. After each successful build, update the image repository, commit tag, and digest in `gitops/argocd/apps/backstage.yaml` and push this platform repository. Argo CD then deploys the pinned image.

The production app config reads public URLs and the PostgreSQL connection from environment variables provided by the chart. Its static catalog locations point to the Backstage repo; changes to app configuration require a new image, while edits to catalog/template source files are read from the repo. Crossplane-generated claim pull requests and the GitOps application template use the `backstage-github` Secret. Keep this credential out of both Git repositories and do not grant the Backstage pod cluster-admin access.

## One-time Floci credentials

The Crossplane ProviderConfig targets `http://192.168.1.33:4566`. Its Kubernetes Secret is intentionally not stored in Git. After Crossplane creates the `crossplane-system` namespace, create the emulator-only credentials Secret from a temporary local file in PowerShell:

```powershell
$credentialsPath = Join-Path $env:TEMP "floci-credentials.ini"
@"
[default]
aws_access_key_id = test
aws_secret_access_key = test
"@ | Set-Content -Encoding ascii -Path $credentialsPath
kubectl create secret generic floci-credentials -n crossplane-system `
  --from-file=credentials=$credentialsPath --dry-run=client -o yaml |
  kubectl apply -f -
Remove-Item $credentialsPath
```

These are Floci-only dummy values. Do not use them with AWS. Once the AWS provider and `ProviderConfig/floci` are ready, Argo CD applies `platform-apis/xbucket/demo-bucket.yaml`; verify the claim and bucket in Crossplane and Floci. Workstation `AWS_*` environment variables do not configure the in-cluster provider.

## One-time Vault/ESO demo

Vault runs in insecure, ephemeral development mode with the default `root` token. After Vault and ESO are ready, seed the demo value and create the local Kubernetes token Secret (never commit either Secret):

```powershell
kubectl exec -n vault vault-0 -- vault kv put secret/demo message="hello from Vault"
kubectl create secret generic vault-token -n default --from-literal=token=root
```

ESO reads the value into `Secret/demo-secret`; the `vault-secret-consumer` Deployment consumes it as `PLATFORM_MESSAGE`. Verify with:

```powershell
kubectl get secret demo-secret -n default
kubectl get pods -n default -l app=vault-secret-consumer
```

Check the full ExternalSecret condition, not just whether the Kubernetes Secret exists:

```powershell
kubectl get secretstore vault -n default
kubectl get externalsecret demo-secret -n default
kubectl describe externalsecret demo-secret -n default
```

The last live check found the `secret/demo` path missing from Vault after the dev-mode pod restarted. Re-run the `vault kv put` command after any Vault restart, then wait for `ExternalSecret/demo-secret` to report `Ready=True` before treating the consumer as a successful test. A previously-created Kubernetes Secret may remain even while the latest ESO refresh is failing. This is only a smoke test; replace dev-mode Vault, static token auth, and ephemeral storage before handling any real secrets.

## Five-step developer-platform model

The [five-step guide](https://devopstoolkit.live/internal-developer-platforms/from-zero-to-fully-operational-developer-platform-in-5-steps/) describes APIs, state management, one-shot workflows, access control/policies, and an optional user interface. This lab maps to that model as follows:

| Step | Current implementation | Status / next action |
| --- | --- | --- |
| API | Crossplane `XBucket` XRD | Working against Floci only; this does not provision real AWS. |
| State management | Argo CD reconciles Git; Crossplane reconciles claims | Present; verify each path end to end. |
| Workflows | Backstage opens reviewed GitOps PRs; GitHub Actions builds the Backstage image | Present; complete the Golden Path test below. |
| Access and policies | Backstage has read-only Kubernetes RBAC; the XRD schema validates fields | No dedicated admission-policy layer is deployed. Define concrete constraints before adding one. |
| Optional UI | Backstage portal and Argo CD status UI | Present for the trusted LAN; guest auth is not production authentication. |

Prefer the API and GitOps reconciliation as the enforcement/source-of-truth layers. Backstage validation improves user experience but does not replace cluster-side authorization or policy.

## Build order and next platform work

The cluster is a working lab foundation, not yet a complete or production-ready IDP. The following order addresses the current failures first and then completes the developer path:

1. **Restore Argo CD ApplicationSet.** Confirm the missing CRD is restored and the controller stays Ready (see the troubleshooting steps above). Then verify automatic reconciliation by changing a harmless Git-managed value and observing Argo CD converge.
2. **Restore the Vault/ESO smoke test.** Re-seed `secret/demo` in Vault, wait for `ExternalSecret/demo-secret` to become Ready, and confirm the consumer uses the expected value. This will fail again if the dev-mode Vault pod restarts; replace it with persistent storage and authenticated access before using it for real application secrets.
3. **Complete one Golden Path service end to end.** Rotate any credential that has been exposed, verify the `backstage-github` Secret is current, create a service in Backstage, confirm the repository and GHCR image are published, make the package public, apply its Argo CD Application, and verify the pod, catalog entity, Kubernetes view, and LAN route. This proves repo creation and GitOps deployment; app metrics/traces still need to be added.
4. **Secure the portal.** Replace guest auth with an organizational identity provider, use trusted HTTPS, and define ownership and access boundaries before sharing it beyond the private lab network.
5. **Finish observability.** Route application OTLP telemetry to useful backends and dashboards. The collector currently uses `debug` exporters; nginx's Prometheus exporter is the only application-level metric path demonstrated so far.
6. **Expand platform APIs.** Implement and test `XApplication` and `XEnvironment`; then design `XDatabase` only after choosing and validating a real backend. Do not claim Floci provides RDS unless its required APIs are confirmed. The current working Crossplane abstraction is `XBucket` against Floci.
7. **Add durability and operations.** Back up PostgreSQL and Terraform state, plan K3s/Argo CD/provider upgrades, define and test admission policies for platform claims and generated workloads (none are deployed today), and test recovery from VM or node loss.

The intended end-to-end developer flow is: **Backstage template → reviewed GitOps pull request → Argo CD Application → K3s workload → catalog/Kubernetes visibility → application telemetry and secrets**. The template currently generates deployment manifests and an Argo CD Application in this repository; it does not create an app repository or build an image. The Crossplane `XBucket` API and generated request flow are separate. Verify both flows end to end before calling the IDP fully working.

## Security and lifecycle

- Never commit Proxmox passwords, private keys, kubeconfigs, Terraform state, generated K3s tokens, Floci credentials, or rendered Kubernetes Secrets.
- Terraform state and cloud-init snippets contain the K3s join token; restrict access and store state securely.
- Keep Backstage's repository-publishing credential separate from any read-only catalog credential; store runtime credentials only in Kubernetes Secrets and grant each credential the minimum required permissions.
- Review `terraform destroy` plans carefully; it removes Terraform-managed resources.
