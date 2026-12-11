# Kyverno audit policies

On 2026-12-11, `kyverno` and `platform-kyverno-audit` were Healthy at PlatformProject revision `4f04d09`. The `kyverno` Application runs chart 3.10.0 and the admission, background and reports controllers run Kyverno 1.20.0. `platform-kyverno-audit` reads `gitops/kyverno/platform-audit/`, which includes three CEL ValidatingPolicies and scoped read access for background reports. Review controller and policy changes separately, and test representative manifests in Audit before changing enforcement. [Deployed policy source](https://github.com/pioneershahid/platform-engineering-lab/tree/4f04d09441690df4c258e9b1a060e3dd8846a5c1/gitops/kyverno/platform-audit)

The original [draft manifests](drafts/kyverno-audit-policies.yaml) record the design. Compare changes against the deployed source before updating the policy app. See [cluster add-on ownership](cluster-addons.md) for why the older workshop policies stay outside the active GitOps path.

The live cluster serves `wgpolicyk8s.io/v1alpha2` namespaced and cluster reports and `reports.kyverno.io/v1` ephemeral reports. From the K3s server, discover the served types and inspect reports.

```bash
sudo kubectl -n argocd get application kyverno platform-kyverno-audit
sudo kubectl get validatingpolicies.policies.kyverno.io
sudo kubectl api-resources --api-group=wgpolicyk8s.io
sudo kubectl get policyreports.wgpolicyk8s.io -A
sudo kubectl get clusterpolicyreports.wgpolicyk8s.io
```

Match report results to the resource's UID or kind, namespace and name. Argo CD can show Synced and Healthy while an audit finding remains open. The Backstage report integration still needs a verified match on a representative resource and read-only access limited to the required report data. [ValidatingPolicy](https://kyverno.io/docs/policy-types/validating-policy/) · [Policy reports](https://kyverno.io/docs/guides/reports/)
