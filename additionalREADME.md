# Golden Path Service

The Backstage template creates a Node service repository and opens a GitOps pull request containing its Argo CD registration and any requested Floci resources. GitOps registration works for repositories under the `pioneershahid` personal account.

## GitOps rollout

1. Merge the reviewed GitOps changes. The root Application discovers the cert-manager, lab CA, IDP, and reaper Applications under `gitops/argocd/apps`. K3s provides metrics-server.
2. Build the Backstage app from the updated `platform-backstage` repository and promote its published digest through `gitops/argocd/apps/backstage.yaml`.
3. Give Backstage's existing GitHub integration permission to create service repositories and open pull requests in the platform repository. For private service repositories, configure Argo CD repository credentials for the account. Provision a separate read-only `github-scm-token` Secret in the `argocd` namespace, with key `token`, for the preview generator's pull request queries.
4. Configure lab DNS for the service and preview hosts under `platform.home.arpa`. For private GHCR packages, provision the image pull Secret in the service and each preview namespace and use its name in the template. Public GHCR packages permit unauthenticated pulls.
5. For EKS services, register the destination cluster with Argo CD as `eks` and provide an ingress controller and DNS for the service. Preview generation targets K3s.

## First service and preview

1. In Backstage, run **Golden Path Service**. Wait for the new service repository's CI to publish an image. Review and merge the GitOps pull request.
2. Confirm `idp-<service>` is Synced and Healthy and the deployment is ready in `idp-svc-<service>`. Optional DynamoDB, S3, and SQS resources are applied from the reviewed GitOps PR as cluster-scoped Crossplane v2 XRs. These resources use lab Floci compositions.
3. For a K3s service, open a same-repository PR and give it the `preview` label after CI publishes the PR-head SHA image. Confirm `pr-<number>-<service>` is Healthy and open its host under `platform.home.arpa`.
4. Close the PR or remove the label. Argo CD removes the preview Application; the hourly reaper cleans up any surviving namespace after its TTL. The restricted preview project deploys the workload and blocks cluster-scoped platform requests.

## Optional Proxmox modules

The Backstage repository contains module source and backend setup snippets for Proxmox VM and container actions. Integrating those modules requires generated workspace packages, backend registration, an OpenTofu binary, persistent state storage, a scoped Proxmox credential, and an available VM or LXC template. The Golden Path Service rollout uses the existing K3s cluster.

Once the modules are installed, store the runtime values in a Kubernetes Secret named `backstage-proxmox` in the `backstage` namespace. Add three `valueFrom.secretKeyRef` mappings under `backstage.extraEnvVars` in `gitops/argocd/apps/backstage.yaml`, using these Secret keys and environment variable names:

| Key and environment variable | Value |
| --- | --- |
| `PROXMOX_URL` | HTTPS base URL of the Proxmox server, including port `8006` |
| `PROXMOX_TOKEN_ID` | API token ID in the form `user@realm!tokenname` |
| `PROXMOX_TOKEN_SECRET` | The Proxmox API token's secret value |

Load the `proxmox` config from the Backstage backend setup snippet, which reads those environment variables. Keep the token values in the cluster or an external secret store. The GitOps manifest contains the Secret name and key references. Restart the Backstage deployment after rotating an environment-backed Secret.
