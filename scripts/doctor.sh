#!/usr/bin/env bash

set -uo pipefail

errors=0

check() {
    local name="$1"
    shift

    if "$@" >/dev/null 2>&1; then
        printf "[OK]   %s\n" "$name"
    else
        printf "[FAIL] %s\n" "$name"
        errors=$((errors + 1))
    fi
}

echo "=== AI Workstation Diagnostics ==="
echo

check "Git" git --version
check "Make" make --version
check "Ansible" ansible --version
check "Docker CLI" docker --version
check "Docker Engine" docker info
check "Docker Compose" docker compose version
check "NVIDIA GPU" /usr/lib/wsl/lib/nvidia-smi
check "NVIDIA Toolkit" nvidia-ctk --version
check "Kubernetes API" kubectl get nodes
check "Kubernetes Nodes" kubectl wait \
    --for=condition=Ready nodes --all --timeout=10s
check "Helm" helm version
check "K9s" k9s version

echo

if (( errors > 0 )); then
    echo "$errors check(s) failed."
    exit 1
fi

echo "All checks passed."
