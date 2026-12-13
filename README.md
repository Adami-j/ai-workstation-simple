# AI Workstation Simple

A local AI development workstation for Ubuntu 26.04 LTS on WSL2. Ansible
sets up Docker and Compose, K3s with Helm and K9s, NVIDIA GPU support, and
local HTTPS for Kubernetes apps.

[Quick start](#quick-start) · [Web interfaces](#web-interfaces) ·
[Common commands](#common-commands) · [Configuration](#configuration) ·
[Troubleshooting](#troubleshooting)

## Quick start

**Before you start:** Use Ubuntu 26.04 LTS (amd64) on WSL2 with systemd,
Windows interoperability, and Git. For GPU workloads, use a compatible NVIDIA
GPU and Windows driver. Keep ports 80 and 443 free. Docker Desktop is not required.

1. In Ubuntu, clone and provision the workstation:

   ```bash
   git clone https://github.com/Adami-j/ai-workstation-simple.git
   cd ai-workstation-simple
   bash bootstrap.sh
   export PATH="$HOME/.local/bin:$PATH"
   make check
   make install
   ```

2. Restart the Ubuntu WSL distribution so group permissions take effect.
   In PowerShell, use `wsl --list --verbose` to find its name, then
   `wsl --terminate <distribution-name>` and reopen Ubuntu.
3. Back in the repository, trust the local HTTPS CA and check the installation:

   ```bash
   make trust-windows
   make doctor
   ```

4. Open [Service Lab](https://main.localhost/) in your Windows browser.

## Web interfaces

| App | Open | Use it to |
| --- | --- | --- |
| Service Lab | [main.localhost](https://main.localhost/) | Find web apps published in the cluster. |
| Headlamp | [k8s.dev.localhost](https://k8s.dev.localhost/) | Manage Kubernetes. Run `make headlamp-token` and paste the token into the login screen. |

<img src="ansible/roles/service_directory/files/lab-axolotl.webp" alt="The Service Lab axolotl in a lab coat and safety goggles, holding a mint-green flask" width="180">

Service Lab discovers Traefik routes across all Kubernetes namespaces on every
page load, regardless of which repository deployed them. Links open in a new
tab. The directory shows configured routes, not service health.

**Publish an app:** Give it a Traefik Ingress with a concrete hostname such as
`grafana.dev.localhost`. A Traefik IngressRoute also works with a literal
`Host`, optionally combined with `Path` or `PathPrefix`. A ClusterIP service
without a web route or a temporary port-forward will not appear.

**Redeploy just Service Lab** from the repository root:

```bash
(cd ansible && ansible-playbook playbooks/workstation.yml --tags service_directory)
```

The Headlamp token is valid for one hour and grants full cluster administration.
Use it only on a personal development cluster. Never commit it or any private key.

## Common commands

| Command | What it does |
| --- | --- |
| `make bootstrap` | Install the prerequisites (same as `bash bootstrap.sh`, once Make is available). |
| `make check` | Check Ansible playbook syntax. |
| `make install` | Provision or reapply the workstation configuration. |
| `make trust-windows` | Trust the local CA for the current Windows user. |
| `make doctor` | Diagnose the workstation. |
| `make headlamp-token` | Generate a temporary Headlamp admin token. |
| `make update` | Update system packages. |
| `make help` | List commands. |

## Configuration

- **Versions and hostnames:** Edit [Ansible inventory variables](ansible/inventory/group_vars/all.yml)
  for K3s, Helm, K9s, SOPS, Headlamp, the NVIDIA device plugin, and local hostnames.
  [Bootstrap](bootstrap.sh) pins Ansible Core. Traefik is bundled with K3s.
- **Provisioning:** [Workstation playbook](ansible/playbooks/workstation.yml) and
  [Ansible roles](ansible/roles/). Package updates use the
  [maintenance playbook](ansible/playbooks/maintenance.yml). Existing K3s and Helm
  installations are not automatically upgraded.
- **Networking:** A systemd service forwards `127.0.0.1:80` and `:443` to Traefik in
  K3s. ServiceLB is disabled on new installs; `LoadBalancer` services need another
  implementation. Docker and K3s use separate container runtimes.
- **HTTPS:** mkcert stores certificates and keys in
  `~/.local/share/ai-workstation/pki/`. Traefik uses a wildcard certificate for
  `dev.localhost` and `*.dev.localhost`; Service Lab has its own certificate for
  `main.localhost` and redirects HTTP to HTTPS. Certificates are not renewed
  automatically. Windows trust is an explicit step.

### Run GPU workloads

Select the NVIDIA RuntimeClass and request a GPU in the pod spec. The default
runtime stays unchanged, and GPU sharing and time-slicing are not configured.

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

Check what Kubernetes can allocate:

```bash
kubectl get nodes \
  -o custom-columns='NAME:.metadata.name,GPU:.status.allocatable.nvidia\.com/gpu'
```

### Manage secrets with SOPS and age

Ansible installs SOPS and age. Commit only encrypted manifests; workloads still
consume ordinary Kubernetes Secrets. No Vault or in-cluster operator is needed.

1. Generate a key once as your workstation user, or restore your existing key:

   ```bash
   age_key="${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt"
   install -d -m 700 "$(dirname "$age_key")"
   (umask 077; age-keygen -o "$age_key")
   ```

2. Copy the [example SOPS config](.sops.yaml.example) to `.sops.yaml`. Replace
   `AGE_PUBLIC_RECIPIENT` with the output of `age-keygen -y "$age_key"`. Back up
   the private key outside this repository.
3. Edit encrypted files with `sops edit secrets/<name>.enc.yaml`. To deploy, pipe
   `sops decrypt` into `kubectl apply` using the intended local context. Use
   base64-encoded `data`, not `stringData`, with server-side apply.

<details>
<summary>Try a disposable secret with a dummy value</summary>

Check `kubectl config get-contexts` and set `context` to your local K3s context:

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

</details>

## Troubleshooting

Start with `make doctor`. It checks tools and services, including the SOPS and
age binaries, without accessing private keys.

| Symptom | Check |
| --- | --- |
| Permission denied after install | Restart the Ubuntu WSL distribution so group membership takes effect. |
| Browser does not trust local HTTPS | Run `make trust-windows` from WSL, then retry in the Windows browser. |
| Neither web interface opens | Check `systemctl is-active traefik-forward` and verify ports 80 and 443 are free. |
| An app is missing from Service Lab | Check `kubectl get ingress,ingressroute -A` for its Traefik route and concrete hostname. |
| Headlamp rejects the token | Run `make headlamp-token` again; tokens expire after one hour. |

<details>
<summary>Functional smoke tests</summary>

**Docker, NVIDIA, Kubernetes and Helm** (these commands pull test images):

```bash
docker run --rm hello-world
docker run --rm --gpus all ubuntu:24.04 nvidia-smi
kubectl run smoke-test --image=nginx:alpine
kubectl wait --for=condition=Ready pod/smoke-test --timeout=120s
kubectl delete pod smoke-test
helm list --all-namespaces
```

**Traefik, certificates and Headlamp** from WSL:

```bash
kubectl get svc traefik -n kube-system
systemctl is-active traefik-forward
kubectl get tlsstore -n kube-system
kubectl get secret workstation-tls -n kube-system
kubectl rollout status deployment/headlamp -n headlamp --timeout=120s
curl -fsS -o /dev/null \
  --cacert "$HOME/.local/share/ai-workstation/pki/rootCA.pem" \
  --resolve main.localhost:443:127.0.0.1 \
  https://main.localhost/
```

**HTTPS from Windows**, after importing the CA:

```powershell
curl.exe --ssl-revoke-best-effort --fail --silent --show-error --output NUL https://main.localhost/
```

Open [Headlamp](https://k8s.dev.localhost/) and sign in with a temporary token
to verify browser access.

</details>

## Scope and validation

This is a personal development workstation, not a production or shared
cluster. Keep AI runtimes, databases, and project-specific dependencies in
their own repositories and deploy them as containers or Kubernetes workloads.

[GitHub Actions](.github/workflows/validate.yml) checks Bash scripts with
ShellCheck and validates Ansible syntax; it does not provision a workstation.
Version 1.0.0 was tested on a clean Ubuntu 26.04 LTS WSL2 distribution. Full
clean-install validation of v1.1.0 is pending. GPU access and CUDA computation
were verified on a GeForce RTX 5080. To check idempotence during a clean-install
test, run `make install` again after the first successful setup.
