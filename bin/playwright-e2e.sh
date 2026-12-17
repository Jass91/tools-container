#!/usr/bin/env bash
# Roda Playwright E2E do frontend montado, com Chromium da imagem cloud-utils.
#
# Uso (API no host, ex. Compose :8080):
#   CLOUD_TOOLS_WORKDIR=/c/Projetos/FaturaEntregue/frontend \
#     bash ./bin/playwright-e2e.sh
#
# Args extras vão para `npx playwright test`:
#   bash ./bin/playwright-e2e.sh e2e/auth.spec.ts --project=chromium
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORKDIR="${CLOUD_TOOLS_WORKDIR:-$PWD}"

# No container, localhost/127.0.0.1 do host precisam virar host.docker.internal.
hostify() {
  local url="${1:-}"
  url="${url//127.0.0.1/host.docker.internal}"
  url="${url//localhost/host.docker.internal}"
  printf '%s\n' "$url"
}

export CLOUD_TOOLS_WORKDIR="$WORKDIR"
export CLOUD_TOOLS_ANON_NODE_MODULES="${CLOUD_TOOLS_ANON_NODE_MODULES:-1}"
export API_PROXY_TARGET="$(hostify "${API_PROXY_TARGET:-http://host.docker.internal:8080}")"
export MAILPIT_URL="$(hostify "${MAILPIT_URL:-http://host.docker.internal:8025}")"
export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD="${PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD:-1}"

# $0 placeholder + "$@" → disponíveis como "$@" dentro de bash -lc
exec bash "$ROOT/bin/cloud-tools.sh" bash -lc \
  'npm ci && npx playwright test "$@"' \
  playwright-e2e \
  "$@"
