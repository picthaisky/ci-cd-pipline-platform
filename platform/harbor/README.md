# Harbor Registry Setup (Foundational Tier)

Harbor is the trusted OCI artifact registry in the 4-plane loop (`GitHub -> Jenkins -> Harbor -> Portainer CE`). You can either run Harbor on a dedicated VM or deploy it alongside Jenkins in a single Portainer CE stack using [docker-compose.ci-cd.yml](../docker-compose.ci-cd.yml).

---

## 0. Automated Initialization in Combined Portainer Stack

When deploying [docker-compose.ci-cd.yml](../docker-compose.ci-cd.yml) in Portainer CE, the **`harbor-prepare` init-container** automatically generates all Harbor configuration files and signing keys into persistent Docker named volumes (`harbor-secret-data`, `harbor-config-*`). No manual SSH preparation on the Docker host is needed.

- Environment template (non-secret defaults + placeholders) is stored in [stack.env.example](../stack.env.example).
- Local generated secrets live in `platform/stack.env` (gitignored by `.gitignore`) and are loaded into Portainer CE via **Environment variables -> Load variables from .env file** (or **Advanced mode** per [portainer-secrets.env.example](../portainer-secrets.env.example)).

*(Optional: For standalone host-directory Harbor installs outside the combined stack, you can still use [harbor.yml.example](harbor.yml.example) and [prepare-harbor.sh](prepare-harbor.sh).)*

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
