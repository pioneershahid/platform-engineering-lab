# {{ values.name }}

{{ values.description }}

This repository contains a small containerized Node.js HTTP API and its Kubernetes deployment.

## GitOps bootstrap

Apply `argocd/application.yaml` once to register this repository with Argo CD. Argo CD then watches the `k8s/` directory. The GitHub Actions workflow builds the image and commits its immutable SHA reference back to this repository, which triggers the deployment sync.

After the first package is published, make the GitHub Container Registry package public so the cluster can pull it without registry credentials. The API responds with JSON at `/` and provides a `/healthz` endpoint for Kubernetes probes.
