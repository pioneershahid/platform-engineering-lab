# Request a private bucket with XBucket

XBucket is the default for new buckets once the XRD opt-in and Composition are released. The existing `demo-bucket` shows the current XBucket-to-Floci path. A separate disposable bucket confirmed the proposed private ACL, public-access blocks, and opt-in versioning on Floci.

1. In **Create**, select **XBucket** after the opt-in appears. Enter a resource name like `inventory-artifacts`, choose `platform-team`, and enter a unique external bucket name. The provider is `aws`. The region defaults to `us-east-1`. Leave Versioning unchecked or enable it when the workload needs object versions.
2. Select the option to send the request to Git. Open the PR from the task result. It should use a `backstage/` branch and add a cluster-scoped XBucket under `platform-apis/xbucket/claim`. Check the owner annotation and preserve `demo-bucket.yaml` in the Kustomize resource list.
3. After approved merge, check `platform-api-xbucket-claim` in Argo CD. The XBucket and its composed Bucket should reach `Synced=True` and `Ready=True`.
4. Find the request in the catalog and review **Crossplane Resources**. Compare the external name, private ACL, owner label, and all four public-access-block settings. Use Floci `s3api get-bucket-versioning` when you enabled versioning.

```bash
sudo kubectl -n argocd get application platform-api-xbucket-claim
sudo kubectl get xbuckets.platform.io inventory-artifacts
sudo kubectl get buckets.s3.aws.crossplane.io
```

The required Crossplane field `locationConstraint: us-east-1` selects the region. The installed provider omits the location configuration from the matching S3 create request. Changing an unchecked box after versioning has been enabled does not suspend versioning in this draft.

> Screenshot placeholder — XBucket form, PR output, and Crossplane Resources.
