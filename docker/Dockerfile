# Toolbox local: Vercel CLI + Oracle OCI CLI + Terraform + gcloud + dbmate
# (sem instalar na máquina). AWS: não incluído.
#
# Build (nesta pasta, ou via shim do projeto):
#   bash ./bin/build.sh
#   # imagem: cloud-utils:latest  (override: CLOUD_UTILS_IMAGE)
#
# Uso: bash ./bin/cloud-tools.sh vercel … | oci … | terraform … | gcloud … | dbmate …

FROM python:3.12-slim-bookworm

ARG NODE_MAJOR=24
ARG VERCEL_VERSION=latest
ARG OCI_CLI_VERSION=""
ARG TERRAFORM_VERSION=1.12.2
ARG DBMATE_VERSION=2.36.0
ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    npm_config_update_notifier=false \
    OCI_CLI_SUPPRESS_FILE_PERMISSIONS_WARNING=True \
    CLOUDSDK_CORE_DISABLE_PROMPTS=0

RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    gnupg \
    jq \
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
  && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" \
    > /etc/apt/sources.list.d/nodesource.list \
  && echo "deb [signed-by=/etc/apt/keyrings/postgresql.gpg] https://apt.postgresql.org/pub/repos/apt bookworm-pgdg main" \
    > /etc/apt/sources.list.d/postgresql.list \
  && echo "deb [signed-by=/etc/apt/keyrings/cloud.google.gpg] https://packages.cloud.google.com/apt cloud-sdk main" \
    > /etc/apt/sources.list.d/google-cloud-sdk.list \
  && apt-get update \
  && apt-get install -y --no-install-recommends nodejs postgresql-client-16 google-cloud-cli \
  && if [ -n "$OCI_CLI_VERSION" ]; then \
       pip install --no-cache-dir "oci-cli==${OCI_CLI_VERSION}"; \
     else \
       pip install --no-cache-dir oci-cli; \
     fi \
  && npm install -g "vercel@${VERCEL_VERSION}" "dbmate@${DBMATE_VERSION}" \
  && tfarch="${TARGETARCH:-amd64}" \
  && case "$tfarch" in amd64|arm64) ;; *) tfarch=amd64 ;; esac \
  && curl -fsSL "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_linux_${tfarch}.zip" \
       -o /tmp/terraform.zip \
  && unzip -o /tmp/terraform.zip -d /usr/local/bin \
  && chmod +x /usr/local/bin/terraform \
  && terraform version \
  && dbmate --version \
  && pg_dump --version \
  && gcloud version \
  && apt-get purge -y gnupg \
  && apt-get autoremove -y \
  && rm -rf /var/lib/apt/lists/* /root/.npm /tmp/*

COPY entrypoint.sh /usr/local/bin/cloud-utils-entrypoint.sh
# Windows checkout pode trazer CRLF; shebang com \r quebra no Linux
RUN sed -i 's/\r$//' /usr/local/bin/cloud-utils-entrypoint.sh \
  && chmod +x /usr/local/bin/cloud-utils-entrypoint.sh

WORKDIR /work
ENTRYPOINT ["/usr/local/bin/cloud-utils-entrypoint.sh"]
CMD ["bash"]
