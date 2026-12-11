#!/usr/bin/env bash

set -euo pipefail

echo "[INFO] Updating package index..."

sudo apt-get update

echo "[INFO] Installing system dependencies..."

sudo apt-get install -y \
    git \
    curl \
    ca-certificates \
    make \
    python3 \
    python3-venv \
    pipx

echo "[INFO] Configuring PATH..."

pipx ensurepath

export PATH="$HOME/.local/bin:$PATH"

echo "[INFO] Installing Ansible..."

if ! command -v ansible >/dev/null 2>&1; then
    pipx install --include-deps ansible
else
    echo "[INFO] Ansible is already installed."
fi

echo "[INFO] Checking installation..."

ansible --version

echo "[SUCCESS] Bootstrap completed."
