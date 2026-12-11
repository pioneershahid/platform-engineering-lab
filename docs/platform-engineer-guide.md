# Add or change a platform API

The platform repository owns XRDs, compositions, and Argo CD paths. The Backstage repository owns the Ingestor config, app packages, and developer documentation. Start from the [API inventory and release prerequisites](portal-api-design.md).

For the next bucket release, follow the [reviewed retirement and activation sequence](xbucket-rollout.md).

## Design a small contract

1. Confirm the backing service with read-only checks. Use the actual provider CRD to check the Kubernetes schema, including required fields, versions, and delete behavior. For native K3s objects, identify the scoped Crossplane controller RBAC first.
2. Write the XRD and Composition under `platform-apis/<api>/draft`. Use a few schema fields with useful descriptions, enums, defaults, and stable external identities. Choose object scope to match what the composition owns. Use a unique logical name for each composed resource.
3. Opt the XRD in with `terasky.backstage.io/add-to-catalog: "true"`. Set `terasky.backstage.io/target-path: platform-apis/<api>/claim` and `terasky.backstage.io/create-kustomization-file: "true"`. The Ingestor configuration already sets the Git repository, target branch, and `backstage/` branch prefix.
4. Review the existing `demo-bucket` before changing the XBucket XRD or revision. A schema edit can change the form and API defaults. A composition edit changes what Crossplane produces. Check immutable names and regions, an existing XBucket's revision, resource identity, and retention.
5. For a separately approved release, place promoted definitions and claims in their GitOps paths. Confirm dependencies exist before Argo CD reconciles the definitions. Render both Kustomization directories locally once they exist.

```bash
kubectl kustomize platform-apis/xbucket/definition
kubectl kustomize platform-apis/xbucket/claim
```

## Verify a generated form

1. Check the live XRD status and annotation on the control plane with `ssh ubuntu@192.168.1.89`. For XBucket use the existing Argo CD Applications.

```bash
sudo kubectl -n argocd get application platform-api-xbucket platform-api-xbucket-claim
sudo kubectl get xrd xbuckets.platform.io -o yaml
```

2. After an Ingestor refresh, find the form in **Create**. Check metadata name, Owner picker, namespace where applicable, required schema fields, defaults, enum choices, and Git publication. For XApplication the installed plugin exposes a free-text namespace field. The composition rejects requests outside `platform-apps`; enforce the same rule in PR review and the Argo CD project.
3. With approval, submit a unique test request to Git. Check the generated manifest, source annotation, expected path, and branch. Build the claim branch locally and confirm existing Kustomize entries such as `demo-bucket.yaml` are preserved.
4. After an approved merge, verify the revision, observed resource conditions, and underlying service. Confirm catalog discovery and visibility with a read-only user. Record follow-up actions in [the portal design](portal-api-design.md).

> Screenshot placeholder — generated form and Argo CD/Crossplane status for an approved test.
