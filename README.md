# OpenAsy base images

The images every [OpenAsy](https://github.com/openasy) product, agent and server is built from and runs on. A host that
runs several products keeps these layers once, and a new Node or a security fix in Debian is one change here.

| Image | For | What is in it |
| --- | --- | --- |
| `ghcr.io/openasy/base-build` | Building a product | Node, npm and `openasy-build` |
| `ghcr.io/openasy/base` | Running a product | Node on distroless Debian: no shell, no package manager, user 65532 |
| `ghcr.io/openasy/base-agent` | Agents and products that need ssh, git, OpenSSL or OpenVPN | Node on Debian slim, with a `node` user (1000) and `/data` |

Both runtimes set `NODE_ENV`, `PORT`, the working directory `/app`, a health check on `/healthz` and the command.

## A product's Dockerfile

```dockerfile
FROM --platform=$BUILDPLATFORM ghcr.io/openasy/base-build:0.1.0 AS build
COPY . .
RUN --mount=type=cache,target=/root/.npm openasy-build

FROM ghcr.io/openasy/base:0.1.0
COPY --from=build /out /
ENV ALERTS_DB=/data/alerts.db
VOLUME /data
EXPOSE 8080
```

`openasy-build` installs the locked packages, runs `npm run build`, removes what only the build and the web pages need,
and leaves `/out/app` (`server`, `dist`, the production packages and `openapi.json`) and an empty `/out/data`. Name
other files to ship as arguments: `openasy-build cli/openasy-vpn.ts`. On `base-agent`, set `DATA_OWNER=1000`.

The product is built once, on the machine's own platform, and used for amd64 and arm64: its production packages must be
plain JavaScript. A binary it needs is fetched for `TARGETARCH`.

## Development

```bash
test/run.sh   # builds the three images and runs a small product on both runtimes; needs Docker
```

Base images are pinned by digest and Dependabot proposes new ones. A tag `vX.Y.Z` publishes the three images for
amd64 and arm64, signed with cosign, each with an SBOM. Products then move to that version through their own
Dependabot updates.

## Scans

CI scans these images, and each product's CI scans its own (ADR 0027). Every Monday `.github/workflows/scan.yml` scans
the latest released image of every repository and fails when one has a high or critical vulnerability with a fix: that
product needs a release. `scripts/scan-released.sh crm vpn` does the same for some of them on your computer.

## Licence

[Apache-2.0](./LICENSE)
