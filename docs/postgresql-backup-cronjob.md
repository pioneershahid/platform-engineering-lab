# PostgreSQL backup CronJob design

Backstage uses PostgreSQL 15 at `backstage-postgresql.backstage.svc:5432`, database and role `backstage`. Its existing database PVC is node-local. Use a separate, restricted off-node backup volume and test restoring onto a disposable PostgreSQL 15 instance. The storage and CronJob below are proposals. There is no live backup schedule change.

## Schedule and retention

Use a daily schedule at 02:15 UTC and retain 14 daily verified backups. The CronJob starts suspended and uses `Forbid` to avoid overlapping dumps. The platform operator owns the monthly restore drill. A retention process should remove only verified archives older than the agreed window and must preserve the latest known-good backup. Monitor failed Jobs and alert when the age of the last verified backup exceeds the expected schedule.

Before activation, pin the approved PostgreSQL 15 client image by digest. Provision a separate PVC `backstage-backup-off-node` using storage independent of `platform-control-plane`. Use an encrypted NAS share with snapshots on a storage device independent of the K3s VM and its Proxmox host. The only observed cluster StorageClass is `local-path`. The backup PVC still needs a NAS export and a compatible PV or provisioner. Until that is available, copy the first verified dump to an encrypted off-node workstation or NAS using the runbook. Verify permissions for UID/GID 65532 on the scheduled backup mount, and verify PostgreSQL network access and policy for the reader. The draft uses the existing Secret `backstage-postgresql` key `user-password`; only the workload should access its value. No Kubernetes API access is needed.

Open the [suspended CronJob draft](drafts/backstage-postgresql-backup.yaml) to review the manifest. The file is under `docs/drafts/`, outside the paths reconciled by Argo CD.

Stage the archive and checksum on the same filesystem and publish them together only after archive listing succeeds. Use storage encryption and restrict operator access because the dump contains portal data. A monthly restore drill should verify the checksum, use `pg_restore --exit-on-error --single-transaction` into an empty disposable database, and start an isolated Backstage instance against it. Restore to the live database is a separate approved operation. Client image, volume behavior, backup duration, and recovery are unverified. [Kubernetes CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/) · [PostgreSQL 15 pg_dump](https://www.postgresql.org/docs/15/app-pgdump.html)
