# คู่มือติดตั้งและใช้งาน CI/CD Pipeline ระดับพื้นฐาน (Step-by-Step)

คู่มือนี้ครอบคลุมการตั้งค่า **GitHub -> Jenkins -> Harbor -> Portainer CE (Docker)** สำหรับรัน [sample-app](../sample-app/) (Python FastAPI) โดยไม่มี SonarQube Container

> **หมายเหตุ:** ค่าเฉพาะองค์กรที่ขึ้นกับสภาพแวดล้อมจริง (เช่น Host IP, Domain, Retention Policy) ให้กำหนดตามเครื่องของคุณ หรือระบุ `TBD` ในเอกสารภายในจนกว่าจะยืนยัน

---

## ขั้นตอนที่ 1: เตรียม Docker Networks พื้นฐาน

รันบนเครื่องที่จะใช้รัน Jenkins, Portainer CE และ Application Container:

**Windows (PowerShell):**
```powershell
.\platform\networks\create-networks.ps1
```

**Linux / macOS (Bash):**
```bash
chmod +x platform/networks/create-networks.sh platform/scripts/preflight-check.sh ci/deploy-portainer-api.sh ci/verify-health.sh
./platform/networks/create-networks.sh
```

---

## ขั้นตอนที่ 2: Build Custom Jenkins Image และสตาร์ท Jenkins LTS + Portainer CE

1. คัดลอก `.env.example` เป็น `.env` และเปลี่ยน `JENKINS_ADMIN_PASSWORD` รวมถึงตรวจสอบค่า `DOCKER_GID` (บน Linux เช็คด้วย `getent group docker | cut -d: -f3`):
   ```bash
   cp .env.example .env
   ```
2. Build และสตาร์ท Jenkins (Custom Image ที่ติดตั้ง `docker-ce-cli`, `jq`, `curl`, `trivy` และ plugins พื้นฐานให้แล้ว) พร้อม Portainer CE:
   ```bash
   docker compose --env-file .env -f platform/jenkins/docker-compose.yml up -d --build
   docker compose --env-file .env -f platform/portainer/docker-compose.yml up -d
   ```
   *(หากไม่ต้องการติดตั้ง Trivy ใน Jenkins Image สามารถตั้ง `INSTALL_TRIVY=false` ใน `.env` ก่อน `--build`)*
3. รัน Preflight Check เพื่อตรวจสอบ Network, Container Health และ CLI tools ภายใน `platform-jenkins`:
   - **Windows (PowerShell):** `.\platform\scripts\preflight-check.ps1`
   - **Linux / macOS (Bash):** `./platform/scripts/preflight-check.sh`

---

## ขั้นตอนที่ 3: ตั้งค่า Harbor Registry

ดูรายละเอียดเต็มใน [platform/harbor/README.md](../platform/harbor/README.md):
1. สร้าง Project ชื่อ `apps` (Private)
2. เปิด Tag Immutability rule สำหรับ release tag
3. สร้าง Robot Account 2 ตัว:
   - `robot$apps+harbor-push` (สิทธิ์ Push + Pull) สำหรับ Jenkins
   - `robot$apps+harbor-pull` (สิทธิ์ Pull อย่างเดียว) สำหรับ Portainer CE

---

## ขั้นตอนที่ 4: ตั้งค่า Portainer CE (Registry, API Key, Initial Stack)

1. เข้า Portainer CE UI (`http://<HOST>:9000` หรือ `https://<HOST>:9443`) และสร้าง Admin user ในครั้งแรก
2. เพิ่ม Harbor Registry ใน **Registries -> Add registry -> Custom registry**:
   - Registry URL: `<HARBOR_HOST>`
   - Authentication: เปิดใช้ และใส่ Username/Secret ของ `robot$apps+harbor-pull`
