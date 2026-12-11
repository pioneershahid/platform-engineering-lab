# Evolve the XBucket API

The platform repository owns the Crossplane API and GitOps targets. Backstage's Kubernetes Ingestor reads the XRD from `k3s-lab` and uses the schema to generate a Scaffolder template for an eligible XRD. `XBucket` is a cluster-scoped Crossplane v2 resource.

| Path | Role |
| --- | --- |
| [Definition](../platform-apis/xbucket/definition/definition.yaml) | `xbuckets.platform.io`, serving `platform.io/v1alpha1`. Its target-path annotation points to `platform-apis/xbucket/claim`. |
| [Composition](../platform-apis/xbucket/definition/composition.yaml) | `xbucket-floci` maps `spec.name` to the external bucket name and `spec.region` to the Bucket region. It uses `ProviderConfig/floci`. |
| [Example XBucket](../platform-apis/xbucket/claim/demo-bucket.yaml) | Existing cluster-scoped resource for testing compatibility. Include each requested XBucket in the claim Kustomize build. |
| [Definition Application](../gitops/argocd/apps/platform-api-xbucket.yaml) and [claim Application](../gitops/argocd/apps/platform-api-xbucket-claim.yaml) | Reconcile the API and instances from separate paths. |

## Review a schema change

1. Edit `spec.versions[].schema.openAPIV3Schema.properties.spec` in the XRD. For example, a description on `region` can explain the Floci default without changing the API contract. Treat changes to required fields, enums, defaults, and field names as compatibility changes. Check the existing `demo-bucket` and any other XBucket instances.
2. Update the composition when a new field affects the underlying Bucket. Review the rendered provider config, field mapping, deletion policy and external resource name. Floci at `192.168.1.33:4566` is the current backend.
3. Build both Kustomize directories from the repo root on a workstation with `kubectl`. These commands just render local files.

```bash
kubectl kustomize platform-apis/xbucket/definition
kubectl kustomize platform-apis/xbucket/claim
```

## Verify the generated form

The installed Kubernetes Ingestor 4.3.0 defaults `ingestAllXRDs` to false. The app config leaves it unset, and the current XBucket XRD has no `terasky.backstage.io/add-to-catalog` annotation. Before testing the form, have an authorized reviewer approve a GitOps change adding `terasky.backstage.io/add-to-catalog: "true"` to that XRD. This opts in one API.

1. After an approved change reaches GitOps, check the Applications and the XRD on `ssh ubuntu@192.168.1.89`.

```bash
sudo kubectl -n argocd get application platform-api-xbucket platform-api-xbucket-claim
sudo kubectl get xrd xbuckets.platform.io
sudo kubectl get xrd xbuckets.platform.io -o yaml
```

2. In Backstage **Create**, find the template generated for `XBucket`. Confirm that fields, defaults, and required inputs match the reviewed schema. The resource metadata name and `spec.name` serve different purposes. The latter becomes the external bucket name.
3. With approval to create a test PR, use a unique test name and select the option to send the manifest to Git. Review the PR against `main`. It must add a cluster-scoped `platform.io/v1alpha1` XBucket under `platform-apis/xbucket/claim`. If it changes `kustomization.yaml`, verify the change preserves `demo-bucket.yaml` and any existing references. Build the PR branch's claim directory locally before merging. Existing resources can be pruned if their references disappear.
4. After an approved merge, confirm the claim Application is `Synced` and `Healthy`, the XBucket reaches `Synced=True` and `Ready=True`, and the composed Bucket uses `floci`. Check the ingested entity and Crossplane Resources view in Backstage.

```bash
sudo kubectl get xbuckets.platform.io
sudo kubectl get buckets.s3.aws.crossplane.io
```

The existing `demo-bucket` XBucket and composed Bucket were Ready. The generated form through PR review and merge remains unverified.
