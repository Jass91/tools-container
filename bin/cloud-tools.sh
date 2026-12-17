#!/usr/bin/env bash
# Wrapper: roda CLIs do toolbox Docker (vercel, oci, terraform, dbmate, gcloud,
# aws, sam, az, lstk, playwright) sem instalar na máquina.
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
#   bash ./bin/cloud-tools.sh aws sts get-caller-identity
#   bash ./bin/cloud-tools.sh sam --version
#   bash ./bin/cloud-tools.sh az account show
#   bash ./bin/cloud-tools.sh playwright --version
#   pnpm cloud-tools -- vercel whoami
#
# Auth:
#   Vercel: VERCEL_TOKEN ou VERCEL_BIT_US_TOKEN no ambiente (recomendado) e/ou
#     mount de ~/.local/share/com.vercel.cli (e ~/.config/com.vercel.cli se existir)
#   OCI / Terraform OCI: mount de ~/.oci → /root/.oci (config + chave PEM)
#   gcloud ADC: mount de %APPDATA%/gcloud (Windows) ou ~/.config/gcloud → /root/.config/gcloud
#   AWS: mount de ~/.aws → /root/.aws e/ou AWS_* no ambiente
#   Azure: mount de ~/.azure → /root/.azure e/ou AZURE_* no ambiente
#
# Variáveis:
#   CLOUD_UTILS_IMAGE   (default: cloud-utils:latest)
#   CLOUD_TOOLS_WORKDIR (default: $PWD — diretório montado em /work)
#   CLOUD_TOOLS_OCI_DIR (default: $HOME/.oci)
#   CLOUD_TOOLS_AWS_DIR (default: $HOME/.aws)
#   CLOUD_TOOLS_AZURE_DIR (default: $HOME/.azure)
#   CLOUD_TOOLS_GCLOUD_DIR (default: $APPDATA/gcloud no Windows, senão ~/.config/gcloud)
#   CLOUD_TOOLS_DOCKER_SOCK (default: /var/run/docker.sock — para sam local)
#   CLOUD_TOOLS_ANON_NODE_MODULES=1  (volume anônimo em /work/node_modules — Linux npm ci)
#   CLOUD_TOOLS_PLAYWRIGHT_BROWSERS_PATH (default: /opt/ms-playwright na imagem)
#   USE_CLOUD_TOOLS=1   (força este wrapper em scripts que preferem CLI local)
#   API_PROXY_TARGET / E2E_* / CI — repassados ao container

set -euo pipefail

IMAGE="${CLOUD_UTILS_IMAGE:-cloud-utils:latest}"
WORKDIR="${CLOUD_TOOLS_WORKDIR:-$PWD}"
OCI_DIR="${CLOUD_TOOLS_OCI_DIR:-${HOME}/.oci}"
AWS_DIR="${CLOUD_TOOLS_AWS_DIR:-${HOME}/.aws}"
AZURE_DIR="${CLOUD_TOOLS_AZURE_DIR:-${HOME}/.azure}"
DOCKER_SOCK="${CLOUD_TOOLS_DOCKER_SOCK:-/var/run/docker.sock}"
if [[ -n "${CLOUD_TOOLS_GCLOUD_DIR:-}" ]]; then
  GCLOUD_DIR="$CLOUD_TOOLS_GCLOUD_DIR"
elif [[ -n "${APPDATA:-}" ]]; then
  GCLOUD_DIR="${APPDATA}/gcloud"
else
  GCLOUD_DIR="${HOME}/.config/gcloud"
fi

if [[ $# -eq 0 ]]; then
  echo "Uso: $0 <vercel|oci|terraform|gcloud|aws|sam|az|lstk|playwright|bash|…> [args…]" >&2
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
  --init
  --ipc=host
  --add-host "host.docker.internal:host-gateway"
  -e "VERCEL_TOKEN=${VERCEL_TOKEN}"
  -e "OCI_CLI_PROFILE=${OCI_CLI_PROFILE:-DEFAULT}"
  # Sempre os browsers da imagem — não herdar PLAYWRIGHT_BROWSERS_PATH do host
  # (sandbox/Cursor costuma apontar para path Windows inválido no Linux).
  -e "PLAYWRIGHT_BROWSERS_PATH=${CLOUD_TOOLS_PLAYWRIGHT_BROWSERS_PATH:-/opt/ms-playwright}"
  -e "PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=${PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD:-1}"
  -v "${WORKDIR}:/work"
  -w /work
)

# Volume anônimo evita misturar node_modules do Windows com binários Linux (E2E).
if [[ "${CLOUD_TOOLS_ANON_NODE_MODULES:-}" == "1" ]]; then
  docker_args+=(-v /work/node_modules)
fi

# E2E / Playwright / proxy da API no host (não repassa PLAYWRIGHT_BROWSERS_PATH do host)
for _e2e_name in \
  API_PROXY_TARGET \
  MAILPIT_URL \
  E2E_BASE_URL \
  E2E_PLATFORM_EMAIL \
  E2E_PLATFORM_PASSWORD \
  E2E_COMPANY_EMAIL \
  E2E_COMPANY_PASSWORD \
  CI; do
  if [[ -n "${!_e2e_name:-}" ]]; then
    docker_args+=(-e "$_e2e_name")
  fi
done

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

# AWS credentials / config do host
if [[ -d "$AWS_DIR" ]]; then
  docker_args+=(-v "${AWS_DIR}:/root/.aws")
fi

# Propaga AWS_* do host (profile, region, keys temporárias, etc.)
while IFS='=' read -r _aws_name _; do
  [[ "$_aws_name" == AWS_* ]] || continue
  docker_args+=(-e "$_aws_name")
done < <(env)

# Azure CLI (az login / service principal); credencial no host persiste via mount
mkdir -p "$AZURE_DIR"
docker_args+=(-v "${AZURE_DIR}:/root/.azure")

# Propaga AZURE_* do host (subscription, tenant, client id/secret, etc.)
while IFS='=' read -r _az_name _; do
  [[ "$_az_name" == AZURE_* ]] || continue
  docker_args+=(-e "$_az_name")
done < <(env)

# Docker socket do host → sam local / build com container
if [[ -S "$DOCKER_SOCK" ]]; then
  docker_args+=(-v "${DOCKER_SOCK}:/var/run/docker.sock")
fi

exec docker run "${docker_args[@]}" "$IMAGE" "$@"
