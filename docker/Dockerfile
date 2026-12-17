# Toolbox local: Vercel CLI + Oracle OCI CLI + Terraform + gcloud + dbmate
# + AWS CLI v2 + AWS SAM CLI + Azure CLI + LocalStack CLI (lstk)
# + Docker CLI (sam local / LocalStack via socket do host)
# + Playwright (Chromium + deps) para E2E sem instalar browser no host.
# (sem instalar na máquina)
#
# Build (nesta pasta, ou via shim do projeto):
#   bash ./bin/build.sh
#   # imagem: cloud-utils:latest  (override: CLOUD_UTILS_IMAGE)
#
# Uso: bash ./bin/cloud-tools.sh vercel … | oci … | terraform … | gcloud … | dbmate …
#      bash ./bin/cloud-tools.sh aws … | sam … | az … | lstk …
#      bash ./bin/cloud-tools.sh playwright --version

FROM python:3.12-slim-bookworm

ARG NODE_MAJOR=24
ARG VERCEL_VERSION=latest
ARG OCI_CLI_VERSION=""
ARG TERRAFORM_VERSION=1.12.2
ARG DBMATE_VERSION=2.36.0
# Manter alinhado com frontend/@playwright/test (browsers revision).
ARG PLAYWRIGHT_VERSION=1.66.0
ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    npm_config_update_notifier=false \
    OCI_CLI_SUPPRESS_FILE_PERMISSIONS_WARNING=True \
    CLOUDSDK_CORE_DISABLE_PROMPTS=0 \
    SAM_CLI_TELEMETRY=0 \
    AZURE_EXTENSION_DIR=/opt/az/cliextensions \
    PLAYWRIGHT_BROWSERS_PATH=/opt/ms-playwright \
    PLAYWRIGHT_SKIP_BROWSER_GC=1

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    gnupg \
    groff \
    jq \
    less \
    openssh-client \
    unzip \
  && mkdir -p /etc/apt/keyrings \
  && curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
       "https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key" \
    | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
  && curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
       "https://www.postgresql.org/media/keys/ACCC4CF8.asc" \
    | gpg --dearmor -o /etc/apt/keyrings/postgresql.gpg \
  && curl -fsSL --http1.1 --retry 5 --retry-all-errors --retry-delay 2 \
       "https://packages.cloud.google.com/apt/doc/apt-key.gpg" \
       -o /tmp/cloud.google.gpg \
  && gpg --dearmor -o /etc/apt/keyrings/cloud.google.gpg /tmp/cloud.google.gpg \
  && rm -f /tmp/cloud.google.gpg \
  && curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
       "https://download.docker.com/linux/debian/gpg" \
    | gpg --dearmor -o /etc/apt/keyrings/docker.gpg \
  && curl -fsSL --retry 5 --retry-all-errors --retry-delay 2 \
       "https://packages.microsoft.com/keys/microsoft.asc" \
    | gpg --dearmor -o /etc/apt/keyrings/microsoft.gpg \
  && chmod go+r /etc/apt/keyrings/microsoft.gpg \
  && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" \
    > /etc/apt/sources.list.d/nodesource.list \
  && echo "deb [signed-by=/etc/apt/keyrings/postgresql.gpg] https://apt.postgresql.org/pub/repos/apt bookworm-pgdg main" \
    > /etc/apt/sources.list.d/postgresql.list \
  && echo "deb [signed-by=/etc/apt/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
    > /etc/apt/sources.list.d/google-cloud-sdk.list \
  && echo "deb [signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian bookworm stable" \
    > /etc/apt/sources.list.d/docker.list \
  && printf '%s\n' \
       "Types: deb" \
       "URIs: https://packages.microsoft.com/repos/azure-cli/" \
       "Suites: bookworm" \
       "Components: main" \
       "Architectures: $(dpkg --print-architecture)" \
       "Signed-by: /etc/apt/keyrings/microsoft.gpg" \
    > /etc/apt/sources.list.d/azure-cli.sources \
  && apt-get update \
  && apt-get install -y --no-install-recommends \
       nodejs \
       postgresql-client-16 \
       google-cloud-cli \
       azure-cli \
       docker-ce-cli \
  && if [ -n "$OCI_CLI_VERSION" ]; then \
       pip install --no-cache-dir "oci-cli==${OCI_CLI_VERSION}"; \
     else \
       pip install --no-cache-dir oci-cli; \
     fi \
  && npm install -g "vercel@${VERCEL_VERSION}" "dbmate@${DBMATE_VERSION}" "@localstack/lstk" \
  && tfarch="${TARGETARCH:-amd64}" \
  && case "$tfarch" in amd64|arm64) ;; *) tfarch=amd64 ;; esac \
  && curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${tfarch}.zip" \
       -o /tmp/terraform.zip \
  && unzip -o /tmp/terraform.zip -d /usr/local/bin \
  && chmod +x /usr/local/bin/terraform \
  && case "$tfarch" in \
       arm64) aws_arch=aarch64; sam_arch=arm64 ;; \
       *)     aws_arch=x86_64;  sam_arch=x86_64 ;; \
     esac \
  && curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${aws_arch}.zip" \
       -o /tmp/awscliv2.zip \
  && unzip -q /tmp/awscliv2.zip -d /tmp \
  && /tmp/aws/install \
  && curl -fsSL "https://github.com/aws/aws-sam-cli/releases/latest/download/aws-sam-cli-linux-${sam_arch}.zip" \
       -o /tmp/aws-sam-cli.zip \
  && unzip -q /tmp/aws-sam-cli.zip -d /tmp/sam-installation \
  && /tmp/sam-installation/install \
  && mkdir -p "$AZURE_EXTENSION_DIR" \
  && az extension add --name azure-devops --yes \
  && terraform version \
  && dbmate --version \
  && pg_dump --version \
  && gcloud version \
  && az version \
  && az extension show --name azure-devops --query name -o tsv \
  && aws --version \
  && sam --version \
  && lstk --version \
  && docker --version \
  && apt-get purge -y gnupg \
  && apt-get autoremove -y \
  && rm -rf /var/lib/apt/lists/* /root/.npm /tmp/*

# Playwright: CLI global + Chromium e dependências de SO na imagem.
# Projetos montados em /work usam o mesmo PLAYWRIGHT_BROWSERS_PATH.
RUN apt-get update \
  && npm install -g "playwright@${PLAYWRIGHT_VERSION}" \
  && playwright install-deps chromium \
  && mkdir -p "$PLAYWRIGHT_BROWSERS_PATH" \
  && playwright install chromium \
  && playwright --version \
  && rm -rf /var/lib/apt/lists/* /root/.npm /tmp/*

COPY entrypoint.sh /usr/local/bin/cloud-utils-entrypoint.sh
# Windows checkout pode trazer CRLF; shebang com \r quebra no Linux
RUN sed -i 's/\r$//' /usr/local/bin/cloud-utils-entrypoint.sh \
  && chmod +x /usr/local/bin/cloud-utils-entrypoint.sh

WORKDIR /work
ENTRYPOINT ["/usr/local/bin/cloud-utils-entrypoint.sh"]
CMD ["bash"]
