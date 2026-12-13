# Manage platform resources after creation

The lab has creation forms for XBucket, XQueue, XDatabase and XApplication. Their definitions are active in K3s, and TeraSky Kubernetes Ingestor generates their forms from opted-in XRDs. A request opens a GitHub pull request. After approval and merge, Argo CD applies it and Crossplane reconciles the resource. The portal already registers Kubernetes and Crossplane Resources, which provides a starting point for the resource table, graph and events. End-to-end status coverage for all four resource types is still a gap to fix. The 2026-12-11 cluster inventory confirmed all four XRDs were Established.

| Developer need | What happens today |
| --- | --- |
| Change or retire a resource from its page | Developers have to locate the owning GitOps file, edit or remove YAML and check Kustomize references by hand. [Manual request editing](edit-a-request.md) |
| See what happened after approval | Developers leave Backstage to check Argo CD sync and health. The installed Crossplane package still needs verified coverage of reconciliation and composed resources for each API. |
| Understand a failure | A failed sync, a Crossplane `Synced=False` or `Ready=False` condition, and a policy finding can look alike to a requester. The resource page needs the failing stage, condition reason and message, the affected resource and a link to the relevant detail. |
| Fill in a form using application concepts | XDatabase already takes a single partition key and maps it in the composition, but the form still exposes DynamoDB codes `S` and `N`. Keep the key name and type visible as design choices, present them as String and Number, and keep the provider key-schema syntax in the composition. [XDatabase walkthrough](https://github.com/pioneershahid/platform-backstage/blob/main/docs/request-xdatabase.md) |
| Keep generated resources current as templates change | Editing a skeleton or XRD changes future scaffold runs. Existing GitOps manifests have no tracked template revision and no mechanism to propose migrations when a template changes. |

## Release criteria

1. **Modify and delete through Backstage.** From an existing resource, choose Modify or Delete, see the exact request and the proposed diff, and open a reviewable GitOps PR for each of the four APIs. An update checks the current Git revision and validates allowed mutable fields. A delete identifies the exact manifest and Kustomize entry and shows whether the underlying resource will be retained or deleted. Test both outcomes on disposable resources. The GitHub review remains the approval gate and Argo CD applies or prunes the change.
2. **Argo CD and Crossplane status on the resource page.** On each resource type, show the owning Argo CD Application, sync, health, observed revision and a detail link. Show Crossplane `Synced` and `Ready`, composed resource status and a human-readable reason or next check when reconciliation fails. A shared Application can be Healthy while one XR is unready. Verify a successful rollout and a deliberately failed disposable request, plus the experience for a missing or inaccessible status source.

Use the existing plugin surface and GitOps PR flow first. Defer custom frontend/backend plugins, automatic migration or bulk re-scaffolding, and a general-purpose error translation layer. Start Task 5 by recording the source template and version on new resources, then design reviewed per-resource migration PRs.

## Known defects and scope

| Reported issue | Disposition |
| --- | --- |
| Catalog item removed and re-added in `catalog-info.yaml` | Gap to fix with a stable location and entity ref. The local portal changes move example entities into the root catalog file. Verify identity before and after registration changes. The reported churn has no separate incident record in the available sources. |
| CI/CD pipeline or tab missing | The checked-out branch has Backstage image and TechDocs workflows, and the tracked app and infrastructure main branches contain application delivery examples. The entity CI/CD tab is missing from this app's plugin registration. Give the relevant GitHub Actions runs their own tab in a follow-up. |
| Kyverno tab missing | Kyverno audit and report APIs are live. Adding the portal overview and tab is a follow-up after the plugin can read an entity's report and the report visibility is verified. |

The separate developer-needs assessment attachment and `add additoinal teams and etc for referece.txt` were unavailable. This scope uses the requirements supplied in the request, the two repository checkouts and the read-only live inventory. PlatformProject's `notestbc.txt` documents an older bucket reconciliation problem involving Argo CD's Git path and upstream DNS.

See [Add to Backstage](add-to-backstage.md) for catalog registration, GitOps wiring, entity status and ownership.
