#!/usr/bin/env bash

set -euo pipefail

CERT_PATH="$HOME/.local/share/ai-workstation/pki/rootCA.pem"

if [[ ! -f "$CERT_PATH" ]]; then
    echo "[ERROR] Root CA certificate not found."
    echo "Run make install first."
    exit 1
fi

if ! command -v certutil.exe >/dev/null 2>&1; then
    echo "[ERROR] Windows interoperability is unavailable."
    exit 1
fi

echo "[INFO] Importing root CA into Windows..."

certutil.exe -user -addstore Root "$(wslpath -w "$CERT_PATH")"

echo "[SUCCESS] Windows certificate trust configured."
