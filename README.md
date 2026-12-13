# AI Workstation Simple

A reproducible, lightweight AI development workstation
running on Ubuntu 26.04 LTS through WSL2.

## Objectives

- Automated workstation provisioning
- Container-first development
- Local Kubernetes environment
- NVIDIA GPU acceleration
- Reproducible installations
- Minimal host dependencies
- Automated validation and diagnostics
- Web-based Kubernetes administration
- Local HTTPS routing for Kubernetes applications
- Automated local certificate provisioning
- Native GPU allocation for Kubernetes workloads
- CUDA compute support

## Technology Stack

| Component | Technology |
|-----------|------------|
| Operating system | Ubuntu 26.04 LTS |
| Virtualization | WSL2 |
| Provisioning | Ansible Core |
| Automation | Bash / Make |
| Container engine | Docker Engine |
| Container orchestration | Docker Compose |
| GPU acceleration | NVIDIA Container Toolkit |
| Kubernetes | K3s |
| Package management | Helm |
| Kubernetes management | K9s |
| Kubernetes secrets | SOPS and age |
| Web-based Kubernetes management | Headlamp |
| Ingress controller | Traefik |
| Local certificates | mkcert |
| Persistent network forwarding | Systemd |
| Continuous integration | GitHub Actions |
| Kubernetes GPU management | NVIDIA Device Plugin |
| Kubernetes GPU runtime | NVIDIA Container Runtime |

## Prerequisites

- Windows with WSL2 enabled
- Ubuntu 26.04 LTS
- Systemd enabled
- Git
- NVIDIA GPU and compatible Windows driver
- Windows interoperability enabled in WSL
- Available HTTP and HTTPS ports (80 and 443)

Docker Desktop is not required.

## Installation

Clone the repository:

```bash
git clone <repository-url>
cd ai-workstation-simple
```

Install the prerequisites:

```bash
bash bootstrap.sh
```

Validate and provision the workstation:

```bash
make check
make install
```

Restart the WSL session to refresh user permissions.

Import the local certificate authority into Windows:

```bash
make trust-windows
```

Validate the workstation:

```bash
make doctor
```

## Architecture

```text
Windows
│
├── Web Browser
│   └── https://*.dev.localhost
│
└── WSL2
    └── Ubuntu 26.04 LTS
        │
        ├── Docker Engine
        │   ├── Docker Compose
        │   └── NVIDIA Container Toolkit
        │
        ├── Systemd
        │   └── Traefik Port Forwarding
        │       ├── HTTP  : 80
        │       └── HTTPS : 443
        │
        └── K3s
            ├── Containerd
            ├── Helm Controller
            ├── Traefik
            │   ├── Ingress Routing
            │   └── Wildcard TLS Certificate
            ├── Headlamp
            └── Application Workloads
```

Docker Engine and K3s use separate container runtimes.

Kubernetes applications can be exposed through Traefik using
local HTTPS domains without configuring individual port forwards.

## Local Networking

Traefik is deployed as a Kubernetes ClusterIP service.

A persistent systemd service forwards local HTTP and HTTPS
traffic to Traefik.

| Protocol | Address | Port |
|----------|---------|------|
| HTTP | 127.0.0.1 | 80 |
| HTTPS | 127.0.0.1 | 443 |

The forwarding service starts automatically with the workstation.

K3s ServiceLB is disabled on new installations to avoid
conflicts with local HTTP and HTTPS ports.

The default local domain is:

```text
dev.localhost
```

Applications can use dedicated subdomains:

```text
k8s.dev.localhost
grafana.dev.localhost
argocd.dev.localhost
mlflow.dev.localhost
```

Headlamp and the service directory are provisioned by this repository.
The other domains are examples for future application deployments.

## Local HTTPS Certificates

The workstation uses mkcert to generate a local certificate
authority and a wildcard TLS certificate.

The certificate covers:

```text
dev.localhost
*.dev.localhost
```

Certificates are stored outside the Git repository:

```text
~/.local/share/ai-workstation/pki/
├── rootCA.pem
├── rootCA-key.pem
├── wildcard.pem
└── wildcard-key.pem
```

The wildcard certificate is stored in a Kubernetes TLS secret
and configured as the default Traefik certificate through a TLSStore.

### Windows Certificate Trust

Import the local certificate authority into the current Windows
user's trusted root certificate store:

```bash
make trust-windows
```

This operation is intentionally separate from workstation
provisioning because it modifies the Windows security configuration.

Private certificate keys must never be committed to Git or shared.

## Web Interfaces

| Application | URL |
|-------------|-----|
| Headlamp | https://k8s.dev.localhost |
| Service directory | https://main.localhost |

### Service directory

