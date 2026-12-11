# Portfolio delivery example

The original example follows the LAN portfolio's PHP and Apache Dockerfile pattern and container port 80. The actual portfolio source stays in LAN Git. Add the example source at `examples/portfolio/` to enable its workflow. The example uses the `portfolio-cicd-demo` XApplication and host `portfolio-cicd-demo.platform.home.arpa`.

1. Open a PR touching `examples/portfolio/`. GitHub Actions runs PHP syntax and output checks, builds the Dockerfile and checks HTTP on port 80. The PR run does not publish or open a second PR.
2. Merge the reviewed source change. The workflow publishes a SHA tag to `ghcr.io/pioneershahid/platform-engineering-lab`, captures the digest and uses the repository's built-in token to propose changing only the example claim's image. The job explicitly requests Contents and Pull requests write. The repository must allow GitHub Actions to create pull requests.
3. Review the digest PR. GHCR creates a new package as private. If the run could not pull the digest anonymously, it opens a draft. In the package settings, change this example package to Public after reviewing its contents. Run the workflow manually with dry run disabled if needed and confirm the digest is anonymously pullable before making the PR ready. The seed image stays active until promotion.
4. After merging the digest PR, verify the rollout and HTTP response. CI never calls Kubernetes.

```bash
sudo kubectl -n argocd get application platform-api-xapplication-claim
sudo kubectl -n platform-apps rollout status deployment/portfolio-cicd-demo --timeout=120s
sudo kubectl -n platform-apps get deployment portfolio-cicd-demo -o jsonpath='{.spec.template.spec.containers[0].image}'
curl --fail -H 'Host: portfolio-cicd-demo.platform.home.arpa' http://192.168.1.89/
```

Revert the digest promotion through a new Git PR to roll back. The normal Backstage app onboarding workflows still support cross-repository promotion through a separately scoped `GITOPS_PR_TOKEN`.
