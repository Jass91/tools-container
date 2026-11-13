#!/usr/bin/env bash
# Garante que o OCI CLI ache config/chave em /root/.oci (mount do host).
# Se o config do host usar paths absolutos Windows ou outro $HOME, reescreve
# key_file para /root/.oci/<basename> quando o arquivo existir no mount.
set -euo pipefail

OCI_HOME="${OCI_CLI_HOME:-/root/.oci}"
export HOME="${HOME:-/root}"

if [[ -f "$OCI_HOME/config" ]]; then
  export OCI_CLI_CONFIG_FILE="${OCI_CLI_CONFIG_FILE:-$OCI_HOME/config}"
  rewritten="/tmp/oci-config-rewritten"
  mkdir -p /tmp
  python3 - "$OCI_HOME/config" "$rewritten" "$OCI_HOME" <<'PY'
import re, sys
src, dst, oci_home = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(src, encoding="utf-8").read()
out = []
for line in text.splitlines(keepends=True):
    m = re.match(r"^(\s*key_file\s*=\s*)(.+?)(\s*)$", line)
    if not m:
        out.append(line)
        continue
    prefix, raw, suffix = m.group(1), m.group(2).strip().strip("\"'"), m.group(3)
    # ~ ou /root/.oci já ok; senão tenta basename no mount
    if raw.startswith(("~/", "/root/.oci/")):
        out.append(line)
        continue
    import os
    base = os.path.basename(raw.replace("\\", "/"))
    candidate = os.path.join(oci_home, base)
    if os.path.isfile(candidate):
        out.append(f"{prefix}{candidate}{suffix}\n" if line.endswith("\n") else f"{prefix}{candidate}{suffix}")
    else:
        out.append(line)
open(dst, "w", encoding="utf-8").writelines(out)
PY
  export OCI_CLI_CONFIG_FILE="$rewritten"
fi

exec "$@"
