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

## ขั้นตอนที่ 2: Deploy Stack รวม (`Jenkins + Harbor`) บน Portainer CE ในคลิกเดียว

[platform/docker-compose.ci-cd.yml](../platform/docker-compose.ci-cd.yml) มี `harbor-prepare` init-container ให้อยู่แล้ว จึง **ไม่ต้อง SSH ไปเตรียม `/opt/harbor` บนเครื่อง Host** แค่ตั้งค่าและกด Deploy ใน Portainer CE ได้เลย:

### วิธีแนะนำ: Combined Stack (`Jenkins + Harbor` ใน `ci-cd-pipline-platform`)
1. **ใน Portainer CE UI -> `Stacks` -> `+ Add stack`:**
   - **Name:** `ci-cd-pipline-platform`
   - **Build method:** `Repository`
   - **Source:** เลือก GitOps Source `ci-cd-pipline-platform`
   - **Repository reference:** `refs/heads/main` (หรือ branch ที่ push ไว้)
   - **Compose path:** `platform/docker-compose.ci-cd.yml` *(แม่แบบตัวแปรใน Git คือ [platform/stack.env.example](../platform/stack.env.example))*
2. **Environment variables:**
   - คัดลอก `platform/stack.env.example` เป็น `platform/stack.env` ในเครื่องของคุณ (ถูก ignore ใน `.gitignore` ไม่ติดเข้า Git) พร้อมใส่ค่า Secret ที่ Generate แล้ว
   - ในหน้า Portainer CE กด **`Load variables from .env file`** แล้วเลือกไฟล์ `platform/stack.env` จากเครื่องของคุณ (หรือวางใน **`Advanced mode`** ตาม [platform/portainer-secrets.env.example](../platform/portainer-secrets.env.example))
   - กด **`Deploy the stack`** -> `harbor-prepare` จะสร้าง config และ keys ลง named volumes แล้วสตาร์ท Jenkins + Harbor ให้ครบทุก container อัตโนมัติ
3. รัน Preflight Check เพื่อตรวจสอบ Network, Container Health และ CLI tools ภายใน `platform-jenkins`:
   - **Windows (PowerShell):** `.\platform\scripts\preflight-check.ps1`
   - **Linux / macOS (Bash):** `./platform/scripts/preflight-check.sh`

*(ทางเลือก: หากมี Harbor แยกเครื่องอยู่แล้ว ให้ใช้ `platform/jenkins/docker-compose.yml` แทน หรือใช้ [prepare-harbor.sh](../platform/harbor/prepare-harbor.sh) สำหรับการติดตั้งลง host path โดยตรง)*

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
   - เพิ่ม Environment variables จาก [sample-app/stack.env.example](../sample-app/stack.env.example) (เช่น `IMAGE_REF`, `APP_PORT=8830`, `APP_ENV=development`)
5. จดค่า `endpointId` และ `stackId` จาก URL ของ Portainer Stack (หรือเรียก `GET /api/stacks` ผ่าน curl) เพื่อนำไปใส่ใน Jenkinsfile

---

## ขั้นตอนที่ 5: ตั้งค่า Jenkins Credentials และ Pipeline Job

1. เข้า Jenkins (`http://<HOST>:8085`) -> **Manage Jenkins -> Credentials -> System -> Global credentials**:
   - `github-pat`: Kind = **Username with password** (ใส่ GitHub username และ Fine-Grained PAT สำหรับดึงโค้ด + ส่ง Commit Status)
   - `harbor-robot-push`: Kind = **Username with password** (ใส่ `robot$apps+harbor-push` และ token)
   - `portainer-api-key-dev`: Kind = **Secret text** (ใส่ Portainer API Key สำหรับ DEV)
   - `portainer-api-key-prod`: Kind = **Secret text** (ใส่ Portainer API Key สำหรับ PROD)
