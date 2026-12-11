# Portal and platform API design

The BackStack workshop demonstrates five concepts that fit the lab. Its Crossplane definitions express the platform owner's contract. Kubernetes Ingestor builds forms from those schemas. Its editor opens a Git PR for an existing manifest. Argo CD status and policy reports show different parts of the result. The lab can implement those concepts with its existing two-repository boundary and root Application model.

## Floci endpoint verification

AWS CLI calls used the explicit endpoint `http://192.168.1.33:4566`, region `us-east-1`, and `--no-sign-request`. Tests only wrote to newly created resources with unique probe names.

| Service | Successful calls on this instance | What still needs verification |
| --- | --- | --- |
| S3 | Created a bucket using the default location, verified its owner-only ACL, set and read all four public-access controls, and uploaded, retrieved, and removed a test object. A second bucket probe also set and confirmed versioning. | Reconciliation through the draft XBucket composition, other regions, and versioning transitions after enabling it. |
| SQS | Created a standard queue, read back a 30-second visibility timeout, and sent, received, and deleted a test message. | Reconciliation through the draft XQueue composition. FIFO and redrive are outside this draft and unverified. |
| DynamoDB | Created an on-demand table with a numeric HASH key and put, read, and deleted a test item. A read-only check had previously found an existing active on-demand table with a string HASH key. | Reconciliation through the draft XDatabase composition. Secondary indexes and Streams are outside this draft and unverified. |
| SNS, SSM, RDS, Lambda | Read-only list or describe operations succeeded. | Resource creation and data-plane support are unverified. |

The probe run created and then removed the S3 bucket, SQS queue, and DynamoDB table named `probe-20261211113222237`. The S3 retest created and removed `probe-20261211113442292` after the initial harness expected a `KeyCount` field that Floci omitted for an empty bucket. Corresponding list operations confirmed that all probe resources were absent after cleanup. The disposable S3 objects, SQS message, and DynamoDB item were removed during the checks. No credentials were used for the emulator calls. [Floci upstream](https://github.com/floci-io/floci)

## Draft APIs and generated forms

All drafts under `platform-apis/<api>/draft` have no Kustomize or Argo CD registrations. The existing XBucket files under `definition/` and `claim/` are still the active GitOps sources. Each candidate XRD sets `terasky.backstage.io/add-to-catalog: "true"`, names its PR target, and requests a Kustomization update. Existing app config fixes the Git destination to `pioneershahid/platform-engineering-lab` main with a `backstage/` branch prefix. Generated file and branch output still require an end-to-end check.

| API | Backend | Generated form after activation | PR target |
| --- | --- | --- | --- |
| XBucket | Floci S3 | Resource name, owner Group, external name, provider `aws`, region (default `us-east-1`), versioning (default false). | `platform-apis/xbucket/claim` |
| XQueue | Floci SQS standard queue | Resource name, owner Group, external queue name, `us-east-1`, visibility timeout (30, 60, or 120 seconds, default 30). | `platform-apis/xqueue/claim` |
| XDatabase | Floci DynamoDB on-demand table | Resource name, owner Group, external table name, `us-east-1`, partition key (default `id`), key type (`S` or `N`, default `S`). | `platform-apis/xdatabase/claim` |
| XApplication | Native K3s Deployment, Service, Ingress | Resource name, namespace `platform-apps`, owner Group, existing HTTP container image, port (default 8080), replicas (1–3, default 1). Host derives from the name. | `platform-apis/xapplication/claim` |

### XBucket compatibility

The draft preserves the existing XBucket default `us-east-1`. The older raw form used `eu-west-1`. The installed provider-aws v0.60.0 Bucket schema **requires** `spec.forProvider.locationConstraint`. Its `GenerateCreateBucketInput` skips the S3 `CreateBucketConfiguration` when the field is `us-east-1`, so the wire request omits the location while the managed resource stays valid. The draft uses `acl: private` with all four public-access blocks and adds the `owner` label from the generated catalog owner annotation. Unchecked versioning leaves the provider field absent. The draft does not suspend previously enabled versioning.

The draft preserves the Composition name and composed-resource name `bucket`. Test a CompositionRevision with a distinct bucket name before changing the revision used by `demo-bucket`. Review update policy and pin or preserve its last known-good revision before a future change if needed. The two raw Bucket manifests stay unchanged. [Pinned provider implementation](https://raw.githubusercontent.com/crossplane-contrib/provider-aws/v0.60.0/pkg/clients/s3/bucket.go)

### Release prerequisites

- Install approved, pinned `function-go-templating` and `function-auto-ready` packages before adopting the XBucket or XApplication compositions that reference them. The cluster currently has `function-patch-and-transform`, used by the Queue and Table drafts. Test function versions and composition rendering against Crossplane 2.5.
- Create dedicated Argo CD applications for the new definitions and claim paths. Each path needs a Kustomization and a scoped AppProject or equivalent review boundary. Review generated Kustomize diffs so existing entries stay present. Keep the current XBucket Applications for the XBucket release.
- Add read-only Backstage RBAC for new XRs and Queue/Table managed resources. Verify claim discovery and Crossplane Resources behavior with the currently installed plugin. Scope permissions by role and namespace when possible.
- For XApplication, an approved bootstrap must create `platform-apps` and grant the Crossplane controller permission to compose and observe Deployments, Services, and Ingresses there. Crossplane v2 can compose these native resources directly. The Backstage account stays read-only. Check unique hostnames against existing routes, Traefik status and LAN DNS, and separate catalog identities for request and Deployment.
- Keep XSecret out of the platform API offering while the Vault-backed `demo-secret` refresh is unhealthy. The Secrets Manager metadata probe does not establish a replacement for the Vault/ESO workflow.

[Crossplane compositions](https://docs.crossplane.io/latest/composition/compositions/) · [Crossplane readiness function](https://github.com/crossplane-contrib/function-auto-ready)
