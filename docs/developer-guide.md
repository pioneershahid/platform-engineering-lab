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

## Request compute resources on Floci

After the compute definitions sync in Argo CD and Backstage discovers them, open **Create** and choose the request type below. Select your owner group and use a unique lab resource name. All requests use Floci in `us-east-1`.

| Form | Provisions | What to provide |
| --- | --- | --- |
| XEC2 | One EC2 instance | A lab AMI ID and existing subnet ID. The default instance type is `t3.micro`. |
| XECS | An ECS cluster | A cluster name. Task definitions and services are separate. |
| XEKS | An EKS control plane | An existing Floci EKS role ARN and at least two existing subnet IDs in different availability zones. Node groups are separate. |
| XLambda | A ZIP-based Lambda function | An existing Floci Lambda execution role ARN, runtime, handler, and the bucket and object key of an uploaded ZIP in Floci S3. |

Use **Runtime** for composition selection, or choose the matching `xec2-floci`, `xecs-floci`, `xeks-floci`, or `xlambda-floci` composition directly. Review the generated pull request for the manifest and its Kustomize entry under `platform-apis/<api>/claim`. After merge, check the matching `platform-api-<api>-claim` application in Argo CD, then check the request and its managed resource on the lab host.

```bash
sudo kubectl get xec2s,xecss,xekss,xlambdas
sudo kubectl get instances.ec2.aws.crossplane.io,clusters.ecs.aws.crossplane.io,clusters.eks.aws.crossplane.io,functions.lambda.aws.crossplane.io
```

Check for `Synced=True` and `Ready=True` on your request. For emulator read-back, use the lab AWS CLI profile with `--region us-east-1 --endpoint-url http://192.168.1.33:4566` and the matching `describe-instances`, `describe-clusters`, `describe-cluster`, or `get-function-configuration` command. The pinned provider cannot detect ZIP-only changes in S3. To deploy a revised ZIP through this form, upload it under a new object key and request a function with a new name.

The compute compositions use the same `Orphan` deletion policy as XQueue. Removing a request from Git leaves the corresponding Floci resource in place.


For changes after creation, use [Edit an existing request](edit-a-request.md). The [manual raw Bucket procedure](creating-a-bucket-manually.md) documents the retained reference.
