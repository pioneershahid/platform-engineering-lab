# Creating a bucket manually (raw Bucket, ProviderConfig floci)

Use XBucket for normal requests once its opted-in form is released. The raw template under `templates/s3-bucket` is a reference. This procedure is for an explicitly reviewed exception in the Floci lab. Keep `first-bucket` and `second-bucket` as they are.

Create a new branch from `pioneershahid/platform-engineering-lab` main, for example `backstage/manual-lab-artifacts`. Add a new file at `buckets/lab-artifacts/bucket.yaml` with a unique external name. Confirm that no existing XBucket or raw Bucket manages that name.

```yaml
apiVersion: s3.aws.crossplane.io/v1beta1
kind: Bucket
metadata:
  name: lab-artifacts
  labels:
    owner: platform-team
spec:
  deletionPolicy: Orphan
  providerConfigRef:
    name: floci
  forProvider:
    locationConstraint: us-east-1
    acl: private
    publicAccessBlockConfiguration:
      blockPublicAcls: true
      ignorePublicAcls: true
      blockPublicPolicy: true
      restrictPublicBuckets: true
    versioningConfiguration:
      status: Enabled
```

Omit `versioningConfiguration` when you do not want to enable versioning. The S3 Bucket CRD installed in K3s requires `locationConstraint`. For `us-east-1`, provider-aws v0.60.0 omits the create location configuration on the wire. This example uses `Orphan` so deleting the Kubernetes resource does not request deletion of the external bucket. The existing raw buckets use their own lifecycle settings.

Review the PR against main. After merge is specifically approved, `aws-buckets` recursively syncs YAML under `buckets/`. Verify the managed resource and the emulator metadata.

```bash
sudo kubectl -n argocd get application aws-buckets
sudo kubectl get buckets.s3.aws.crossplane.io lab-artifacts
```

From a LAN workstation using emulator-only credentials, use `aws --endpoint-url http://192.168.1.33:4566 --region us-east-1 s3api get-public-access-block --bucket lab-artifacts`. Check `get-bucket-acl` and `get-bucket-versioning` as appropriate. The Floci probe checked those calls against existing lab resources. Creating this example is unverified.

> Screenshot placeholder — manual PR and raw Bucket status.
