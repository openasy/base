#!/bin/bash
# Builds the three images and runs test/product on both runtimes, read-only as compose does. Needs Docker.
set -eu
cd "$(dirname "$0")/.."
for t in build:base-build runtime:base agent:base-agent; do docker build -q --target "${t%:*}" -t "openasy-test/${t#*:}" . >/dev/null; done
check() { # base, the user it runs as, the command
  docker build -q --build-arg BASE="$1" --build-arg DATA_OWNER="$2" -t "openasy-test/product-$1" test/product >/dev/null
  docker run -d --rm --name "openasy-test-$1" --read-only --tmpfs /tmp -e PORT=8080 -p 127.0.0.1::8080 "openasy-test/product-$1" "${@:3}" >/dev/null
  trap 'docker stop -t 1 "openasy-test-$1" >/dev/null 2>&1 || true' RETURN
  local port got want
  port=$(docker port "openasy-test-$1" 8080 | head -1 | cut -d: -f2)
  for _ in $(seq 1 30); do curl -sf "localhost:$port/healthz" >/dev/null && break; sleep 0.5; done
  got=$(curl -s "localhost:$port/")
  want="{\"user\":$2,\"yaml\":1,\"web\":\"built\",\"buildTools\":false,\"tests\":false}"
  [ "$got" = "$want" ] || { echo "FAIL $1: $got"; return 1; }
  docker inspect --format '{{json .Config.Healthcheck.Test}}' "openasy-test/product-$1" | grep -q healthz || { echo "FAIL $1: no health check"; return 1; }
  echo "ok $1"
}
check base 65532 server/main.ts
check base-agent 1000 node server/main.ts
