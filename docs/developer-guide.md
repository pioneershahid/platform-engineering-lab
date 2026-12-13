# Request a service in the lab

Open [Backstage](http://backstage.platform.home.arpa) on the trusted LAN. Guest access is still enabled. GitHub repository permissions govern who can approve a PR to `pioneershahid/platform-engineering-lab`. Merging into an active GitOps path can change the cluster.

## Deploy an existing image today

In **Create**, use **Deploy Kubernetes Application (GitOps)**. Enter a lowercase DNS-compatible name, an accessible image, container port, replicas, description, and owner, usually `platform-team`. The template writes `gitops/applications/<name>/` and `gitops/argocd/apps/<name>.yaml`. Review the image, resource and port settings, namespace, and hostname in the PR before an authorized reviewer merges.

Open [Argo CD](http://argocd.platform.home.arpa) and verify that the application is Synced and Healthy. In Backstage, find the opted-in Deployment component and check its Kubernetes view. Confirm LAN DNS for `<name>.platform.home.arpa` and check the application endpoint.

```bash
app=my-api
sudo kubectl -n argocd get application "$app"
sudo kubectl -n "$app" get deployment,pods,svc,ingress
```

Run cluster checks on `ssh ubuntu@192.168.1.89`.

## Platform API walkthroughs

XBucket is the chosen default for new buckets. The updated XBucket and the other APIs below are local drafts. Their generated forms appear only after approved GitOps activation and Ingestor discovery. Existing Floci buckets can still be checked in Argo CD and Kubernetes.

| API | Walkthrough | First release check |
| --- | --- | --- |
| XBucket | [Request a private bucket](https://github.com/pioneershahid/platform-backstage/blob/main/docs/request-xbucket.md) | Confirm the opted-in form is visible before releasing the app configuration that removes the raw form. |
| XQueue | [Request a standard queue](https://github.com/pioneershahid/platform-backstage/blob/main/docs/request-xqueue.md) | Confirm the Ingestor form, PR, Crossplane reconciliation, and emulator read-back. |
| XDatabase | [Request an on-demand DynamoDB table](https://github.com/pioneershahid/platform-backstage/blob/main/docs/request-xdatabase.md) | Verify the generated key schema and emulator table metadata. |
| XApplication | [Deploy an existing image through Crossplane](https://github.com/pioneershahid/platform-backstage/blob/main/docs/request-xapplication.md) | Verify all three workload resources and the separate deployment catalog entry. |

For changes after creation, use [Edit an existing request](edit-a-request.md). The [manual raw Bucket procedure](creating-a-bucket-manually.md) documents the retained reference.
