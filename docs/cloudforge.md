# CloudForge platform lab

CloudForge uses this repository for k3s and Floci infrastructure, GitOps, policy and observability. The Backstage repository contains the CloudForge Python template and its reusable delivery workflow. Each generated Python service has its own repository.

## Deployment prerequisites

1. Reconcile this repository's `platform-root` and `platform-idp` applications. Confirm the ApplicationSet controller sees `cloudforge-services`. The current GitOps sources are GitHub `main`, so a workstation checkout has no effect on the cluster.
2. Check that Crossplane's `ProviderConfig/floci` is usable and that the XBucket definition, `xbucket-floci` composition, and `idp-resource-requests` application are ready.
3. Reconcile `monitoring`, `cloudforge-observability`, and `opentelemetry-collector`. Confirm Grafana has the CloudForge Logs and CloudForge Traces data sources and Prometheus can discover ServiceMonitors in service namespaces. Loki and Tempo use lab-only local ephemeral volumes with bounded size. Alertmanager is enabled and can be inspected through a port-forward. No external alert receiver is configured here.
4. Give Argo CD read access to the private service repository through its repository credential configuration. A separate namespace image-pull Secret lets the kubelet read the private GHCR image.
5. The Backstage reusable workflow must be usable by the generated repository. If the Backstage repo is private, enable access for eligible repositories in its Actions settings. Give the service workflow a scoped `GITOPS_PR_TOKEN` for Contents and Pull requests write on this GitOps repository only. Restrict changes to `gitops/idp/cloudforge/` through ordinary review rules.

## Register and promote

1. Open **Create → CloudForge Python Service** in Backstage. Select the owner and confirm that the Floci endpoint is reachable from k3s. The template creates one service repository, one catalog entity, one service registration and one private XBucket request.
2. Merge the registration PR. Argo CD creates `cloudforge-<service>` in `argocd` and stages the workload at zero replicas in `idp-svc-<service>`. Wait for the namespace and XBucket to be ready.
3. Provide the configured private registry Secret and the Floci credential Secret in that namespace. The latter requires `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, with dummy credentials specific to Floci. Use your existing secret provisioning flow. For Vault and External Secrets, set the template's **Vault key for Floci credentials** and provision a namespace-scoped SecretStore named `vault` with read access to that key. The generated chart creates the ExternalSecret with the two credential properties listed above. The existing `gitops/vault` manifests illustrate the setup in the default namespace. Keep tokens out of both Git repositories.
4. Run **CloudForge delivery** from the service's `main` branch after registration and token setup. Pull requests run tests and the image scan. Main builds can publish the digest and open a review PR. Merge the promotion PR after confirming the image digest and the source revision. To roll back, revert that PR in this repository. A first-promotion revert returns the app to its staged state.

## Verify the demo

Use the full service name returned by Backstage, including its task ID suffix.

```bash
service=YOUR_SERVICE_NAME
namespace="idp-svc-$service"
kubectl -n argocd get application "cloudforge-$service"
kubectl -n "$namespace" rollout status deployment/"$service"
kubectl -n "$namespace" get deployment "$service" -o jsonpath='{.spec.template.spec.containers[0].image}'
kubectl get xbuckets.platform.io "$service-bucket"
curl --fail --include "http://$service.platform.home.arpa/bucket"
```

- A 200 on `/healthz` proves that the Python process is serving. A 200 on `/bucket` proves that the application can reach and inspect its Floci bucket. For an S3 write/read demo, upload a disposable object using the AWS CLI with an explicit Floci endpoint, download it, compare it and delete that object.
- Backstage lists the service under **Platform Landscape → CloudForge services**. Expanding status asks Backstage to read the matching Argo CD Application, pods in the service namespace, and XBucket. Bind the Backstage service account to `get` the exact Argo CD Application and XBucket names and `list` pods only in the service namespace. A 403 appears as **Unknown**. The service catalog page links to Grafana, Argo CD, and the bucket endpoint.
- Use the Grafana service dashboard for request rate and latency. In Explore, select CloudForge Logs and query `{service_name="YOUR_SERVICE_NAME"}`. Copy the `X-Trace-Id` from an application response into the CloudForge Traces data source. The trace for `/bucket` has a Python server span and a Floci client span.
- To demonstrate alerting on a disposable service, promote a reviewed change that refers to a nonexistent bucket and issue repeated `/bucket` requests. Watch `CloudForgeBucketErrors` fire and revert the promotion. Pod health should remain green throughout. Use `kubectl -n monitoring port-forward svc/kube-prometheus-stack-alertmanager 9093:9093` to see the alert in Alertmanager. The exact service name can be confirmed with `kubectl -n monitoring get svc`.
- For a policy demonstration, use a server-side dry run in a disposable `idp-svc-*` namespace with its existing restricted Pod Security label. A privileged pod should be rejected. For the Kyverno-specific example, dry-run an IDP-managed XBucket with a composition other than `xbucket-floci` and confirm the rejection identifies the Floci policy. Both checks should leave the cluster unchanged.

### SLOs

For the portfolio demo, use a 24-hour window and initial goals of **99% availability** and **95% of business requests within 500 ms**. Availability is successful HTTP 2xx/3xx requests divided by 2xx/3xx/5xx requests. Latency uses the histogram bucket at `le="0.5"` for the same status classes. Probes and Prometheus scrapes are excluded in the app. Before evaluating, send traffic to `/` and `/bucket`. With zero requests, there is no SLI sample. The included alerts are short-window operational alerts, separate from the 24-hour objectives.

## Isolated Floci remote-state check

On 13 December 2026, the live Floci probe uploaded and downloaded a test object, wrote and read Terraform state, and blocked a concurrent Terraform plan while the lock was held. The disposable bucket and probe objects were removed after verification. The existing lab state stayed in its original backend.

The root in `terraform/floci-state-probe` manages a single Terraform state object and uses S3 lockfiles. It is separate from the Proxmox state. Run it from a host that can reach Floci. Use a disposable bucket and unique key, and export only the Floci dummy credentials in that shell. Copy `backend.hcl.example` to a temporary file and set the bucket, key and endpoint.

```bash
terraform -chdir=terraform/floci-state-probe init -reconfigure -backend-config=/path/to/temporary-backend.hcl
terraform -chdir=terraform/floci-state-probe plan
terraform -chdir=terraform/floci-state-probe apply
terraform -chdir=terraform/floci-state-probe output -raw state_probe
```

During the first interactive apply, leave approval pending and run `terraform plan -lock-timeout=5s` for the same backend from another initialized checkout. Confirm the second process reports lock contention. After the approved apply, verify the state object exists and the lockfile disappears. Destroy the probe and remove its disposable state object and bucket only after confirming the unique key. If Floci cannot enforce lock contention, keep lab infrastructure state on its existing backend.

## Real AWS milestone

The k3s/Floci path is the working target for this implementation. A later AWS root will own an actual VPC, EKS, managed nodes, ALB, autoscaling, secure S3 state and IAM. The existing `xeks-floci` composition represents emulator resources. Leave lab and AWS state separate and perform a chargeable AWS rollout only in the agreed sandbox.
