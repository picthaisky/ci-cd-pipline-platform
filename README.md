# ci-cd-pipline-platform

**Foundational CI/CD Pipeline Platform (`GitHub` -> `Jenkins` -> `Harbor` -> `Portainer CE Docker`)**

โปรเจกต์ต้นแบบสำหรับวางระบบ CI/CD ระดับพื้นฐาน (Foundational Tier / Level 1) ที่เน้นความกระชับ ใช้งานได้จริงบน Docker Standalone + Portainer CE โดย **ไม่มี SonarQube Quality Gate Container** และใช้ Native Lint + Unit Test เป็น Quality Gate หลัก พร้อมตัวเลือก `ENABLE_TRIVY_SCAN` ใน `Jenkinsfile`

---

## สถาปัตยกรรม Workflow (6 Core Stages + Optional Scan)

```text
GitHub (Push / PR / Protected main)
   │  Webhook / Poll SCM
   ▼
Jenkins Declarative Pipeline (Custom LTS Image: docker-cli + jq + curl + trivy)
   ├── 1. Initialize & Checkout        ──▶ สร้าง Immutable Tag (<version>-<build>-<sha>)
   ├── 2. Lint & Unit Test             ──▶ Docker build --target test (ruff + pytest) แทน SonarQube
   ├── 3. Build Docker Image           ──▶ Multi-stage Dockerfile (non-root user)
   ├── 4. Security Scan (Optional)     ──▶ ควบคุมด้วย param ENABLE_TRIVY_SCAN (default: false)
   ├── 5. Push Image to Harbor         ──▶ Push Immutable Tag + Resolve Digest
   └── 6. Deploy via Portainer CE API  ──▶ DEV (auto) / PROD (manual approval)
                                           + Verify /health + Auto Rollback
```

---

## โครงสร้างโปรเจกต์

| Path | คำอธิบาย |
| :--- | :--- |
| [AGENTS.md](AGENTS.md) | กติกา Governance ฉบับ Foundational Tier |
| [platform/](platform/) | Docker networks, Combined Stack (`docker-compose.ci-cd.yml` + `stack.env`), Custom Jenkins LTS, Preflight scripts, คู่มือ & สคริปต์เตรียม Harbor |
| [ci/deploy-portainer-api.sh](ci/deploy-portainer-api.sh) | สคริปต์อัปเดต Portainer CE Stack ผ่าน HTTP API + บันทึก `IMAGE_REF` เดิมสำหรับ Rollback |
| [ci/verify-health.sh](ci/verify-health.sh) | สคริปต์ตรวจ `/health` แบบ retry loop (fail จริงเมื่อไม่ผ่าน) |
| [templates/](templates/) | `Jenkinsfile.basic`, `docker-compose.app.yml`, `stack.env.example`, `.dockerignore`, `init-basic-project.ps1` |
| [sample-app/](sample-app/) | ตัวอย่างแอป Python **FastAPI** พร้อม Unit Tests, Multi-stage Dockerfile (`builder`/`test`/`runtime`) และ `Jenkinsfile` |
| [docs/architecture-basic.md](docs/architecture-basic.md) | เปรียบเทียบ Foundational vs Enterprise และแนวทางอัปเกรดในอนาคต |
| [docs/setup-guide.md](docs/setup-guide.md) | คู่มือ Setup ทีละขั้นตั้งแต่สร้าง Network จนทดสอบ E2E + Rollback |
| [docs/deep-research-report.md](docs/deep-research-report.md) | เอกสารวิจัยเชิงลึกด้านความเข้ากันได้และ Security Baseline |

---

## Quick Start

1. สร้าง Docker Networks พื้นฐาน (`management-net`, `app-net`):
   ```powershell
   .\platform\networks\create-networks.ps1
   ```
2. Deploy Stack รวม **`Jenkins + Harbor`** บน Portainer CE (`Stacks -> Add stack -> Repository`) ในคลิกเดียว (มี `harbor-prepare` init-container ให้ในตัว ไม่ต้อง SSH เตรียม config):
   - **Compose path:** `platform/docker-compose.ci-cd.yml`
   - **Environment variables:** สร้าง `platform/stack.env` (gitignored) จาก [platform/stack.env.example](platform/stack.env.example) แล้วอัปโหลดเข้า Portainer CE ด้วยปุ่ม **`Load variables from .env file`**
   - หรือรันเฉพาะ Jenkins ด้วย `docker compose --env-file .env -f platform\jenkins\docker-compose.yml up -d --build` แล้วตรวจด้วย `.\platform\scripts\preflight-check.ps1`
3. อัปเดตค่า `HARBOR_HOST` / Portainer Stack IDs ใน [sample-app/Jenkinsfile](sample-app/Jenkinsfile), push ขึ้น GitHub แล้วรัน Job บน Jenkins (ดูรายละเอียดใน [docs/setup-guide.md](docs/setup-guide.md))
4. นำไปใช้กับโปรเจกต์อื่นด้วย [templates/init-basic-project.ps1](templates/init-basic-project.ps1)
