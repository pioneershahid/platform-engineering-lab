# Deploy an existing image with XApplication

XApplication is installed in K3s. Use the hand-written GitOps deployment template if the generated form is unavailable in Backstage.

1. In **Create**, select **XApplication** and enter a unique lowercase resource name, such as `inventory-api`. Enter namespace `platform-apps`, owner `platform-team`, and a registry image the cluster can pull. The container port defaults to 8080. Choose one to three replicas, with one as the default. Choose a name whose derived hostname is unused.
2. Review the `backstage/` PR under `platform-apis/xapplication/claim`. Confirm the namespace is `platform-apps`, the image and port match, and the host `inventory-api.platform.home.arpa` has no conflicting ingress route.
3. After approved merge, check the `platform-api-xapplication-claim` Application and the generated Deployment, Service, and Ingress. Confirm the image pull, ready replica count, ingress class `traefik`, and the reachable HTTP route. LAN DNS must point to the existing Traefik ingress address.
4. In Backstage, use the Crossplane request entity for reconciliation and the deployment entity `component:platform-apps/inventory-api` for workload details. The composition uses a separate catalog namespace so the two entity references differ. Verify both after the Ingestor refreshes.

To enroll an existing source repository in application delivery, set the optional source repository field. Review the additional workflow PR and merge the request PR first. See [application onboarding](architecture.md#add-an-application).

```bash
sudo kubectl -n argocd get application platform-api-xapplication-claim
sudo kubectl -n platform-apps get xapplications.platform.io inventory-api
sudo kubectl -n platform-apps get deploy,svc,ingress,pods
```

> Screenshot placeholder — XApplication form, catalog component, and Kubernetes view.
