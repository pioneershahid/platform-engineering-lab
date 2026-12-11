# Request a DynamoDB table with XDatabase

A disposable on-demand table on Floci passed creation, numeric partition-key, and item write, read, and delete checks. Crossplane reconciliation is unverified. This draft creates one DynamoDB table per request.

1. In **Create**, select **XDatabase** after activation. Enter a resource name and external table name such as `inventory-items`, and choose `platform-team`. The region is `us-east-1`. The default partition key is `id`, type `S` (string). Select `N` for a number key. The composition uses on-demand billing with one partition key.
2. Review the `backstage/` PR for the XDatabase manifest under `platform-apis/xdatabase/claim` and for its Kustomize entry. Confirm the partition key and type with the application owner before merge. The draft treats them as immutable.
3. After approved sync, verify the proposed `platform-api-xdatabase-claim` Argo CD Application, XDatabase, and composed Table. Use Floci `dynamodb describe-table` to check `ACTIVE`, the key schema, and billing mode without reading any items.
4. Verify the Backstage entity and associated resource status. The draft preserves the table on request deletion. Retiring the actual table needs separate approval.

```bash
sudo kubectl -n argocd get application platform-api-xdatabase-claim
sudo kubectl get xdatabases.platform.io inventory-items
sudo kubectl get tables.dynamodb.aws.crossplane.io
```

> Screenshot placeholder — XDatabase form and table status.
