# Kyverno audit policies

The lab has no Kyverno ClusterPolicy CRD. Treat Kyverno installation and policy activation as separate reviewed changes. Select a pinned chart version compatible with the lab's K3s version and verify that it serves `policies.kyverno.io/v1` ValidatingPolicy and the report API. Install controllers and CRDs through a dedicated Argo CD Application, check controller readiness, then sync policies from a separate app. Evaluate representative good and bad manifests with the matching Kyverno CLI before activating policies. Keep Audit enabled during the pilot.

The policies below are original drafts. They match only resources labeled `platform.io/managed: "true"` by the proposed compositions. Existing raw Buckets and unrelated workloads have no such label. The owner rule and resource rule evaluate Deployments, avoiding multiple copies of the same findings on child Pods.

```yaml
apiVersion: policies.kyverno.io/v1
kind: ValidatingPolicy
metadata:
  name: platform-owner-label
spec:
  validationActions: [Audit]
  evaluation:
    background:
      enabled: true
  matchConstraints:
    objectSelector:
      matchLabels:
        platform.io/managed: "true"
    resourceRules:
      - apiGroups: [apps]
        apiVersions: [v1]
        operations: [CREATE, UPDATE]
        resources: [deployments]
      - apiGroups: [s3.aws.crossplane.io, sqs.aws.crossplane.io]
        apiVersions: [v1beta1]
        operations: [CREATE, UPDATE]
        resources: [buckets, queues]
      - apiGroups: [dynamodb.aws.crossplane.io]
        apiVersions: [v1alpha1]
        operations: [CREATE, UPDATE]
        resources: [tables]
  validations:
    - expression: >-
        has(object.metadata.labels) && 'owner' in object.metadata.labels &&
        object.metadata.labels['owner'] != ''
      message: A platform-managed resource needs a nonempty owner label.
---
apiVersion: policies.kyverno.io/v1
kind: ValidatingPolicy
metadata:
  name: platform-bucket-private
spec:
  validationActions: [Audit]
  evaluation:
    background:
      enabled: true
  matchConstraints:
    objectSelector:
      matchLabels:
        platform.io/managed: "true"
    resourceRules:
      - apiGroups: [s3.aws.crossplane.io]
        apiVersions: [v1beta1]
        operations: [CREATE, UPDATE]
        resources: [buckets]
  validations:
    - expression: >-
        has(object.spec.forProvider.acl) && object.spec.forProvider.acl == 'private' &&
        has(object.spec.forProvider.publicAccessBlockConfiguration) &&
        object.spec.forProvider.publicAccessBlockConfiguration.?blockPublicAcls.orValue(false) &&
        object.spec.forProvider.publicAccessBlockConfiguration.?ignorePublicAcls.orValue(false) &&
        object.spec.forProvider.publicAccessBlockConfiguration.?blockPublicPolicy.orValue(false) &&
        object.spec.forProvider.publicAccessBlockConfiguration.?restrictPublicBuckets.orValue(false)
      message: Floci platform buckets need a private ACL and all four public-access blocks.
---
apiVersion: policies.kyverno.io/v1
kind: ValidatingPolicy
metadata:
  name: platform-workload-resources
spec:
  validationActions: [Audit]
  evaluation:
    background:
      enabled: true
  matchConstraints:
    objectSelector:
      matchLabels:
        platform.io/managed: "true"
    resourceRules:
      - apiGroups: [apps]
        apiVersions: [v1]
        operations: [CREATE, UPDATE]
        resources: [deployments]
  validations:
    - expression: >-
        object.spec.template.spec.containers.all(c,
          has(c.resources) &&
          has(c.resources.requests) && has(c.resources.limits) &&
          'cpu' in c.resources.requests && 'memory' in c.resources.requests &&
          'cpu' in c.resources.limits && 'memory' in c.resources.limits)
      message: Each platform application container needs CPU and memory requests and limits.
```

After an approved install, discover the actual report resources with `kubectl api-resources`. On the default report API, inspect `kubectl get policyreports -A` and `kubectl get clusterpolicyreports`. Compare report results with the Argo CD app revision and the resource identity, including UID or namespace and kind. Argo CD can show Synced and Healthy while an audit finding remains open. A later portal card should surface counts and messages for the selected entity, with read-only report access limited to required namespaces and kinds. A policy-read identity must not permit editing policy or admitting workloads.

Kyverno installation, policy type checking against live CRDs, and portal report integration are unverified. [ValidatingPolicy](https://kyverno.io/docs/policy-types/validating-policy/) · [Policy reports](https://kyverno.io/docs/guides/reports/)