3. สร้าง **User เฉพาะสำหรับ CI/CD Automation** (เช่น `jenkins-deployer`, Non-Admin) ที่มีสิทธิ์เฉพาะ Environment/Stack ที่อนุญาต จากนั้นสร้าง **API Key** สำหรับ DEV และ PROD
4. สร้าง Stack เริ่มต้นสำหรับ DEV (และ PROD):
   - ไปที่ **Stacks -> Add stack** -> เลือก **Upload** หรือ **Web editor** ใช้เนื้อหาจาก [sample-app/docker-compose.yml](../sample-app/docker-compose.yml)
   - เพิ่ม Environment variables จาก [sample-app/stack.env.example](../sample-app/stack.env.example) (เช่น `IMAGE_REF`, `APP_PORT=8000`, `APP_ENV=development`)
5. จดค่า `endpointId` และ `stackId` จาก URL ของ Portainer Stack (หรือเรียก `GET /api/stacks` ผ่าน curl) เพื่อนำไปใส่ใน Jenkinsfile

---

## ขั้นตอนที่ 5: ตั้งค่า Jenkins Credentials และ Pipeline Job

1. เข้า Jenkins (`http://<HOST>:8080`) -> **Manage Jenkins -> Credentials -> System -> Global credentials**:
   - `harbor-robot-push`: Kind = **Username with password** (ใส่ `robot$apps+harbor-push` และ token)
   - `portainer-api-key-dev`: Kind = **Secret text** (ใส่ Portainer API Key สำหรับ DEV)
   - `portainer-api-key-prod`: Kind = **Secret text** (ใส่ Portainer API Key สำหรับ PROD)
2. ปรับค่าใน `environment {}` ของ [sample-app/Jenkinsfile](../sample-app/Jenkinsfile) ให้ตรงกับเครื่องของคุณ:
   - `HARBOR_HOST`: hostname/IP ของ Harbor จริง
   - `PORTAINER_URL`, `PORTAINER_ENDPOINT_ID`, `PORTAINER_STACK_ID_DEV`, `PORTAINER_STACK_ID_PROD`
   - `DEV_HEALTH_URL` / `PROD_HEALTH_URL`: ค่าเริ่มต้นคือ `http://fastapi-demo:8000/health` (ใช้ได้ทันทีเมื่อ Jenkins และแอปอยู่บน `app-net` เครื่องเดียวกัน; ถ้ารันแอปคนละเครื่องให้เปลี่ยนเป็น `http://<SERVER_IP>:8000/health`)
3. Commit และ Push โค้ดขึ้น GitHub Repository ของคุณ
4. ใน Jenkins สร้าง Job ประเภท **Pipeline** (หรือ Multibranch Pipeline):
   - **Definition:** `Pipeline script from SCM` -> `Git`
   - **Repository URL:** URL ของ Repo `ci-cd-pipline-platform`
   - **Script Path:** `sample-app/Jenkinsfile`

---

## ขั้นตอนที่ 6: ทดสอบ End-to-End และ Rollback

1. **ทดสอบรัน Build (DEV):** เลือก `Build with Parameters` -> `DEPLOY_ENV=DEV`, `ENABLE_TRIVY_SCAN=false` (และติ๊ก `PORTAINER_INSECURE_TLS=true` เฉพาะกรณีต่อ Portainer HTTPS ด้วย self-signed certificate ใน Lab)
   - Pipeline จะ checkout -> รัน `docker build --target test` (`ruff` + `pytest`) -> build runtime image -> push ไป Harbor -> อัปเดต Portainer Stack -> ยิง `GET /health`
2. **ทดสอบ Optional Trivy Scan:** ติ๊ก `ENABLE_TRIVY_SCAN=true` (Trivy CLI ถูกติดตั้งมาใน Custom Jenkins Image แล้ว)
3. **ทดสอบ Rollback อัตโนมัติ:** ตั้ง `DEV_HEALTH_URL` ชี้ไปยัง path ที่ไม่มีอยู่ชั่วคราว (เช่น `/health-broken`) โดยเปิด `ENABLE_AUTO_ROLLBACK=true` -> Pipeline จะ fail และเรียก `ci/deploy-portainer-api.sh` ถอยกลับเป็น `IMAGE_REF` เดิมใน `.prev_image_ref_dev`
