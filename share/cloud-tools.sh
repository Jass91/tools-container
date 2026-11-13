#!/usr/bin/env bash
# Shim: acha C:\Projetos\tools-container (ou TOOLS_CONTAINER_DIR) e repassa o comando.
set -euo pipefail

resolve_tools_container() {
  if [[ -n "${TOOLS_CONTAINER_DIR:-}" ]]; then
    printf '%s\n' "$TOOLS_CONTAINER_DIR"
    return 0
  fi
  local dir parent
  dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  while true; do
    if [[ -f "${dir}/tools-container/bin/cloud-tools.sh" ]]; then
      printf '%s\n' "${dir}/tools-container"
      return 0
    fi
    parent="$(dirname "$dir")"
    if [[ "$parent" == "$dir" ]]; then
      return 1
    fi
    dir="$parent"
  done
}

if ! ROOT="$(resolve_tools_container)"; then
  echo "tools-container nao encontrado. Defina TOOLS_CONTAINER_DIR." >&2
  exit 1
fi

if [[ ! -f "$ROOT/bin/cloud-tools.sh" ]]; then
  echo "TOOLS_CONTAINER_DIR nao contem bin/cloud-tools.sh: $ROOT" >&2
  exit 1
fi

exec bash "$ROOT/bin/cloud-tools.sh" "$@"
