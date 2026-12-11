# Retire the demo bucket and reuse xbucket-floci

The ordered patches below are review artifacts outside all active GitOps paths. Apply them only to individually reviewed changes when live rollout is authorized. The current review branch leaves the Git-managed request and active Composition in place.

## 1. Remove the demo request from Git

[Retirement patch](drafts/xbucket-rollout/01-retire-demo-bucket.patch) removes only the XBucket `demo-bucket` and its Kustomize reference. The live `platform-api-xbucket-claim` Application tracks main and has automated pruning and self-healing. A direct delete while the claim is still desired would risk recreation.

After an authorized merge of the retirement change, confirm Argo CD is evaluating the exact new Git revision and the desired tree no longer contains `XBucket/demo-bucket`. The current Kustomization contains only that request. An empty render may trigger Argo CD's automated empty-application safeguard, so do not enable broad empty-app pruning. Use an explicitly scoped manual delete of `XBucket/demo-bucket` only after confirming the source revision and that the desired manifest is absent. If rendering or revision status is unclear, stop before deleting.

The managed resource `demo-bucket-1c9a1894096a` has the external name `demo-bucket` through the active Composition and uses `deletionPolicy: Delete`. Confirm that the request, managed resource, and external bucket are gone before changing the Composition. If Crossplane reports a non-empty bucket or blocks removal, inspect the exact provider condition before taking any additional action. `first-bucket` and `second-bucket` are owned through the separate raw Bucket Application. [Argo CD automated sync and empty-app protection](https://argo-cd.readthedocs.io/en/stable/user-guide/auto_sync/)

## 2. Install the rendering dependencies through a separate release

[Function package patch](drafts/xbucket-rollout/02-function-packages.patch) proposes the published candidate packages `function-go-templating:v0.13.3` and `function-auto-ready:v0.7.5`. It follows the existing Crossplane Functions Application structure. Verify the pinned package references and wait for both Functions to be Installed and Healthy on Crossplane 2.5 before enabling the new pipeline. [Go templating release](https://github.com/crossplane-contrib/function-go-templating/releases/tag/v0.13.3) · [Auto-ready release](https://github.com/crossplane-contrib/function-auto-ready/releases/tag/v0.7.5)

## 3. Enable the generated form on the existing Composition

[Activation patch](drafts/xbucket-rollout/03-enable-xbucket.patch) promotes the checked-in XBucket XRD and Composition drafts into the existing definition path. It keeps the name `xbucket-floci`, opts the XRD into the Ingestor, and adds the advanced bucket settings without adding a second Composition. The XRD keeps `us-east-1` as its default. The provider needs the location on the Kubernetes resource and omits the location configuration when it sends a create request for `us-east-1`.

After an authorized rollout, use a unique new bucket name for the first generated-form request. Review the PR's target path and Kustomization, then confirm Argo CD sync, the Crossplane request and managed resource, and the actual Floci settings. Promote the Backstage image that hides the old raw form only after the new request path works. Validate the approved TechDocs storage and published site before promoting that image, since it also enables the external reader.
