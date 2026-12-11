# Catalog and plugin reference

| Item | Expected portal behavior |
| --- | --- |
| Owners | `backstage/catalog-info.yaml` declares the `platform-team` Group and the `backstage` and `platform-kyverno-audit` Components. The generated Owner picker selects a catalog Group and puts its reference in `terasky.backstage.io/owner`. |
| Existing app deployment form | `templates/node-service/template.yaml` is registered. It creates a PR for existing images and annotates the generated Deployment for discovery. |
| Raw bucket example | `templates/s3-bucket` is an unregistered reference on this app branch. Existing deployments require a new image for that registration change. |
| Generated forms | TeraSky Kubernetes Ingestor 4.3.0 reads eligible XRDs from `k3s-lab`. Each draft XRD explicitly opts in. Names, owners, namespaces for namespaced APIs, schema fields, and Git publication appear in the generated form. |
| Workload catalog | The Ingestor opts workloads in via `terasky.backstage.io/add-to-catalog`. The XApplication proposal registers its Deployment in Backstage namespace `platform-apps` and adds a Kubernetes selector. The request and workload should have distinct entity references. |
| Kubernetes and Crossplane | The Kubernetes plugin reads matching workloads using the Backstage service account. TeraSky Crossplane Resources links ingested requests and composed resources. Queue, Table, and the new XR reads need explicit RBAC before activation. |
| Argo CD | The Ingestor has Argo integration enabled. A future status card should show sync, health, revision, and a link using read-only Application access. Sync and policy results are separate signals. |
| Policy feedback | Planned Kyverno audit reports appear first in operator commands and as a separate catalog status after the report API and visibility rules are approved. No policy plugin is installed by this draft. |
| Search and TechDocs | Search has catalog and TechDocs collators. TechDocs source builds from the root `mkdocs.yml`. The deployed portal builds with MkDocs, and CI generates a review artifact. See the [TechDocs guide](techdocs-publishing.md). |

Local Backstage has an empty cluster list and reads static catalog files from the checkout. The deployed portal loads static sources from GitHub main and reads Kubernetes from inside K3s. Changes to package or runtime app configuration require an image build and promotion.
