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

Provision the workstation:

```bash
make install
```

Restart the WSL session to refresh user permissions.

Validate the installation:

```bash
make doctor
```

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
