# Add an application, template or team to Backstage

1. **Identify the source of the new entry.** From `backstage/`, `templates/node-service/template.yaml` is the registered **Deploy Kubernetes Application (GitOps)** template. `templates/s3-bucket/` is an unregistered reference. `app-config.yaml` uses local files, and `app-config.production.yaml` uses GitHub `main`. Both read `catalog-info.yaml` and the existing node-service template. The local cluster list is empty. The deployed backend registers TeraSky Kubernetes Ingestor in `packages/backend/src/index.ts` and reads `k3s-lab` using the cluster service account.

    For a new Crossplane API, start with the definition and composition in PlatformProject, for example `platform-apis/xapplication/definition/definition.yaml` and `composition.yaml`. The XRD opts in with `terasky.backstage.io/add-to-catalog: "true"`, names its GitOps `target-path`, and supplies its schema. Review its Argo CD definition and request Applications under `gitops/argocd/apps/platform-apis/`. Generated forms appear only after approved GitOps activation and Ingestor discovery. That gate ties the form to a schema the cluster actually serves. For ordinary workloads, opt the rendered Deployment into ingestion instead. [Ingestor overview and annotations](https://terasky-oss.github.io/backstage-plugins/plugins/kubernetes-ingestor/overview/)

    Aapke setup mein Backstage ke andar naya form manually banana zaroori nahi hai, agar aap Crossplane aur TeraSky Ingestor use kar rahe ho.

      Aapko bas sahi XRD, Composition, annotations aur GitOps configuration banani hai.

      XRD batata hai kya chahiye.

      Composition batati hai kaise banana hai.

      Argo CD cluster mein deploy karta hai.

      TeraSky Ingestor discover karta hai.

      Backstage developer ko form provide karta hai.

    Is approach ka benefit yeh hai ki Backstage mein wahi API ka form generate hota hai jo actually Kubernetes cluster mein available hai. **

2. **Add a handwritten Software Template when a static form is needed.** Run this from PlatformBackstage in a Bash shell. This example creates a source repository with a Component descriptor. For an existing image deployment, use the GitOps pattern in step 4. Use an unused template ref and a GitHub organization and repo name for which the configured Backstage integration has the necessary permissions.

    ```bash
    mkdir -p templates/lab-service/skeleton
    cat > templates/lab-service/template.yaml <<'YAML'
    apiVersion: scaffolder.backstage.io/v1beta3
    kind: Template
    metadata:
      name: lab-service
      title: Create a lab service repository
      description: Create a GitHub repository with a service catalog descriptor.
    spec:
      owner: group:default/platform-team
      type: service
      parameters:
        - title: Service details
          required: [name, owner, repoUrl]
          properties:
            name:
              type: string
              title: Service name
              maxLength: 63
              pattern: '^[a-z0-9]([-a-z0-9]*[a-z0-9])?$'
            owner:
              type: string
              title: Owner
              default: group:default/platform-team
              ui:field: OwnerPicker
              ui:options:
                catalogFilter:
                  kind: Group
            repoUrl:
              type: string
              title: Destination repository
              ui:field: RepoUrlPicker
              ui:options:
                allowedHosts: [github.com]
                allowedOwners: [pioneershahid]
      steps:
        - id: render
          action: fetch:template
          input:
            url: ./skeleton
            values:
              name: ${{ parameters.name }}
              owner: ${{ parameters.owner }}
              templateRef: template:default/lab-service
              templateVersion: '1.0.0'
        - id: publish
          action: publish:github
          input:
            repoUrl: ${{ parameters.repoUrl }}
            defaultBranch: main
            repoVisibility: private
      output:
        links:
          - title: Source repository
            url: ${{ steps.publish.output.remoteUrl }}
    YAML
    cat > templates/lab-service/skeleton/catalog-info.yaml <<'YAML'
    apiVersion: backstage.io/v1alpha1
    kind: Component
    metadata:
      name: ${{ values.name | dump }}
    spec:
      type: service
      lifecycle: experimental
      owner: ${{ values.owner | dump }}
      scaffoldedFrom:
        templateRef: ${{ values.templateRef | dump }}
        version: ${{ values.templateVersion | dump }}
    YAML
    git status --short -- templates/lab-service/
    ```

    The GitHub action module is already registered in `packages/backend/src/index.ts`. For an existing GitOps repository use `publish:github:pull-request`, as in `templates/node-service/template.yaml`. For GitLab, the equivalent new-repo and existing-repo actions are `publish:gitlab` and `publish:gitlab:merge-request`. **Gap to fix** if adopting GitLab. Add `@backstage/plugin-scaffolder-backend-module-gitlab` to `packages/backend/package.json` and `packages/backend/src/index.ts`, configure `integrations.gitlab` in app config with a secret-backed credential, change the picker host and action input schema, and confirm the actions in `/create/actions`. The generated XRD workflow is configured for GitHub in this lab. [Backstage template configuration](https://backstage.io/docs/features/software-templates/configuration/) · [Built-in action modules](https://backstage.io/docs/features/software-templates/builtin-actions/)

    **Gap to fix for Task 5.** `spec.scaffoldedFrom` above is proposed lab metadata on the generated Component. It records provenance and requires future tooling to compare versions and propose reviewed PRs against the exact GitOps source. Keep a version and a resolvable source revision for each release. An XRD form needs equivalent persisted provenance on the XR and a tested Ingestor mapping if it is to appear on the ingested entity.

3. **Register the template once.** Append a Location document to `backstage/catalog-info.yaml`. This file is already a source in both app configurations.

    ```yaml
    ---
    apiVersion: backstage.io/v1alpha1
    kind: Location
    metadata:
      name: lab-service-templates
    spec:
      targets:
        - ./templates/lab-service/template.yaml
    ```

    With `spec.type` omitted, relative targets inherit the enclosing file or URL location. `Location` points the catalog to YAML. The referenced `kind: Template` entity defines the form. Keep `template:default/lab-service` stable and use one registration route per environment. Make title or owner changes in place. If moving an existing entity to a different file, update its single registration. Inspect the catalog processing status and entity ref after the move. **Gap to fix** is verifying the reported removed/re-added behavior on the current catalog change. [Catalog descriptor format](https://backstage.io/docs/features/software-catalog/descriptor-format/#kind-location)

4. **Wire deployment to GitOps and choose the resource's catalog source.** Open **Deploy Kubernetes Application (GitOps)** to deploy an existing image. To create a variant, run this from PlatformBackstage in Bash, then add a Location using step 3 with target `./templates/lab-service-deploy/template.yaml`.

    ```bash
    test ! -e templates/lab-service-deploy &&
      cp -R templates/node-service templates/lab-service-deploy &&
      sed -i -e 's/^  name: deploy-k8s-app$/  name: lab-service-deploy/' \
        -e 's/^  title: Deploy Kubernetes Application (GitOps)$/  title: Deploy a lab service (GitOps)/' \
        templates/lab-service-deploy/template.yaml
    ```

    Keep both render steps. `skeleton/app/` supplies the Kustomization, Deployment, Service and Ingress under `gitops/applications/<name>/`. `skeleton/argocd/` supplies `gitops/argocd/apps/<name>.yaml`. The GitHub PR targets PlatformProject `main`. Review the destination namespace, hostname, image and app source path. After approval and merge, `gitops/argocd/root-application.yaml` discovers the child Application and the child deploys the workload.

    For the Crossplane path, the generated form's PR writes the XR and any Kustomize change under `platform-apis/<api>/claim/`. The `platform-api-<api>-claim` Argo CD Application reconciles it from `main`, and Crossplane reconciles the XR and composed resources. At the observed PlatformProject revision `4f04d09`, XBucket, XQueue and XDatabase are cluster-scoped v2 XRs. XApplication is namespaced and the request Application targets `platform-apps`. For these APIs, review both the request entity and any separate workload entity generated from the Deployment.

    The lab's handwritten deployment and XRD flows let Ingestor generate catalog entries from resource metadata. See `templates/node-service/skeleton/app/deployment.yaml` for `terasky.backstage.io/add-to-catalog` and `terasky.backstage.io/owner`. The static repository example in step 2 instead renders its own `catalog-info.yaml` from the skeleton into the created source repository. Register that descriptor through an approved Location pointing to its exact GitHub URL. Keep it outside Argo CD's rendered manifest list, and use a distinct entity ref if both a source Component and a workload Component need to exist. **Gap to fix** if you need catalog descriptors for a deployment today. The existing deployment skeleton has no `catalog-info.yaml`.

5. **Connect entity-page tabs and verify visibility.** This app uses `createApp` and frontend extensions in `packages/app/src/App.tsx` and `app-config.yaml`. Register frontend dependencies in `packages/app/package.json`, backend dependencies and modules in `packages/backend/package.json` and `packages/backend/src/index.ts`, and keep matching RBAC and runtime Secret references in the platform repository's `gitops/argocd/apps/backstage.yaml`. Pin compatible packages and check the new-frontend exports for the selected release before building. Use the existing image workflow under `.github/workflows/` and promote the candidate digest through the Backstage Argo CD Application.

    | View | Package and entity mapping | Gap to fix |
    | --- | --- | --- |
    | Kubernetes | Installed `@backstage/plugin-kubernetes` and `@backstage/plugin-kubernetes-backend`. Set `backstage.io/kubernetes-id` on the entity and the same label on resources and pod templates, or use `backstage.io/kubernetes-label-selector`. Use `backstage.io/kubernetes-namespace` when you need to scope the match. For ingested entities, set metadata in the workload or composition using the Ingestor mapping. | Exercise actual selectors and reader permissions in `app-config.production.yaml` and `gitops/argocd/apps/backstage.yaml`. Metrics lookup is disabled in the portal. [Backstage Kubernetes configuration](https://backstage.io/docs/features/kubernetes/configuration/) |
    | Argo CD | The verified package is `@backstage-community/plugin-argocd` with `@backstage-community/plugin-argocd-backend`. Register its new-frontend plugin and translations and configure the backend instance with read-only Argo CD access. In `catalog-info.yaml` or the Ingestor mapping, set `argocd/app-name` for one Application or `argocd/app-selector` for a label query. Use `argocd/app-namespace: argocd` where applicable. | `kubernetesIngestor.argoIntegration` is already enabled. The status UI still needs wiring and verification for the direct deployment and the four shared Crossplane request Applications. [Argo CD frontend](https://github.com/backstage/community-plugins/blob/main/workspaces/argocd/plugins/argocd/README.md) · [Argo CD backend](https://github.com/backstage/community-plugins/blob/main/workspaces/argocd/plugins/argocd-backend/README.md) |
    | Crossplane | The TeraSky `crossplane-resources-frontend` and `crossplane-resources-backend` packages are registered. Use the generated Ingestor entity with its Crossplane annotations, cluster, XR identity and type (such as `crossplane-xr`). | Verify status, tables, graph and events from a chosen XR for every API. At the observed PlatformProject revision, the dedicated Backstage Crossplane reader explicitly names XBucket and its S3 Bucket. Add scoped access for the remaining kinds as needed. [Crossplane frontend setup](https://terasky-oss.github.io/backstage-plugins/plugins/crossplane/frontend/install/) |
    | CI/CD | Use `@backstage-community/plugin-github-actions/alpha` in `App.tsx`, with the package itself in `packages/app/package.json`. Set `github.com/project-slug: owner/repo` in the entity descriptor or mapping. Point it to the repo that actually owns the workflow. The portal's own descriptor already has a slug. | Add and verify the tab against a real workflow run. The tracked main repositories already have delivery workflow examples. A GitOps-only resource can link its deployment PR separately. [GitHub Actions plugin](https://github.com/backstage/community-plugins/blob/main/workspaces/github/plugins/github-actions/README.md) |
    | Kyverno | TeraSky ships `@terasky/backstage-plugin-kyverno-policy-reports` and `@terasky/backstage-plugin-kyverno-policy-reports-backend`. Start with the same Kubernetes entity ID or selector and namespace, plus the Ingestor's Crossplane mapping for XR entities. The documented integration uses associated resources, with no separate required Kyverno entity annotation. Configure permissions in `app-config.yaml` and report read access in the platform repository. | Verify the selected release can read the live namespaced and cluster report APIs and display a CEL policy finding. Confirm portal visibility since the current backend registers the allow-all permission policy. [Kyverno frontend setup](https://terasky-oss.github.io/backstage-plugins/plugins/kyverno/frontend/install/) · [Kyverno backend permissions](https://terasky-oss.github.io/backstage-plugins/plugins/kyverno/backend/configure/) |

    For a pilot, choose and pin compatible plugin releases in the workspace manifests. Add only the imports and feature entries for the views you are enabling.

    ```tsx
    // packages/app/src/App.tsx imports
    import argocdPlugin, { argocdTranslationsModule } from '@backstage-community/plugin-argocd';
    import githubActionsPlugin from '@backstage-community/plugin-github-actions/alpha';
    import { kyvernoPolicyReportsPlugin } from '@terasky/backstage-plugin-kyverno-policy-reports/alpha';

    // Add each selected feature to the existing createApp features array.
    // argocdPlugin, argocdTranslationsModule, githubActionsPlugin, kyvernoPolicyReportsPlugin,
    ```

    ```ts
    // packages/backend/src/index.ts, before backend.start()
    backend.add(import('@backstage-community/plugin-argocd-backend'));
    backend.add(import('@terasky/backstage-plugin-kyverno-policy-reports-backend'));
    ```

    Insert the Argo CD instance in `app-config.production.yaml` and set `ARGOCD_API_URL` to a backend-reachable, trusted endpoint. Supply `ARGOCD_READ_TOKEN` through a Secret reference in the platform repository's `gitops/argocd/apps/backstage.yaml`. Give the token Application read access and keep Argo CD write actions out of the portal flow. If enabling Kyverno, configure `kyverno.enablePermissions: true` together with the actual permission policy and scoped report RBAC.

    ```yaml
    argocd:
      appLocatorMethods:
        - type: config
          instances:
            - name: k3s-lab
              url: ${ARGOCD_API_URL}
              token: ${ARGOCD_READ_TOKEN}
    ```

    On the static Backstage Component in `catalog-info.yaml`, merge the pilot mapping into its existing annotations. For an Ingestor-owned entity, set the corresponding fields at the workload or composition source as shown in step 4.

    ```yaml
    argocd/instance-name: k3s-lab
    argocd/app-name: backstage
    argocd/app-namespace: argocd
    github.com/project-slug: pioneershahid/platform-engineering-lab
    ```

6. **Add a team and its owners.** Put the example documents below in `catalog/org.yaml`. Add a Location in `catalog-info.yaml` using the pattern in step 3 and `targets: [./catalog/org.yaml]`. Add `User` to `catalog.rules` in both `app-config.yaml` and `app-config.production.yaml`. Both current allowlists include Group. **Gap to fix** for User ingestion is extending the allowlist. Example names are placeholders. [Group and User descriptors](https://backstage.io/docs/features/software-catalog/descriptor-format/#kind-group)

    ```yaml
    apiVersion: backstage.io/v1alpha1
    kind: Group
    metadata:
      name: example-team
    spec:
      type: team
      profile:
        displayName: Example Team
      children: []
    ---
    apiVersion: backstage.io/v1alpha1
    kind: User
    metadata:
      name: example-developer
    spec:
      memberOf: [example-team]
    ```

    Put `spec.owner: group:default/example-team` on a Component, Resource or Template. On an ingested Deployment or XR, pass the group ref via `terasky.backstage.io/owner` in the manifest or generated form. The owner ref creates the catalog relationship and populates the owner picker. User membership is catalog data. Access to the portal and permission to approve its PRs come from the configured authentication and GitHub permissions.

7. **Verify the full flow.**

    - In **Create**, confirm the handwritten template appears after its `catalog-info.yaml` Location is processed. For a generated form, record that it is absent before the XRD activation PR. After approval, verify its definition Application, XRD establishment and Ingestor discovery before expecting it in **Create**. If the form stays absent, inspect Backstage logs and check the allowed cluster, opted-in XRD and service-account list/read access in `gitops/argocd/apps/backstage.yaml`.
    - Use an approved disposable test name. In the template task output, open the GitHub PR and check it targets `main`, writes the expected GitOps paths and updates the Kustomize resources where required. Keep approval and merge in GitHub.
    - On `ssh ubuntu@192.168.1.89`, check the synced revision and XR conditions after merge. Replace the example request name with the one from the PR.

    ```bash
    sudo kubectl -n argocd get application platform-api-xapplication platform-api-xapplication-claim
    sudo kubectl wait --for=condition=Established xrd/xapplications.platform.io --timeout=120s
    sudo kubectl -n argocd get application platform-api-xapplication-claim \
      -o jsonpath='{.status.sync.revision}{" "}{.status.sync.status}{" "}{.status.health.status}{"\n"}'
    request=lab-smoke
    sudo kubectl -n platform-apps wait --for=condition=Synced "xapplications.platform.io/$request" --timeout=180s
    sudo kubectl -n platform-apps wait --for=condition=Ready "xapplications.platform.io/$request" --timeout=180s
    sudo kubectl -n platform-apps describe xapplications.platform.io "$request"
    sudo kubectl -n platform-apps rollout status "deployment/$request" --timeout=180s
    ```

    - For XBucket, XQueue and XDatabase, omit `-n platform-apps` on XR commands and use the matching `*-claim` Application and composed kind from its [API walkthrough](developer-guide.md#platform-api-walkthroughs). For the handwritten direct deployment, use its named Application and check the Deployment in its own namespace.
    - Verify the catalog entity ref, owner and resource mapping once the Ingestor refreshes. Compare the portal's Argo CD revision and Crossplane conditions with the commands above. On a CI or Kyverno-enabled entity, compare the CI tab to the correct repo's workflow run and the policy report to a known finding for the same resource. Keep repo, template and catalog identities stable on repeated refreshes.