2. ปรับค่าใน `environment {}` ของ [sample-app/Jenkinsfile](../sample-app/Jenkinsfile) ให้ตรงกับเครื่องของคุณ:
   - `HARBOR_HOST`: hostname/IP ของ Harbor จริง
   - `PORTAINER_URL`, `PORTAINER_ENDPOINT_ID`, `PORTAINER_STACK_ID_DEV`, `PORTAINER_STACK_ID_PROD`
   - `DEV_HEALTH_URL` / `PROD_HEALTH_URL`: ค่าเริ่มต้นคือ `http://fastapi-demo:8000/health` (ใช้ได้ทันทีเมื่อ Jenkins และแอปอยู่บน `app-net` เครื่องเดียวกัน; ถ้ารันแอปคนละเครื่องให้เปลี่ยนเป็น `http://<SERVER_IP>:8830/health`)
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

---

## GitHub Integration & Webhook Checklist

1. **สร้าง Fine-Grained GitHub PAT (สิทธิ์ต่ำสุดที่จำเป็น):**
   - ไปที่ GitHub -> **Settings -> Developer settings -> Personal access tokens -> Fine-grained tokens**
   - จำกัดสิทธิ์เฉพาะ Repository `ci-cd-pipline-platform` และตั้ง Permissions:
     - `Contents`: **Read-only**
     - `Commit statuses`: **Read and write** *(ให้ Jenkins ส่งผล Pass/Fail กลับเข้า PR)*
     - `Pull requests`: **Read-only**
     - `Metadata`: **Read-only**
   - นำไปบันทึกใน Jenkins Credential (`github-pat`) และใน Portainer **GitOps Sources**

2. **ตั้งค่า Jenkins Job (แนะนำ Multibranch Pipeline ด้วย `github-branch-source`):**
   - ใช้ **Multibranch Pipeline** -> Add source **GitHub** -> เลือก `github-pat`
   - ตั้ง **Discover branches** และ **Discover pull requests from origin** (Merging the pull request with the current target branch revision)
   - **หมายเหตุความปลอดภัย:** ใน `Jenkinsfile` มีการป้องกัน `!env.CHANGE_ID` ไว้ที่ Stage `Push Image to Harbor` และ `Deploy` แล้ว ดังนั้น Pull Request จะรันเฉพาะ `Lint & Unit Test` + `Build Docker Image` และส่ง Status Check กลับ GitHub โดยไม่เข้าถึง Harbor/Portainer secrets

3. **ตั้งค่า GitHub Webhook (และ Fallback Polling):**
   - **กรณี Jenkins มี HTTPS URL ที่ GitHub เรียกถึงได้:**
     - ไปที่ GitHub Repo -> **Settings -> Webhooks -> Add webhook**
     - **Payload URL:** `https://<JENKINS_DOMAIN>/github-webhook/` *(ต้องมี `/` ปิดท้ายเสมอ)*
     - **Content type:** `application/json`
     - **Secret:** สร้างรหัสสุ่มแล้วนำไปตั้งให้ตรงกันใน Jenkins (**Manage Jenkins -> System -> GitHub -> GitHub Servers -> Secret**)
     - **Events:** เลือก `Just the push event` หรือ `Let me select individual events` (`Pushes`, `Pull requests`)
   - **กรณี Jenkins อยู่ในวง LAN/Lab ที่ GitHub ยิงเข้าไม่ได้:** `Jenkinsfile` มี `pollSCM('H/5 * * * *')` ให้อยู่แล้ว (Jenkins จะดึงโค้ดอัตโนมัติทุก ~5 นาที)

4. **ตั้งค่า Branch Protection Rules บน GitHub:**
   - เปิด **Branch protection** (หรือ Rulesets) ให้ branch `main` และ `develop`:
     - Require a pull request before merging (อย่างน้อย 1 approval)
     - Require status checks to pass before merging (เลือก Jenkins status check)
     - ปิด force-push และ branch deletion

5. **ตรวจให้ Git Remote และ Branch ในเครื่องตรงกับ Portainer:**
   - ตรวจสอบด้วย `git remote -v` และ `git branch -a` ว่าปลายทาง `origin` ชี้ไปยัง repository เดียวกับใน Portainer **GitOps Sources** และ branch ที่ push ตรงกับ **Repository reference** (เช่น `refs/heads/main`)
