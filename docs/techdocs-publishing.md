# TechDocs CI and manual publishing

The [TechDocs workflow](https://github.com/pioneershahid/platform-backstage/actions/workflows/techdocs.yml) builds from `mkdocs.yml` and `docs/` in the Backstage repository. It verifies key pages, including the Kyverno audit guide, and uploads the `techdocs-site` review artifact.

The deployed Backstage backend reads the same sources from `platform-backstage/main` via `catalog-info.yaml`. Its local builder runs MkDocs inside the container and publishes the generated site to local storage. After an image promotion, open **Backstage → Docs** and **Kyverno platform audit → Docs**. If either fails, inspect the backend logs for the TechDocs source URL and generation error.

Treat external publication as a separate rollout. When a dedicated S3-compatible bucket and a protected LAN runner are available, publish an artifact from protected main, verify it, and then switch Backstage to `techdocs.builder: external`.

## Prepare and publish

1. Choose a dedicated bucket, for example `platform-backstage-techdocs`, and approve its provisioning and retention. Floci at `http://192.168.1.33:4566` is a LAN-only candidate for the lab. Confirm the chosen store provides the needed object operations and acceptable durability. GitHub-hosted CI can build the site and hand off its artifact to a protected LAN runner or to an approved manual publisher.
2. Give the publisher only required access to its documentation objects. Give Backstage a distinct read-only identity for the same destination. Store credentials in CI and Kubernetes secret stores, outside Git. For Floci, use emulator-only credentials and do not assume production IAM enforcement.
3. From the `platform-backstage` repository root, run the generation below. Add `--no-docker` when the runner already installs a supported MkDocs and `mkdocs-techdocs-core` toolchain.

```bash
source_dir="$(mktemp -d)"
cp -R mkdocs.yml docs "$source_dir/"
npx --yes --package '@techdocs/cli@1.15.0' techdocs-cli generate \
  --source-dir "$source_dir" --output-dir site --etag "$(git rev-parse HEAD)"
```

4. In an authorized environment that can reach the target, publish the artifact for the `backstage` Component. Set `TECHDOCS_BUCKET` to the approved bucket and `AWS_REGION` to its signing region. Supply the publisher identity via the environment or workload credentials.

```bash
export AWS_REGION=us-east-1
techdocs-cli publish --directory site --publisher-type awsS3 \
  --storage-name "$TECHDOCS_BUCKET" --entity default/Component/backstage \
  --awsEndpoint http://192.168.1.33:4566 --awsS3ForcePathStyle
```

For another S3 destination, use its approved region and endpoint settings. CI should publish only after validation on protected main, serialize publishing for this entity, and track the source commit. Verify that the uploaded entity prefix contains the site entry point and TechDocs metadata before deploying the read-only backend config.

## Proposed production config diff

Review this separately after selecting storage. Existing base configuration remains in `app-config.yaml`. The production overlay can use the following addition, with environment values and the read-only identity provided by the deployment repository.

```diff
--- a/app-config.production.yaml
+++ b/app-config.production.yaml
@@ -1,2 +1,12 @@
 app:
   baseUrl: ${BACKSTAGE_APP_BASE_URL}
+
+techdocs:
+  builder: external
+  publisher:
+    type: awsS3
+    awsS3:
+      bucketName: ${TECHDOCS_BUCKET}
+      region: ${TECHDOCS_REGION}
+      endpoint: ${TECHDOCS_S3_ENDPOINT}
+      s3ForcePathStyle: true
```

After an approved release, open the Backstage Component's **Docs** view and compare its content to the published source commit. An application rollback restores the previous config, while a docs-only rollback republishes a known-good site artifact. Publishing against the lab destination and portal rendering remain unverified.

[Backstage TechDocs CI guide](https://backstage.io/docs/features/techdocs/configuring-ci-cd/) · [TechDocs CLI](https://backstage.io/docs/features/techdocs/cli/) · [TechDocs configuration](https://backstage.io/docs/features/techdocs/configuration/)
