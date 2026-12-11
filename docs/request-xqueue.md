# Request a standard queue with XQueue

A disposable standard queue on Floci passed attribute and message send, receive, and delete checks. Creating a queue through Crossplane is unverified. This walkthrough starts after approved XQueue activation.

1. Open **Create** and choose **XQueue**. Enter a resource and external queue name such as `inventory-events` and select `platform-team`. The only proposed region is `us-east-1`. Choose a visibility timeout of 30, 60, or 120 seconds. The default is 30 seconds. This form offers standard queues.
2. Send the manifest to Git. Review the `backstage/` PR for a cluster-scoped XQueue under `platform-apis/xqueue/claim`. Confirm that Kustomize will include it and preserves other requests.
3. After approved merge, verify the proposed `platform-api-xqueue-claim` Argo CD Application, the XQueue, and its composed Queue. Verify the queue URL or attributes using Floci `sqs get-queue-url` or `get-queue-attributes`. Avoid receiving messages during a read-only check.
4. In Backstage, inspect the request entity and its Crossplane Resources view. The proposal keeps the external queue when the Kubernetes request is removed, so a separate retirement decision is required.

```bash
sudo kubectl -n argocd get application platform-api-xqueue-claim
sudo kubectl get xqueues.platform.io inventory-events
sudo kubectl get queues.sqs.aws.crossplane.io
```

> Screenshot placeholder — XQueue form and queue readiness.