Open [main.localhost](https://main.localhost) for a single page of web interfaces
published through the workstation's Traefik. On each load, the directory reads
Ingress and IngressRoute resources across all namespaces, regardless of which
repository deployed them. Each entry shows the application, its URL and its
namespace. Links open in a new tab so the directory stays open.

To list an application, publish its HTTP service through Traefik with a concrete
hostname (for example, `grafana.dev.localhost`). IngressRoutes can use a literal
`Host`, optionally combined with `Path` or `PathPrefix`. Services with no web route
(such as ClusterIP-only backends and temporary port-forwards) are not listed.
The directory shows configured routes, not service health.

The standard `make install` provisions the directory. On an already configured
workstation, apply just this role:

```sh
cd ansible
ansible-playbook playbooks/workstation.yml --tags service_directory
```

The directory uses the existing workstation CA; HTTP requests redirect to
HTTPS.

### Headlamp Authentication

Headlamp provides a web-based interface for Kubernetes administration.

Generate a temporary authentication token:

```bash
make headlamp-token
```

Open:

```text
https://k8s.dev.localhost
```

Use the generated token to authenticate.

The token is requested with a validity of one hour and provides
cluster administration permissions through Kubernetes RBAC.

## Kubernetes GPU Support

Kubernetes GPU workloads are supported through the NVIDIA
Container Runtime and NVIDIA Device Plugin.

The default container runtime remains unchanged.
GPU workloads explicitly select the NVIDIA RuntimeClass
and request GPU resources.

```yaml
spec:
  runtimeClassName: nvidia
  containers:
    - name: gpu-workload
      image: <cuda-compatible-image>
      resources:
        limits:
          nvidia.com/gpu: 1
```

Check allocatable GPU resources:

```bash
kubectl get nodes \
    -o custom-columns='NAME:.metadata.name,GPU:.status.allocatable.nvidia\.com/gpu'
```

GPU access and CUDA computation have been validated
on an NVIDIA GeForce RTX 5080.

## Kubernetes Secrets

Ansible installs SOPS and age. No Vault or in-cluster operator is needed.
Commit encrypted manifests only; Kubernetes applications consume ordinary
`Secret` objects.

`make doctor` checks that `sops`, `age`, and `age-keygen` are available.
It does not require a private key or attempt to decrypt anything.

From the repository root, create a key once as your workstation user:

```bash
age_key="${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt"
install -d -m 700 "$(dirname "$age_key")"
(umask 077; age-keygen -o "$age_key")
```

Skip key generation if you already have a key, or restore your backup to that
path. Keep a protected backup of the private key outside this repository.
Copy [.sops.yaml.example](.sops.yaml.example) to `.sops.yaml` and replace
`AGE_PUBLIC_RECIPIENT` with the output of `age-keygen -y "$age_key"`.
The recipient is public; the key file is not.

Create and deploy a disposable secret with a dummy value. Set `context`
to the intended local K3s context from `kubectl config get-contexts`:

```bash
set -o pipefail
context=default
name="sops-smoke-test-$(date +%s)-$$"
manifest="secrets/$name.enc.yaml"
mkdir -p secrets
kubectl --context "$context" -n default create secret generic "$name" \
  --from-literal=example=demo --dry-run=client -o yaml |
  sops encrypt --filename-override "$manifest" /dev/stdin > "$manifest"

sops decrypt "$manifest" |
  kubectl --context "$context" -n default apply --server-side -f -

kubectl --context "$context" -n default get secret "$name"
kubectl --context "$context" -n default delete secret "$name"
rm "$manifest"
```

For real secrets, use `sops edit secrets/<name>.enc.yaml` rather than typing
values into shell commands. Use `data` with base64-encoded values for
server-side apply; `stringData` does not work well with it. Keep the secret's
name and keys stable if you later change how CI/CD or Ops provisions it.
SOPS protects the manifest in Git, not the copy stored in Kubernetes.

## Available Commands

| Command | Description |
|---------|-------------|
| `make bootstrap` | Install prerequisites |
| `make install` | Provision the workstation |
| `make check` | Validate Ansible playbooks |
| `make doctor` | Check workstation health |
| `make update` | Update system packages |
| `make trust-windows` | Import the local CA into Windows |
| `make headlamp-token` | Generate a temporary Headlamp administration token |
| `make help` | Display available commands |

## Project Structure

```text
.
├── .github/
│   └── workflows/
│       └── validate.yml
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   │   ├── localhost.yml
│   │   └── group_vars/
│   │       └── all.yml
│   ├── playbooks/
│   │   ├── workstation.yml
│   │   └── maintenance.yml
│   └── roles/
│       ├── common/
│       ├── docker/
│       ├── gpu/
│       ├── kubernetes/
│       ├── helm/
│       ├── k9s/
│       ├── networking/
│       ├── certificates/
│       ├── kubernetes_gpu/
│       └── headlamp/
├── scripts/
│   ├── doctor.sh
│   └── trust-windows.sh
├── bootstrap.sh
├── Makefile
└── README.md
```

## Design Principles

- Idempotent provisioning
- Modular Ansible roles
- Containerized development environments
- Version-controlled configuration
- Minimal host dependencies
- No application dependencies on the host
- No credentials stored in Git
- Local-only network forwarding
- Centralized HTTPS ingress routing
- Explicit certificate trust configuration
- Token-based Kubernetes administration
- Private certificate keys stored outside the repository
- Separation between workstation infrastructure and application workloads

## Version Management

K3s, Helm, K9s, SOPS and Headlamp installation versions are managed in:

```text
ansible/inventory/group_vars/all.yml
```

Local networking and domain configuration are also managed
in this file.

The Ansible Core version is managed in the bootstrap script.

Traefik follows the version bundled with K3s.

System packages follow the APT update lifecycle.

## Continuous Integration

GitHub Actions validates:

- Bash scripts using ShellCheck
- Ansible playbook syntax

Functional validation is performed locally using `make doctor`
and functional smoke tests.

CI does not perform full workstation provisioning.

## Clean Installation Testing

The v1.0.0 workstation has been successfully provisioned and tested
on a fresh Ubuntu 26.04 LTS WSL2 distribution.

Full clean installation validation of v1.1.0 is pending.

Before testing, stop other WSL distributions to avoid
potential networking and Kubernetes port conflicts.

### Validation

```bash
bash bootstrap.sh
make check
make install
```

Restart the WSL session to refresh user permissions.

```bash
make trust-windows
make doctor
make install
```

Running the installation twice helps verify provisioning
idempotence.

### Functional Smoke Tests

#### Docker

```bash
docker run --rm hello-world
```

#### NVIDIA GPU

```bash
docker run --rm --gpus all ubuntu:24.04 nvidia-smi
```

#### Kubernetes

```bash
kubectl run smoke-test --image=nginx:alpine
kubectl wait --for=condition=Ready pod/smoke-test --timeout=120s
kubectl delete pod smoke-test
```

#### Helm

```bash
helm list --all-namespaces
```

#### Traefik

```bash
kubectl get svc traefik -n kube-system
systemctl is-active traefik-forward
```

#### Local HTTPS Certificates

```bash
kubectl get tlsstore -n kube-system
kubectl get secret workstation-tls -n kube-system
```

#### HTTPS Routing from WSL

```bash
curl -I \
    --cacert "$HOME/.local/share/ai-workstation/pki/rootCA.pem" \
    --resolve k8s.dev.localhost:443:127.0.0.1 \
    https://k8s.dev.localhost
```

#### HTTPS Routing from Windows

Run the following command in PowerShell:

```powershell
curl.exe --ssl-revoke-best-effort -I https://k8s.dev.localhost
```

The `--ssl-revoke-best-effort` option allows Windows Schannel
to handle unavailable certificate revocation information
without disabling certificate trust verification.

#### Headlamp

```bash
kubectl get pods,svc,ingress -n headlamp
kubectl rollout status deployment/headlamp \
    --namespace headlamp \
    --timeout=120s
```

Verify that the Headlamp web interface is accessible and
that authentication succeeds using a temporary token.

### Tested Environment

| Component | Version |
|-----------|---------|
| Operating system | Ubuntu 26.04 LTS |
| Virtualization | WSL2 |
| GPU | NVIDIA GeForce RTX 5080 |
| Docker Engine | 29.10.2 |
| Ansible Core | 2.22.1 |
| K3s | v1.37.3+k3s1 |
| Helm | v4.3.3 |
| K9s | v0.60.0 |
| Traefik | v3.7.19 |

The configured Headlamp chart version is `0.46.0`.
Its inclusion in the fully tested environment is pending
v1.1.0 validation.

## Security

The workstation is designed for personal, local development.

- Kubernetes access is restricted through RBAC.
- Headlamp requires an authentication token.
- Traefik forwarding binds to the local loopback interface.
- HTTPS certificates are generated locally.
- Windows certificate trust requires explicit user action.
- Private keys and authentication tokens must never be committed to Git.

The Headlamp administration service account has full cluster
administration permissions and is not intended for shared
or production environments.

## Known Limitations

- Currently targets WSL2 and NVIDIA GPUs on amd64.
- GPU workloads must explicitly select the NVIDIA RuntimeClass.
- GPU allocation is exclusive by default.
- GPU sharing and time-slicing are not configured.
- Existing K3s and Helm installations are not automatically upgraded.
- CI does not perform full workstation provisioning.
- Traefik relies on a persistent systemd-managed port-forward.
- HTTP and HTTPS ports must be available on the workstation.
- K3s ServiceLB is disabled on new installations.
- Kubernetes LoadBalancer services require an alternative implementation.
- Existing installations may require a WSL restart after networking changes.
- Windows certificate trust requires an explicit command.
- Automatic certificate renewal is not implemented.
- Headlamp authentication uses a privileged Kubernetes service account.
- Enterprise authentication through OIDC is not configured.
- Full v1.1.0 clean installation validation is pending.

## Project Scope

This repository provides the foundational infrastructure
required for a local AI development workstation.

Application-specific dependencies, AI runtimes, databases,
observability platforms and development environments should
be managed in separate repositories and deployed as containers
or Kubernetes workloads.
