# Portal and platform API design

The BackStack workshop demonstrates five concepts that fit the lab. Its Crossplane definitions express the platform owner's contract. Kubernetes Ingestor builds forms from those schemas. Its editor opens a Git PR for an existing manifest. Argo CD status and policy reports show different parts of the result. The lab can implement those concepts with its existing two-repository boundary and root Application model.

## Floci endpoint verification

Signed, read-only AWS CLI calls used dummy emulator credentials, region `us-east-1`, and the explicit endpoint `http://192.168.1.33:4566`. No messages, item bodies, or secret values were read.

| Service | Successful calls | What still needs verification |
| --- | --- | --- |
| S3 | ListBuckets, GetBucketLocation, GetBucketAcl, GetPublicAccessBlock, GetBucketVersioning. The existing `first-bucket` had a null/default location, owner-only ACL, versioning Enabled, and all four public-access flags true. | The draft XBucket reconciliation, optional versioning behavior when updating, and other listed regions. |
| SQS | ListQueues returned an empty array in `us-east-1`. The cluster serves `sqs.aws.crossplane.io/v1beta1` Queue. | Queue creation, visibility timeout read-back, and message send/receive. |
| DynamoDB | ListTables returned existing tables. DescribeTable showed an ACTIVE table with PAY_PER_REQUEST and a HASH key. The cluster serves `dynamodb.aws.crossplane.io/v1alpha1` Table. | Draft managed-resource creation, type N keys, and application item reads/writes. |
| SNS, STS, SSM, Secrets Manager, RDS, Lambda | List/Describe succeeded for the corresponding service. STS GetCallerIdentity returned an emulator account. | Provisioning and data-plane support. No XRDs are drafted for these services. |

The probe demonstrates these operations on the installed instance. Package-wide support depends on version and configuration. [Floci upstream](https://github.com/floci-io/floci)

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
