# PostgreSQL backup CronJob design

Backstage uses PostgreSQL 15 at `backstage-postgresql.backstage.svc:5432`, database and role `backstage`. Its existing database PVC is node-local. Use a separate, restricted off-node backup volume and test restoring onto a disposable PostgreSQL 15 instance. The storage and CronJob below are proposals. There is no live backup schedule change.

## Schedule and retention

Proposed schedule is daily at 02:15 UTC. The CronJob starts suspended and uses `Forbid` to avoid overlapping dumps. Approve an off-node volume with a retention policy, for example 14 daily backups, and define ownership of recovery tests. A retention process should remove only verified archives older than the agreed window and must preserve the latest known-good backup. Monitor failed Jobs and alert when the age of the last verified backup exceeds the expected schedule.

Before activation, pin the approved PostgreSQL 15 client image by digest. Provision a separate PVC `backstage-backup-off-node` using storage independent of `platform-control-plane`. Verify permissions for UID/GID 65532 on that mount, and verify PostgreSQL network access and policy for the reader. The draft uses the existing Secret `backstage-postgresql` key `user-password`; only the workload should access its value. No Kubernetes API access is needed.

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: backstage-postgresql-backup
  namespace: backstage
spec:
  schedule: "15 2 * * *"
  timeZone: Etc/UTC
  suspend: true
  concurrencyPolicy: Forbid
  startingDeadlineSeconds: 1800
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 3
  jobTemplate:
    spec:
      backoffLimit: 1
      activeDeadlineSeconds: 1800
      template:
        spec:
          automountServiceAccountToken: false
          restartPolicy: Never
          securityContext:
            runAsNonRoot: true
            runAsUser: 65532
            runAsGroup: 65532
            fsGroup: 65532
            seccompProfile:
              type: RuntimeDefault
          containers:
            - name: pg-dump
              image: postgres:15
              securityContext:
                allowPrivilegeEscalation: false
                capabilities:
                  drop: [ALL]
              env:
                - name: PGHOST
                  value: backstage-postgresql.backstage.svc
                - name: PGDATABASE
                  value: backstage
                - name: PGUSER
                  value: backstage
                - name: PGPASSWORD
                  valueFrom:
                    secretKeyRef:
                      name: backstage-postgresql
                      key: user-password
              command:
                - /bin/sh
                - -ec
                - |
                  umask 077
                  stamp=$(date -u +%Y%m%dT%H%M%SZ)
                  staging=$(mktemp -d "/backups/.partial.${stamp}.XXXXXX")
                  trap 'rm -f -- "$staging/backstage.dump" "$staging/SHA256SUMS"; rmdir -- "$staging"' EXIT
                  pg_dump --format=custom --file="$staging/backstage.dump"
                  test -s "$staging/backstage.dump"
                  pg_restore --list "$staging/backstage.dump" >/dev/null
                  (cd "$staging" && sha256sum backstage.dump > SHA256SUMS)
                  mv -T -- "$staging" "/backups/backstage-$stamp"
                  trap - EXIT
              volumeMounts:
                - name: archive
                  mountPath: /backups
              resources:
                requests:
                  cpu: 100m
                  memory: 128Mi
                limits:
                  cpu: 500m
                  memory: 512Mi
          volumes:
            - name: archive
              persistentVolumeClaim:
                claimName: backstage-backup-off-node
```

Stage the archive and checksum on the same filesystem and publish them together only after archive listing succeeds. Use storage encryption and restrict operator access because the dump contains portal data. A monthly restore drill should verify the checksum, use `pg_restore --exit-on-error --single-transaction` into an empty disposable database, and start an isolated Backstage instance against it. Restore to the live database is a separate approved operation. Client image, volume behavior, backup duration, and recovery are unverified. [Kubernetes CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/) · [PostgreSQL 15 pg_dump](https://www.postgresql.org/docs/15/app-pgdump.html)
