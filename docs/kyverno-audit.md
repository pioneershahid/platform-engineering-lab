# Kyverno audit policies

The Argo CD Application `platform-kyverno-audit` reconciles the [policy manifests](https://github.com/pioneershahid/platform-engineering-lab/tree/main/gitops/kyverno/platform-audit). The three `policies.kyverno.io/v1` ValidatingPolicies run in Audit mode with background evaluation and match resources labeled `platform.io/managed: "true"`.

| Policy | Checks |
| --- | --- |
| `platform-owner-label` | Deployments, buckets, queues and tables carry a nonempty `owner` label. |
| `platform-bucket-private` | Floci buckets use a private ACL and enable all four public-access blocks. |
| `platform-workload-resources` | Every Deployment container declares CPU and memory requests and limits. |

## Check readiness and findings

```bash
sudo kubectl -n argocd get application platform-kyverno-audit
sudo kubectl get validatingpolicies
sudo kubectl api-resources --api-group=wgpolicyk8s.io
sudo kubectl get policyreports -A
sudo kubectl get clusterpolicyreports
```

Argo CD reports reconciliation status. Use the policy reports to review findings for the resource by namespace, name and kind. The [report reader role](https://github.com/pioneershahid/platform-engineering-lab/blob/main/gitops/kyverno/platform-audit/report-reader.yaml) grants the Kyverno reports controller read access to the matching Crossplane resources. [Kyverno ValidatingPolicy](https://kyverno.io/docs/policy-types/validating-policy/) · [Kyverno policy reports](https://kyverno.io/docs/guides/reports/)

## Find the guide in Backstage

In **Catalog**, open **Kyverno platform audit** and choose **Docs**. The entry points to this page in the Backstage component's shared TechDocs site. Use the cluster commands above to inspect live policy findings.
