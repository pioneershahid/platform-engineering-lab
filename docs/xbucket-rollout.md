# XBucket rollout

The platform release PRs separate adoption, function installation, retirement, and API activation. The active application is `platform-api-xbucket-claim`. The two raw S3 buckets stay in the separate `aws-buckets` directory and Application.

1. [Adopt aws-buckets](https://github.com/pioneershahid/platform-engineering-lab/pull/9). Confirm `platform-root` tracks the existing Application and both raw Bucket resources stay Ready.
2. [Install the pinned functions](https://github.com/pioneershahid/platform-engineering-lab/pull/10). Wait for `function-go-templating` and `function-auto-ready` to report Installed and Healthy.
3. [Retire only demo-bucket](https://github.com/pioneershahid/platform-engineering-lab/pull/11). Confirm the claim Application tracks only the demo request and that Floci reports zero current objects, object versions, and delete markers. The PR temporarily allows an empty desired inventory so Argo CD can prune the sole claim. Verify the claim, its managed Bucket, and its external bucket are absent before moving on.
4. [Enable XBucket](https://github.com/pioneershahid/platform-engineering-lab/pull/12). The release keeps the `xbucket-floci` Composition name and restores the default empty-prune safeguard. Verify the opt-in form, Git PR target, resulting reconciliation, and the actual Floci bucket settings on a uniquely named request.
5. [Backstage catalog release](https://github.com/pioneershahid/platform-backstage/pull/1). Only promote the image that unregisters the raw form after XBucket is available and the form passes its acceptance check. The external TechDocs reader is in a separate blocked PR.

For rollback, use the specific release PR's instructions. Reverting the retirement creates a new bucket with the same name if the old one is gone, so it does not restore prior object data.
