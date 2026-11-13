#!/usr/bin/env bash
# Wrapper: roda CLIs do toolbox Docker (vercel, oci, terraform, dbmate, gcloud) sem instalar na máquina.
#
# Build:
#   bash ./bin/build.sh
#   # ou, no projeto: pnpm cloud-tools:build
#
# Uso:
#   bash ./bin/cloud-tools.sh vercel whoami
#   bash ./bin/cloud-tools.sh oci iam region list
#   bash ./bin/cloud-tools.sh terraform -chdir=deploy/oracle plan
#   bash ./bin/cloud-tools.sh dbmate status
#   bash ./bin/cloud-tools.sh gcloud auth application-default login --no-launch-browser
#   pnpm cloud-tools -- vercel whoami
#
# Auth:
#   Vercel: VERCEL_TOKEN ou VERCEL_BIT_US_TOKEN no ambiente (recomendado) e/ou
#     mount de ~/.local/share/com.vercel.cli (e ~/.config/com.vercel.cli se existir)
#   OCI / Terraform OCI: mount de ~/.oci → /root/.oci (config + chave PEM)
#   gcloud ADC: mount de %APPDATA%/gcloud (Windows) ou ~/.config/gcloud → /root/.config/gcloud
#
# Variáveis:
#   CLOUD_UTILS_IMAGE   (default: cloud-utils:latest)
#   CLOUD_TOOLS_WORKDIR (default: $PWD — diretório montado em /work)
#   CLOUD_TOOLS_OCI_DIR (default: $HOME/.oci)
#   CLOUD_TOOLS_GCLOUD_DIR (default: $APPDATA/gcloud no Windows, senão ~/.config/gcloud)
#   USE_CLOUD_TOOLS=1   (força este wrapper em scripts que preferem CLI local)

set -euo pipefail

IMAGE="${CLOUD_UTILS_IMAGE:-cloud-utils:latest}"
WORKDIR="${CLOUD_TOOLS_WORKDIR:-$PWD}"
OCI_DIR="${CLOUD_TOOLS_OCI_DIR:-${HOME}/.oci}"
if [[ -n "${CLOUD_TOOLS_GCLOUD_DIR:-}" ]]; then
  GCLOUD_DIR="$CLOUD_TOOLS_GCLOUD_DIR"
elif [[ -n "${APPDATA:-}" ]]; then
  GCLOUD_DIR="${APPDATA}/gcloud"
else
  GCLOUD_DIR="${HOME}/.config/gcloud"
fi

if [[ $# -eq 0 ]]; then
  echo "Uso: $0 <vercel|oci|terraform|gcloud|bash|…> [args…]" >&2
  echo "Build: bash bin/build.sh   (ou pnpm cloud-tools:build no projeto)" >&2
  exit 1
fi

if ! command -v docker >/dev/null 2>&1; then
  echo "Docker nao encontrado no PATH." >&2
  exit 1
fi

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Imagem ausente: $IMAGE" >&2
  echo "Rode: bash bin/build.sh   (ou pnpm cloud-tools:build no projeto)" >&2
  exit 1
fi

# Path absoluto (Git Bash / Linux / macOS)
WORKDIR="$(cd "$WORKDIR" && pwd)"

# Git Bash (MSYS) traduz /work → C:/Program Files/Git/work se não desligar path conversion
export MSYS_NO_PATHCONV=1

# CLI espera VERCEL_TOKEN; no repo/host costuma ser VERCEL_BIT_US_TOKEN
VERCEL_TOKEN="${VERCEL_TOKEN:-${VERCEL_BIT_US_TOKEN:-}}"

docker_args=(
  --rm
  --add-host "host.docker.internal:host-gateway"
  -e "VERCEL_TOKEN=${VERCEL_TOKEN}"
  -e "OCI_CLI_PROFILE=${OCI_CLI_PROFILE:-DEFAULT}"
  -v "${WORKDIR}:/work"
  -w /work
)

for _db_name in \
  DATABASE_URL \
  DBMATE_MIGRATIONS_DIR \
  DBMATE_SCHEMA_FILE \
  DBMATE_STRICT \
  DBMATE_WAIT \
  DBMATE_MIGRATION_LOCK \
  DBMATE_NO_DUMP_SCHEMA; do
  if [[ -n "${!_db_name:-}" ]]; then
    docker_args+=(-e "$_db_name")
  fi
done

# Terraform (oracle-provision): herda TF_VAR_* do host sem re-expandir valores
while IFS='=' read -r _tf_name _; do
  [[ "$_tf_name" == TF_VAR_* ]] || continue
  docker_args+=(-e "$_tf_name")
done < <(env)

# TTY só quando há terminal interativo
if [[ -t 0 && -t 1 ]]; then
  docker_args+=(-it)
fi

if [[ -d "$OCI_DIR" ]]; then
  docker_args+=(-v "${OCI_DIR}:/root/.oci")
fi

# Auth Vercel em disco (login local prévio), se existir
VERCEL_SHARE="${HOME}/.local/share/com.vercel.cli"
VERCEL_CONFIG="${HOME}/.config/com.vercel.cli"
if [[ -d "$VERCEL_SHARE" ]]; then
  docker_args+=(-v "${VERCEL_SHARE}:/root/.local/share/com.vercel.cli")
fi
if [[ -d "$VERCEL_CONFIG" ]]; then
  docker_args+=(-v "${VERCEL_CONFIG}:/root/.config/com.vercel.cli")
fi

# gcloud ADC (firebase-admin / Google client libs no host leem este dir)
mkdir -p "$GCLOUD_DIR"
docker_args+=(-v "${GCLOUD_DIR}:/root/.config/gcloud")

exec docker run "${docker_args[@]}" "$IMAGE" "$@"
