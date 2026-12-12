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
| Continuous integration | GitHub Actions |

## Prerequisites

- Windows with WSL2 enabled
- Ubuntu 26.04 LTS
- Systemd enabled
- Git
- NVIDIA GPU and compatible Windows driver

Docker Desktop is not required.


## Clean Installation Testing

The workstation has been successfully provisioned and tested
on a fresh Ubuntu 26.04 LTS WSL2 distribution.

Before testing, stop other WSL distributions to avoid
potential networking and Kubernetes port conflicts.


Clone the repository:

```bash
git clone <repository-url>
cd ai-workstation-simple
```


### Validation

```bash
bash bootstrap.sh
make check
make install
```

Restart the WSL session to refresh user permissions.

```bash
make doctor
make install
```

### Functional smoke tests

Docker:

```bash
docker run --rm hello-world
```

NVIDIA GPU:

```bash
docker run --rm --gpus all ubuntu:24.04 nvidia-smi
```

Kubernetes:

```bash
kubectl run smoke-test --image=nginx:alpine
kubectl wait --for=condition=Ready pod/smoke-test --timeout=120s
kubectl delete pod smoke-test
```

Helm:

```bash
helm list --all-namespaces
```

### Tested Environment

- Ubuntu 26.04 LTS
- WSL2
- NVIDIA GeForce RTX 5080
- Docker Engine 29.10.2
- Ansible Core 2.22.1
- K3s v1.37.3+k3s1
- Helm v4.3.3
- K9s v0.60.0


## Available Commands

| Command | Description |
|---------|-------------|
| make bootstrap | Install prerequisites |
| make install | Provision the workstation |
| make check | Validate Ansible playbooks |
| make doctor | Check workstation health |
| make update | Update system packages |
| make help | Display available commands |

## Project Structure

```text
.
├── .github/workflows/
├── ansible/
│   ├── inventory/
│   ├── playbooks/
│   └── roles/
├── scripts/
├── bootstrap.sh
├── Makefile
└── README.md
```

## Design Principles

- Idempotent provisioning
- Modular Ansible roles
- Containerized development environments
- Version-controlled configuration
- No application dependencies on the host
- No credentials stored in Git

## Version Management

K3s, Helm and K9s installation versions are managed in:

ansible/inventory/group_vars/all.yml

System packages follow the APT update lifecycle.

## Continuous Integration

GitHub Actions validates:

- Bash scripts using ShellCheck
- Ansible playbook syntax

Functional validation is performed locally using make doctor.

## Known Limitations

- Currently targets WSL2 and NVIDIA GPUs on amd64.
- Kubernetes GPU workloads require additional configuration.
- Existing K3s and Helm installations are not automatically upgraded.
- CI does not perform full workstation provisioning.
