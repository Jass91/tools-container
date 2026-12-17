# tools-container

Imagem Docker com Vercel CLI, OCI CLI, Terraform, dbmate, cliente PostgreSQL, gcloud, **AWS CLI v2**, **AWS SAM CLI**, **Azure CLI (`az`)**, **LocalStack CLI (`lstk`)**, Docker CLI (para `sam local` / LocalStack) e **Playwright + Chromium** (E2E sem browser no host). Os projetos não copiam o Dockerfile: cada um guarda um shim que sobe a árvore até esta pasta (ou usa `TOOLS_CONTAINER_DIR`) e repassa o comando.

Tag padrão: `cloud-utils:latest` (`CLOUD_UTILS_IMAGE` troca o nome).

## Layout

```
docker/Dockerfile       imagem
docker/entrypoint.sh    reescreve key_file do OCI para o mount /root/.oci
bin/build.sh            docker build
bin/cloud-tools.sh      docker run (monta o diretório atual em /work)
bin/playwright-e2e.sh   E2E Playwright com Chromium da imagem
share/cloud-tools.sh    shim para copiar no projeto
share/cloud-tools-build.sh
```

O shim procura `tools-container/bin/cloud-tools.sh` a partir do próprio diretório, subindo até a raiz. Com os repos em `C:\Projetos`, my-playce acha `../tools-container` e fat-bat (`games/fat-bat`) acha `../../tools-container`.

## Build e uso

Na pasta do projeto (com o shim no `package.json`):

```bash
pnpm cloud-tools:build
pnpm cloud-tools -- gcloud version
pnpm cloud-tools -- vercel whoami
pnpm cloud-tools -- terraform version
pnpm cloud-tools -- dbmate --version
pnpm cloud-tools -- aws --version
pnpm cloud-tools -- sam --version
pnpm cloud-tools -- az version
pnpm cloud-tools -- lstk --version
pnpm cloud-tools -- playwright --version
```

Direto daqui:

```bash
bash ./bin/build.sh
bash ./bin/cloud-tools.sh terraform version
bash ./bin/cloud-tools.sh aws sts get-caller-identity
bash ./bin/cloud-tools.sh sam --version
bash ./bin/cloud-tools.sh az account show
bash ./bin/cloud-tools.sh az devops configure --defaults organization=https://dev.azure.com/ORG project=PROJECT
bash ./bin/cloud-tools.sh az repos pr show --id 8
bash ./bin/cloud-tools.sh lstk --version
bash ./bin/cloud-tools.sh playwright --version
# Com LocalStack do Compose no host (:4566), AWS CLI aponta o endpoint:
bash ./bin/cloud-tools.sh aws --endpoint-url=http://host.docker.internal:4566 s3 ls
```

### Playwright E2E (Chromium na imagem)

Browsers ficam em `/opt/ms-playwright` (versão pinada no Dockerfile, alinhada ao `@playwright/test` do frontend). Não use `npx playwright install` no host.

```bash
# API do Compose no host (:8080) + frontend montado
CLOUD_TOOLS_WORKDIR=/c/Projetos/FaturaEntregue/frontend \
  bash ./bin/playwright-e2e.sh
```

O helper define `API_PROXY_TARGET` / `MAILPIT_URL` (default `:8080` / `:8025` via
`host.docker.internal`), `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` e um volume anônimo
em `/work/node_modules` (`CLOUD_TOOLS_ANON_NODE_MODULES=1`) para o `npm ci` Linux
não misturar com `node_modules` do Windows. Se você passar
`API_PROXY_TARGET=http://localhost:8080` do host, `localhost`/`127.0.0.1` são
rewritten para `host.docker.internal`. O caminho dos browsers é sempre
`/opt/ms-playwright` na imagem (override: `CLOUD_TOOLS_PLAYWRIGHT_BROWSERS_PATH`);
`PLAYWRIGHT_BROWSERS_PATH` do host é ignorado.

Login Azure (device code; credencial fica em `~/.azure` no host):

```bash
bash ./bin/cloud-tools.sh az login --use-device-code
```

## O que o wrapper monta

- `$PWD` → `/work` (override: `CLOUD_TOOLS_WORKDIR`)
- `~/.oci` → `/root/.oci` quando o diretório existe
- `~/.aws` → `/root/.aws` quando o diretório existe
- `~/.azure` → `/root/.azure` (cria se não existir; `az login` persiste no host)
- `%APPDATA%\gcloud` (Windows) ou `~/.config/gcloud` → `/root/.config/gcloud`
- diretórios do Vercel CLI, se existirem
- `/var/run/docker.sock` → para `sam local` / builds que precisam de Docker
- `VERCEL_TOKEN` ou `VERCEL_BIT_US_TOKEN`, `TF_VAR_*`, `AWS_*`, `AZURE_*`, `DATABASE_URL` e `DBMATE_*`

Credencial gravada pelo `gcloud auth` / `az login` dentro do container fica no diretório do host. Um `firebase-admin` rodando fora do container lê o mesmo ADC.
