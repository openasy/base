# syntax=docker/dockerfile:1

# The images every OpenAsy product, agent and server is built from and runs on (ADR 0016, 0028). A host that runs
# several products keeps these layers once. Base images are pinned by digest (ADR 0027); Dependabot proposes updates.

FROM node:26.15.1-trixie-slim@sha256:a74d637856659a6f5bb7e8e815a0c9c0be1901711ae0d0279c1e8a53e8d0c27e AS node
RUN apt-get update && apt-get install -y --no-install-recommends binutils
# Without its symbol table Node is a quarter smaller and runs the same.
RUN mkdir -p /out/nodejs/bin /out/usr/lib && strip -o /out/nodejs/bin/node /usr/local/bin/node && cp -L /usr/lib/*/libatomic.so.1 /out/usr/lib/

# base-build: builds a product. Its output is the same for every platform, so products build it on the machine's own.
FROM node:26.15.1-trixie-slim@sha256:a74d637856659a6f5bb7e8e815a0c9c0be1901711ae0d0279c1e8a53e8d0c27e AS build
WORKDIR /app
COPY --chmod=755 openasy-build /usr/local/bin/

# base-agent: for programs that need tools of the operating system, such as ssh, git or OpenVPN.
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979 AS agent
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates libatomic1 libstdc++6 \
  && rm -rf /var/lib/apt/lists/* && useradd --uid 1000 --user-group --create-home node && install -d -o node -g node /data
COPY --from=node /out/nodejs/bin/node /usr/local/bin/node
WORKDIR /app
ENV NODE_ENV=production PORT=9100
HEALTHCHECK --interval=30s --timeout=3s --start-period=30s \
  CMD ["node", "-e", "fetch(`http://127.0.0.1:${process.env.PORT}/healthz`).then(r => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]
CMD ["node", "agent/main.ts"]

# base: runs a product. No shell, no package manager and no root.
FROM gcr.io/distroless/cc-debian13:nonroot@sha256:147226966a55b5d45e282d5c504872f2b0abcc2ef2a3a7eba44f8e175f872bdd AS runtime
COPY --from=node /out /
WORKDIR /app
ENV NODE_ENV=production PORT=8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=30s \
  CMD ["/nodejs/bin/node", "-e", "fetch(`http://127.0.0.1:${process.env.PORT}/healthz`).then(r => process.exit(r.ok ? 0 : 1), () => process.exit(1))"]
ENTRYPOINT ["/nodejs/bin/node"]
CMD ["server/main.ts"]
