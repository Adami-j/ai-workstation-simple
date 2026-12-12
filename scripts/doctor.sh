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
check "SOPS" sops --version --disable-version-check
check "age" age --version
check "age-keygen" age-keygen --version
# Networking
check "Traefik service" kubectl get svc traefik -n kube-system
check "Traefik forwarding" systemctl is-active --quiet traefik-forward

# Certificates
PKI_DIR="$HOME/.local/share/ai-workstation/pki"

check "Root CA certificate" test -f "$PKI_DIR/rootCA.pem"
check "Wildcard certificate" test -f "$PKI_DIR/wildcard.pem"
check "Wildcard certificate validity" openssl x509 \
    -checkend 0 -noout -in "$PKI_DIR/wildcard.pem"

check "Kubernetes TLS secret" kubectl get secret workstation-tls -n kube-system
check "Traefik TLS store" kubectl get tlsstore default -n kube-system

# Headlamp
check "Headlamp deployment" kubectl rollout status \
    deployment/headlamp -n headlamp --timeout=30s

check "Headlamp service" kubectl get svc headlamp -n headlamp
check "Headlamp ingress" kubectl get ingress headlamp -n headlamp
check "Headlamp service account" kubectl get sa workstation-admin -n headlamp

# HTTPS connectivity
check "Headlamp HTTPS endpoint" curl \
    --fail --silent --show-error \
    --max-time 10 \
    --noproxy '*' \
    --cacert "$PKI_DIR/rootCA.pem" \
    --resolve k8s.dev.localhost:443:127.0.0.1 \
    https://k8s.dev.localhost/

# Kubernetes GPU
check "NVIDIA RuntimeClass" kubectl get runtimeclass nvidia

check "NVIDIA Device Plugin" kubectl rollout status \
    daemonset/nvidia-device-plugin \
    -n kube-system --timeout=30s

check_kubernetes_gpu() {
    local gpu_count

    gpu_count=$(kubectl get nodes \
        -o 'jsonpath={.items[0].status.allocatable.nvidia\.com/gpu}') || return 1

    [[ "$gpu_count" =~ ^[0-9]+$ ]] && (( gpu_count > 0 ))
}

check "Kubernetes GPU allocation" check_kubernetes_gpu
echo

if (( errors > 0 )); then
    echo "$errors check(s) failed."
    exit 1
fi

echo "All checks passed."
