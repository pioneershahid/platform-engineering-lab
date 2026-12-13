# Bucket request paths

XBucket is the default design for new Floci buckets. The [XBucket walkthrough](https://github.com/pioneershahid/platform-backstage/blob/main/docs/request-xbucket.md) covers the planned form and checks. The [manual procedure](creating-a-bucket-manually.md) covers the raw `Bucket` exception and the retained `templates/s3-bucket` reference.

The XBucket draft preserves the existing XBucket region default of `us-east-1`. The old raw form defaulted to `eu-west-1`. The generated owner becomes a Kubernetes owner label. The composition specifies a private ACL, all four public-access blocks, and opt-in versioning. Provider-aws v0.60.0 requires `locationConstraint` in the managed resource and omits the create location configuration for `us-east-1` on the wire.

The existing API definition and composition stay in the active GitOps paths. The two replacement manifests under `platform-apis/xbucket/draft` add explicit Ingestor opt-in and the new composition behavior. An approved activation must verify the generated form, Kustomize resource list, and reconciliation before the production app image drops the raw form registration. Release the two repositories in that order.

The raw objects for `first-bucket` and `second-bucket` stay under `aws-buckets`. They already have a controller and external identity. Do not create another resource that claims either name.
