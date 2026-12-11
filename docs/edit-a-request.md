# Edit an existing request

Use a normal GitHub PR as the first version of the edit workflow. The request's committed YAML is the source of truth. This works independently of a Backstage updater plugin.

1. Find the source file from the Backstage entity's generated source link or the Argo CD Application and resource name. Search the relevant `platform-apis/<api>/claim` directory in `pioneershahid/platform-engineering-lab`. For a legacy raw bucket, use `buckets/<bucket>/bucket.yaml`.
2. Branch from the current main using `backstage/edit-<request-name>`. Change only the requested fields. Keep the existing API version, resource name and namespace, external identifier, composition selection, and Kustomize entry. Removing a request from Git can invoke pruning.
3. Open a PR with the request link, previous value, desired value, expected rollout or provider effect, and rollback plan. Have the owner review the change. Check that the manifest still renders in the claim path and that the PR keeps other resources in the Kustomize list.
4. After the approved merge, verify Argo CD's observed Git revision, the request's conditions, and the composed resource. Confirm the field against the actual workload or Floci service, and verify any relevant policy results.

| API | First edit to exercise | Treat as a separate replacement or migration |
| --- | --- | --- |
| XBucket | Enable versioning after reviewing object retention. | External name or region. Suspending versioning needs a separate reviewed provider change. |
| XQueue | Adjust visibility timeout for the consumer. | Queue name or queue class. |
| XDatabase | Update the owner annotation. | External table name, partition key name or type, or billing schema changes. |
| XApplication | Update the image digest, port, or replicas. | Namespace or name, which also changes the hostname and discovery identity. |

A later **Edit request** form can load the exact blob from a trusted path, expose only allowed fields, validate against the current XRD, and create the same kind of PR. It should reject a stale base SHA, expose a diff before submission, and keep the pull-request review gate.

> Screenshot placeholder — request source link, PR diff, and post-sync status.
