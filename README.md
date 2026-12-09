# Proxmox Internal Developer Platform

Terraform provisions a small K3s management cluster on Proxmox. Cloud-init bootstraps Argo CD, which reconciles the platform components and workloads from this public GitHub repository. The goal is to build a self-service platform, not to operate a highly available Kubernetes control plane.

Repository: [pioneershahid/platform-engineering-lab](https://github.com/pioneershahid/platform-engineering-lab)

## Target lab

| Resource | Configuration |
| --- | --- |
| Proxmox node | `VFIEVOX3` at `192.168.1.35` |
| K3s server | VM `900`, `platform-control-plane`, Ubuntu 24.04, 4 vCPU, 10 GiB RAM, 60 GiB disk |
| K3s agent | VM `901`, `platform-worker-1`, Ubuntu 24.04, 2 vCPU, 2 GiB RAM, 30 GiB disk |
| VM network | `vmbr0`, DHCP by default |
| Floci | `192.168.1.33:4566` |

Terraform creates both nodes; the agent joins the server using a generated K3s token. Worker bootstrap uses K3s `--with-node-id` so a recreated VM registers with a unique Kubernetes node name rather than conflicting with a stale node password. The control-plane node remains schedulable. This is a single-server cluster on one Proxmox host, not an HA design. The worker's small resources are for learning and may need to be increased if pods are pending or evicted.

At the last Proxmox inspection, the host had about 23 GiB total and 11 GiB available memory, with about 249 GiB free on `local-lvm`. The two VMs allocate 12 GiB RAM and 90 GiB disk combined, leaving little host memory headroom for existing VMs and Proxmox itself. Check current usage before applying; resource pressure may require reducing VM allocations or stopping other guests.

## What's managed

- **Terraform:** Ubuntu cloud image, cloud-init snippets, K3s server and agent VMs.
- **Argo CD:** installed by server cloud-init; the root Application loads child Applications from `gitops/argocd/apps`.
- **GitOps applications:** nginx with Prometheus exporter, kube-prometheus-stack, OpenTelemetry Collector, Vault (development mode), External Secrets Operator, Crossplane with AWS provider configuration for Floci, an `XBucket` API/example, a Vault secret consumer, and the Backstage Helm chart. The XBucket definition and demo claim sync separately so Kubernetes can register the API before the claim is applied.

Backstage is pinned to the running upstream image digest, uses PostgreSQL on a persistent local-path volume, has a read-only Kubernetes integration, and loads the platform catalog and API-service template from `backstage/`. Its upstream vanilla image is still a demo image, not a customized production Backstage build. Vault is intentionally ephemeral development mode with no persistent storage. Do not use it for real secrets.

## Repository layout

```text
gitops/
  argocd/                     bootstrap root and child Applications
  applications/               nginx and Vault-secret consumer workloads
  crossplane/                 AWS provider and Floci ProviderConfig
  vault/                      SecretStore and ExternalSecret
backstage/
  catalog-info.yaml           platform owner group and Backstage catalog entity
  templates/node-service/     API service Golden Path and generated skeleton
platform-apis/
  xbucket/                    XRD, Floci Composition, demo claim
terraform/                    Proxmox VMs and K3s bootstrap
```

## Provisioning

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

Review the plan for the Ubuntu image (already in state from the earlier attempt), two snippets, and two new VMs, with no unrelated replacements or destruction; then:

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

Both `platform-control-plane` and `platform-worker-1` should become `Ready`. DHCP is used by default; reserve leases if stable addresses are needed. The server IP can be read from `terraform output platform_vm_ipv4_address`. Keep the K3s kubeconfig private if copying it off the VM.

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

These HTTP endpoints are for a trusted private LAN only. Do not forward them to the Internet or expose them through an untrusted network. Backstage's root URL redirects to its catalog page. Guest sign-in is enabled for this development lab, so anyone on the LAN can enter; configure a real identity provider before storing sensitive data or sharing it beyond the trusted LAN. Vault remains in ephemeral development mode; do not enter real secrets. Crossplane, External Secrets Operator, and the OpenTelemetry Collector are APIs/controllers rather than browser UIs and are intentionally not routed.

### Step-by-step troubleshooting

Use this order so each check narrows down a different layer. Run the `kubectl` commands on the K3s server (for example, after SSHing to `ubuntu@<platform-server-ip>`).

1. **Check name resolution.** On Windows, run `Resolve-DnsName backstage.platform.home.arpa`. If it does not resolve, add the host entry from the section above or configure router DNS. To test the route without changing DNS, use `curl.exe --resolve backstage.platform.home.arpa:80:192.168.1.89 http://backstage.platform.home.arpa/`.
2. **Check the HTTP response and route.** `curl.exe -I http://backstage.platform.home.arpa/` should return a response. On the K3s server, run `sudo kubectl get ingress -A` and confirm the Backstage ingress uses class `traefik` and the expected host.
3. **Check the service has ready endpoints.** Run `sudo kubectl get svc backstage -n backstage` and `sudo kubectl get endpointslice -n backstage -l kubernetes.io/service-name=backstage`. An empty EndpointSlice usually means the Service selector has no ready matching pods.
4. **Check the pod and application logs.** Run `sudo kubectl get pods -n backstage -o wide` and `sudo kubectl logs -n backstage deployment/backstage --tail=100`. If a pod is not Ready, inspect it with `sudo kubectl describe pod -n backstage <pod-name>`.
5. **Check the browser's actual assets.** Open Developer Tools, select **Network** and **Console**, then reload. A `200` for `/` only confirms that the HTML arrived; JavaScript and CSS must also load successfully. Inspect failed requests and their exact browser errors.
6. **Compare GitOps desired state with cluster state.** Run `sudo kubectl get applications -n argocd` and `sudo kubectl describe application backstage -n argocd`. Resolve sync or health errors in Git first; avoid making an untracked live edit that Argo CD will overwrite.
7. **Verify after a fix.** Wait for the Argo CD Application to become `Synced` and `Healthy`, hard-refresh the browser, and confirm the scripts and styles in Developer Tools load from the expected HTTP origin.

If `argocd-applicationset-controller` is in `CrashLoopBackOff`, inspect the previous container log and pod events before restarting it:

```shell
sudo kubectl logs -n argocd deployment/argocd-applicationset-controller --previous --tail=100
sudo kubectl describe pod -n argocd <applicationset-controller-pod>
sudo kubectl rollout restart deployment/argocd-applicationset-controller -n argocd
sudo kubectl rollout status deployment/argocd-applicationset-controller -n argocd
```

For this Backstage route, the HTML returned `200`, but the browser console reported `ERR_CERT_AUTHORITY_INVALID` for every JavaScript and CSS asset. The response's `Content-Security-Policy` contained `upgrade-insecure-requests`, which made the browser request those assets over HTTPS even though this LAN route is HTTP. The Backstage chart now sets its public URLs and required app identity values, disables only that CSP directive, and enables the development guest provider; the remaining CSP directives stay enabled. The root route redirects to `/catalog`, since that is the app's working landing page. For a production deployment, use HTTPS with a trusted certificate and a real identity provider instead of these development-only settings.

## Backstage catalog, Kubernetes integration, and Golden Path

The Backstage chart is configured from `gitops/argocd/apps/backstage.yaml`. Its catalog statically registers the platform team and Backstage component from `backstage/catalog-info.yaml`, plus the `Create an API service` template. The component and generated workloads use `backstage.io/kubernetes-id`; the Kubernetes plugin queries the in-cluster API using a dedicated `backstage` ServiceAccount and a read-only ClusterRole. The role deliberately does not grant access to Kubernetes Secrets or allow writes. The plugin skips metrics lookup because the lab does not configure the Kubernetes metrics API for Backstage.

Backstage now uses PostgreSQL instead of the image's ephemeral default database. Before applying the GitOps change on a fresh install, create the database credentials Secret in the `backstage` namespace; the password is generated on the K3s server and is not stored in Git:

```shell
sudo kubectl create namespace backstage --dry-run=client -o yaml | sudo kubectl apply -f -
DB_PASSWORD=$(openssl rand -base64 32)
sudo kubectl create secret generic backstage-postgresql -n backstage \
  --from-literal=admin-password="$DB_PASSWORD" \
  --from-literal=user-password="$DB_PASSWORD" \
  --dry-run=client -o yaml | sudo kubectl apply -f -
unset DB_PASSWORD
```

The PostgreSQL chart stores data in a 5 GiB `local-path` PVC on `platform-control-plane`. This survives container and pod replacement, but it is node-local: it does not protect data from losing/recreating that VM. Back up the database before treating the catalog as important, and migrate to replicated/remote storage before production use.

The template creates a public GitHub repository, runs a GitHub Actions workflow to build and publish an immutable image, registers the component in Backstage, and generates Kubernetes manifests plus an Argo CD `Application`. GitHub publishing requires a personal GitHub credential with permission to create repositories and dispatch workflows. Do not add the credential to Git. In a private SSH session on the K3s server, create the Secret and restart Backstage to load it:

```shell
read -s GITHUB_TOKEN
printf '\n'
sudo kubectl create secret generic backstage-github -n backstage \
  --from-literal=token="$GITHUB_TOKEN" \
  --dry-run=client -o yaml | sudo kubectl apply -f -
unset GITHUB_TOKEN
sudo kubectl rollout restart deployment/backstage -n backstage
sudo kubectl rollout status deployment/backstage -n backstage
```

After generating a service, apply its `argocd/application.yaml` once to register the new repository with Argo CD. Argo CD then manages the workload from that repository's `k8s/` directory. Make the generated GHCR package public after its first successful workflow run so K3s can pull it without registry credentials. The app hostname is `<service-name>.platform.home.arpa`; add a corresponding LAN DNS or hosts-file entry pointing to the Traefik address.

Backstage still uses guest sign-in and the currently deployed upstream frontend. Guest access is not authentication; keep the service on a trusted LAN. The custom frontend source now registers the Scaffolder, Kubernetes, and Notifications plugins, but the live deployment will not include them until the custom image is published and selected in GitOps. Select and configure an organizational identity provider before sharing this portal or storing sensitive data.

### Custom Backstage frontend image

The customized Backstage app lives in `backstage/app`. Its GitHub Actions workflow runs the type check and backend build, then publishes `ghcr.io/pioneershahid/platform-engineering-lab-backstage` with a commit-specific `sha-<commit>` tag and a `latest` tag. The workflow builds an image; it does not deploy it. After a successful build, make the GHCR package public or configure Kubernetes image-pull credentials before changing the Backstage chart image in `gitops/argocd/apps/backstage.yaml`. The chart remains on the pinned upstream digest until that access is verified.

The custom backend reads its public URLs and PostgreSQL connection from chart-provided environment variables. Its production config intentionally does not define catalog locations, so it preserves the platform catalog and template configured in the Helm values. The Golden Path's GitHub publish step still requires the optional `backstage-github` Secret described above; without that credential, the template can be viewed but cannot publish a new repository.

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

This is only a smoke test. Replace dev-mode Vault, static token auth, and ephemeral storage before handling any real secrets.

## Build order and next platform work

The last live check found the K3s server (`192.168.1.89`) and DHCP-addressed worker Ready; use `kubectl get nodes -o wide` for the worker's current address. All Argo CD Applications were Synced and Healthy, including Backstage, monitoring, OpenTelemetry, Vault/ESO, and Crossplane. The Vault demo secret was synchronized into Kubernetes and consumed by its test pod; the `XBucket` claim created a Ready S3 bucket in Floci. These are development smoke tests, not production configurations.

1. Replace Vault dev settings with an appropriate persistent/authenticated setup before real usage.
2. Build `XApplication` and `XEnvironment`, then consider `XDatabase` only after validating its target backend. Do not claim Floci supports RDS unless its required APIs have been confirmed.
3. Customize Backstage with catalog sources and a Golden Path template that creates a repository, Dockerfile, CI workflow, Argo CD config, and catalog entry.

## Security and lifecycle

- Never commit Proxmox passwords, private keys, kubeconfigs, Terraform state, generated K3s tokens, Floci credentials, or rendered Kubernetes Secrets.
- Terraform state and cloud-init snippets contain the K3s join token; restrict access and store state securely.
- Use a read-only GitHub credential if the repository becomes private; never commit tokens or keys.
- Review `terraform destroy` plans carefully; it removes Terraform-managed resources.
