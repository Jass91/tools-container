#!/usr/bin/env bash
# Constrói a imagem do toolbox. Contexto: docker/ ao lado deste script.
#
#   bash ./bin/build.sh
#   CLOUD_UTILS_IMAGE=cloud-utils:latest bash ./bin/build.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${CLOUD_UTILS_IMAGE:-cloud-utils:latest}"

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker nao encontrado no PATH." >&2
  exit 1
fi

exec docker build -t "$IMAGE" -f "$ROOT/docker/Dockerfile" "$ROOT/docker"
