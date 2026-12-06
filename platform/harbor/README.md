# Harbor Registry Setup (Foundational Tier)

Harbor is the trusted OCI artifact registry in the 4-plane loop (`GitHub -> Jenkins -> Harbor -> Portainer CE`). You can either run Harbor on a dedicated VM or deploy it alongside Jenkins in a single Portainer CE stack using [docker-compose.ci-cd.yml](../docker-compose.ci-cd.yml).

---

## 0. One-Time Host Preparation (for Combined Portainer Stack)

Before deploying [docker-compose.ci-cd.yml](../docker-compose.ci-cd.yml) in Portainer CE, run Harbor's official `prepare` container once on the Docker host to generate internal config files and signing keys under `/opt/harbor/common/config` and `/data/harbor`:

```bash
sudo mkdir -p /opt/harbor
sudo cp platform/harbor/harbor.yml.example /opt/harbor/harbor.yml
# Edit /opt/harbor/harbor.yml (set real hostname, harbor_admin_password, database.password)
sudo bash platform/harbor/prepare-harbor.sh
```

The script prints the generated Harbor secrets to paste into Portainer CE **Environment variables -> Advanced mode** (see [portainer-secrets.env.example](../portainer-secrets.env.example)). Non-secret defaults live in [stack.env](../stack.env).

---

## 1. Create Project & Security Policies

1. Log in to Harbor UI as administrator (`http://<HARBOR_HOST>:8082` or `https://<HARBOR_HOST>`).
2. Create a private project named **`apps`** (or match `HARBOR_PROJECT` in `Jenkinsfile`).
3. Under **Projects -> apps -> Configuration**:
   - Optional (recommended): Enable **Automatically scan images on push** if Trivy adapter is deployed.
   - Optional (recommended): Enable **Prevent vulnerable images from running** once severity policy is agreed.
4. Under **Projects -> apps -> Tag Immutability**:
   - Add rule for repository `**` and tag `**` (or `*.*.*-*`) so released `<version>-<build>-<sha>` tags cannot be overwritten.

---

## 2. Create Least-Privilege Robot Accounts

Separate CI push credentials from CD pull credentials:

| Robot Account | Scope | Permissions | Used By |
| :--- | :--- | :--- | :--- |
| `robot$apps+harbor-push` | Project `apps` | Artifact Push, Artifact Pull | Jenkins (`harbor-robot-push` credential) |
| `robot$apps+harbor-pull` | Project `apps` | Artifact Pull only | Portainer CE Registry setting & Docker runtime |

> Do not grant `Delete` or `Project Admin` permissions to CI/CD robot accounts.

---

## 3. Configure Docker / Jenkins Trust (Lab Self-Signed TLS or HTTP)

If Harbor uses an internal CA or self-signed certificate (or plain HTTP in an isolated lab):

- **Self-signed TLS:** Copy Harbor's `ca.crt` to `/etc/docker/certs.d/<HARBOR_HOST>/ca.crt` on the Docker host running Jenkins and Portainer workloads, and update OS CA trust (`update-ca-certificates`).
- **Isolated Lab HTTP (port `8082`):** Add `"<HARBOR_HOST>:8082"` to `"insecure-registries"` in `/etc/docker/daemon.json` and restart Docker.
- Verify login from the Jenkins container:
  ```bash
  docker exec -it platform-jenkins docker login <HARBOR_HOST> -u 'robot$apps+harbor-push'
  ```
