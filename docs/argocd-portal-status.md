# Argo CD ownership and portal status

## aws-buckets ownership review

The local manifest matches the live `argocd/aws-buckets` spec at revision `37ca7e2`. Both omit the `resources-finalizer.argocd.argoproj.io` finalizer. The live Application was created outside `platform-root`; its observed inventory did not list `aws-buckets`.

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: aws-buckets
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/pioneershahid/platform-engineering-lab.git
    targetRevision: main
    path: buckets
    directory:
      recurse: true
  destination:
    server: https://kubernetes.default.svc
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
```

| If merged | Expected effect |
| --- | --- |
| Root syncs `gitops/argocd/apps/aws-buckets.yaml` | `platform-root` adds the existing Application to its inventory and reconciles its declared spec and tracking metadata. Check for tracking or shared-resource warnings before relying on adoption. |
| No root-managed Application manifest is removed | No root prune is expected from this branch. The currently tracked child Applications remain declared. |
| `aws-buckets` continues to read the same `buckets/` tree | No child prune is expected. `first-bucket` and `second-bucket` remain in Git with the same specs. Draft APIs are outside all active paths. |
| Later removal of the Application file | The root can prune the Application. With no resources finalizer, deleting the Application normally leaves its managed resources. An explicit cascade or later finalizer changes this behavior. |
| Later removal of a raw bucket file while the child remains active | The child can prune the Bucket. Those existing raw managed resources use `deletionPolicy: Delete`, which can delete the underlying Floci bucket. |

Tracking behavior and exact metadata after a merge are unverified. The review did not sync or delete anything. [Application manifest](../gitops/argocd/apps/aws-buckets.yaml) · [Argo CD app deletion](https://argo-cd.readthedocs.io/en/stable/user-guide/app_deletion/)

## Read-only Backstage status card

Start with a Kubernetes-backed entity card so the portal can show sync, health, observed revision, and a link to the existing [Argo CD UI](http://argocd.platform.home.arpa). Reserve a proposed catalog annotation `platform.io/argocd-application` whose value is an Application name. Add it when generating static entities or via the existing component annotation mapping on ingested Deployments, after checking the matching Application. Use a shared value like `platform-api-xbucket-claim` on bucket request entities and label it as aggregate GitOps status. Show Crossplane resource conditions separately.

A small Backstage backend module would read the `argoproj.io/v1alpha1` Application in namespace `argocd` using the existing service account. It should authenticate portal callers, check the selected entity's access, validate the Application name against a server-side allowlist, and return only the display fields above. The card should render an unavailable or stale state when the read fails. Neither the frontend nor this endpoint needs an Argo admin password or token.

Proposed module config and Kubernetes RBAC below are design inputs. The module would define and validate these config keys. Extend the allowlist only when a new claim application is enabled.

```yaml
platformArgoStatus:
  clusterName: k3s-lab
  namespace: argocd
  uiBaseUrl: http://argocd.platform.home.arpa
  allowedApplications: [backstage, aws-buckets, platform-api-xbucket-claim]
```

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: backstage-argocd-status
  namespace: argocd
rules:
  - apiGroups: [argoproj.io]
    resources: [applications]
    resourceNames: [backstage, aws-buckets, platform-api-xbucket-claim]
    verbs: [get]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: backstage-argocd-status
  namespace: argocd
subjects:
  - kind: ServiceAccount
    name: backstage
    namespace: backstage
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: backstage-argocd-status
```

The existing Backstage ClusterRole already grants Application get/list/watch. A narrow Role does not remove that broader access. Before replacing the old rule, test what Ingestor Argo integration reads and adjust it separately if needed. Allow the status card after enabling real sign-in and a relevant Backstage access policy. This is separate from the current guest and allow-all settings.

If the team later chooses a community plugin using Argo CD's API, evaluate compatibility with Backstage 1.57's frontend system and approve a dedicated account granting only `applications, get` on the selected app project. No credential is created by this proposal. [Community Argo CD backend plugin](https://github.com/backstage/community-plugins/blob/main/workspaces/argocd/plugins/argocd-backend/README.md) · [Argo CD RBAC](https://argo-cd.readthedocs.io/en/stable/operator-manual/rbac/)
