# Backstage for the Platform Engineering Lab

The portal source, application configuration, catalog and templates live in this directory. The [platform documentation](../docs/index.md) and MkDocs configuration live at the repository root. Start with the [architecture guide](../docs/architecture.md) for the full layout.

## Develop locally

From the repository root, enter `backstage/`. Use the Node version from the [image workflow](../.github/workflows/backstage-image.yml) and enable Corepack.

```shell
cd backstage
corepack enable
yarn install --immutable
yarn start
```

Open [http://localhost:3000](http://localhost:3000). Local development uses file-based catalog locations and an empty Kubernetes cluster list. TechDocs reads the site source from GitHub `main`. Local Backstage runs the generator in Docker, and the K3s overlay runs MkDocs inside the portal container. Use the [TechDocs build command](../docs/techdocs-publishing.md#prepare-and-publish) to preview docs from your working tree.

```shell
yarn tsc
yarn build:backend
```

## Maintain and release

- [Catalog and plugins](../docs/catalog-and-plugins.md) describes the checked-in catalog, the hand-written application template, and generated Crossplane request forms.
- [Backstage image promotion](../docs/k3s-operations.md#promote-or-roll-back-the-backstage-image) explains the build summary, the digest pin and the Argo CD rollout.
- [TechDocs generation and publishing](../docs/techdocs-publishing.md) covers the shared documentation site.
