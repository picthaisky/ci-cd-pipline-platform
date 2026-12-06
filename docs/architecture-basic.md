# Foundational CI/CD Architecture (Basic Tier)

เอกสารนี้อธิบายการออกแบบ Workflow ของ `ci-cd-pipline-platform` ที่ปรับให้เหมาะกับการเริ่มต้นพัฒนาและเรียนรู้ระบบ CI/CD ระดับพื้นฐาน โดยตัด **SonarQube Quality Gate Container** ออก แต่ยังคงหลักการ DevOps ที่สำคัญไว้ครบถ้วน

---

## 1. เปรียบเทียบ Basic Tier vs Enterprise Baseline

| องค์ประกอบ | Foundational (`ci-cd-pipline-platform`) | Enterprise (`Enterprise-DevOps-Platform`) |
| :--- | :--- | :--- |
| **Static Code Quality** | **Native Lint + Unit Tests** (`ruff` + `pytest`) | SonarQube Server + PostgreSQL + `sonar-scanner-cli` Container |
| **Security Scan** | **Optional** (`ENABLE_TRIVY_SCAN` parameter, default `false`) + Harbor scan-on-push | Mandatory Trivy FS + Image Scan + CycloneDX SBOM |
| **Portainer Deployment** | **Portainer CE HTTP API** (`PUT /api/stacks/{id}`) | Portainer Stack Webhook (BE feature) + `:latest` pointer |
| **Health & Rollback** | Hard-fail `/health` verification + **Auto Rollback** ไป `IMAGE_REF` เดิม | Health check loop (warning on timeout) |
| **Docker Networks** | 2 Networks: `management-net`, `app-net` | 6 Networks (`management`, `edge`, `frontend`, `backend`, `data`, `monitoring`) |
| **Ingress / Observability** | Direct port mapping + structured JSON stdout logs | Traefik + Prometheus + Loki + Grafana + Alloy |

---

## 2. เหตุผลเชิงสถาปัตยกรรมของการออกแบบนี้

### 2.1 ทำไมจึงตัด SonarQube Quality Gate Container ออก
- SonarQube + PostgreSQL ใช้ RAM ค่อนข้างสูง (2–4 GB) และต้องตั้งค่า Webhook/Token/Plugin ระหว่าง Jenkins กับ SonarQube ก่อนจึงจะผ่าน Stage ได้
- สำหรับระดับพื้นฐาน การใช้ **Native Linter (`ruff`) + Unit Tests (`pytest`)** ที่รันใน ephemeral `python:3.12-slim` container ช่วยตรวจคุณภาพโค้ดและ Logic ได้รวดเร็วโดยไม่ต้องดูแล Database เพิ่ม

### 2.2 ทำไมต้องใช้ Portainer CE HTTP API แทน Stack Webhook
- ตามข้อมูลความสามารถของ Portainer (ดู [deep-research-report.md](deep-research-report.md)) **Stack Webhook เป็นฟีเจอร์ของ Business Edition (BE)** ไม่รองรับใน Community Edition (CE)
- การใช้ **Portainer HTTP API** ผ่าน `ci/deploy-portainer-api.sh` ทำให้:
  1. ใช้งานได้จริงบน **Portainer CE** ทันที
  2. ส่งค่า `IMAGE_REF` แบบ **Immutable Tag หรือ `@sha256` Digest** เข้าไปใน Stack Environment โดยตรง ไม่ต้องพึ่ง `:latest`
  3. บันทึกค่า `IMAGE_REF` เดิมก่อน Deploy เพื่อใช้ทำ **Automated Rollback** เมื่อ `/health` ไม่ผ่าน

### 2.3 Security Scan แบบ Optional (`ENABLE_TRIVY_SCAN`)
- ใน `Jenkinsfile` มี Parameter `ENABLE_TRIVY_SCAN` (ค่าเริ่มต้น `false`) เพื่อไม่ให้การติดตั้งครั้งแรกติดขัดหากยังไม่ได้ลง `trivy` CLI บน Jenkins Agent
- เมื่อพร้อมใช้งาน เพียงติดตั้ง `trivy` บน Jenkins Agent และติ๊ก `ENABLE_TRIVY_SCAN = true` (หรือเปิด Scan-on-push บน Harbor) ก็จะได้ Vulnerability Gate ทันที

---

## 3. แนวทางอัปเกรดสู่ระดับ Enterprise (Extension Path)

เมื่อทีมและเครื่อง Server พร้อมยกระดับ สามารถต่อยอดจากโครงสร้างนี้ได้เป็นขั้นๆ โดยไม่พัง Pipeline เดิม:
1. **เปิด `ENABLE_TRIVY_SCAN=true`** เป็นค่าเริ่มต้นและเพิ่ม `--format cyclonedx` เพื่อเก็บ SBOM
2. **เพิ่ม Stage SonarQube** ระหว่าง Stage `Lint & Unit Test` และ `Build Docker Image` เมื่อติดตั้ง SonarQube Server พร้อมแล้ว
3. **แยก Docker Build Agent** ออกจาก Jenkins Controller เพื่อเลิก mount `/var/run/docker.sock` บน Controller
4. **เพิ่ม Reverse Proxy (Traefik) และ Observability (Prometheus/Loki/Grafana/Alloy)** ใน `platform/`
