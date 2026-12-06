# Harbor Registry Setup (Foundational Tier)

Harbor is the trusted OCI artifact registry in the 4-plane loop (`GitHub -> Jenkins -> Harbor -> Portainer CE`). Harbor is normally installed on a dedicated Linux VM using the official Harbor online/offline installer.

---

## 1. Create Project & Security Policies

1. Log in to Harbor UI as administrator (`https://<HARBOR_HOST>`).
2. Create a private project named **`apps`** (or match `HARBOR_PROJECT` in `Jenkinsfile`).
3. Under **Projects -> apps -> Configuration**:
   - Optional (recommended): Enable **Automatically scan images on push** (uses Harbor's built-in Trivy scanner, reducing load on Jenkins).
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

## 3. Configure Docker / Jenkins Trust (Lab Self-Signed TLS)

If Harbor uses an internal CA or self-signed certificate in a lab environment:

1. Copy the Harbor CA certificate (`ca.crt`) to `/etc/docker/certs.d/<HARBOR_HOST>/ca.crt` on the Docker host running Jenkins and Portainer workloads.
2. Reload Docker daemon or trust the CA at OS level (`update-ca-certificates`).
3. Verify login from the Jenkins agent host:
   ```bash
   docker login <HARBOR_HOST> -u 'robot$apps+harbor-push'
   ```
