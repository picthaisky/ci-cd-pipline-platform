# Deep Research: CI/CD Pipeline GitHub → Jenkins → Harbor → Portainer Docker

## สรุปสำหรับผู้บริหารและข้อกำหนดจาก AGENTS.md

งานวิจัยนี้ตรวจสอบเอกสารทางการของ GitHub, Jenkins, Harbor, Portainer, Docker ตลอดจน OCI, SPDX, SLSA และ Sigstore โดยอ้างอิงสถานะที่ตรวจสอบเมื่อ **6 ธันวาคม 2026 (Asia/Bangkok)** และเป็น **reference architecture** เท่านั้น ไม่มีการ deploy, แก้ configuration, ทดสอบกับ infrastructure จริง หรือยืนยันว่าระบบใดผ่าน acceptance/security test แล้ว

แม้คำขอปัจจุบันไม่ได้ระบุ repository หรือส่งไฟล์มาโดยตรง แต่จาก File Library พบ `AGENTS.md` ของโครงการ `enterprise-devops-blueprint` จึงสามารถอ่าน policy ดังกล่าวได้ อย่างไรก็ตาม ไม่สามารถ inspect working tree, nested `AGENTS.md`, repository conventions ปัจจุบัน หรือ runtime configuration จริงได้ ดังนั้นข้อเสนอด้าน architecture ที่ตามมาจะถือเป็น draft ภายใต้นโยบายนี้ ไม่ใช่การเปลี่ยนระบบจริง. `AGENTS.md` กำหนด baseline เป็น GitHub, Jenkins, SonarQube, Trivy, Harbor, Docker/Compose, Portainer และ observability; กำหนดให้ production ใช้ immutable release artifact, approval, health verification, rollback, audit trail, least privilege และห้ามให้ Portainer กลายเป็นช่องทาง deploy ที่ bypass CI/CD. fileciteturn1file0

ข้อสรุปหลักคือ architecture ที่เหมาะที่สุดสำหรับ baseline ปัจจุบันคือ:

```text
Developer
   |
   v
GitHub
 PR / protected branches / release tag
   |
   | webhook
   v
Jenkins
   |
   +--> build / test / quality / security
   +--> container build
   +--> SBOM / provenance
   +--> vulnerability scan
   +--> image signing
   |
   v
Harbor
 immutable image + digest + signature + SBOM
   |
   | promotion/deployment
   v
Portainer
   |
   +--> DEV    Docker Standalone / Compose
   +--> UAT    Docker Standalone or Swarm
   +--> PROD   Docker Standalone initially
               or ADR-approved Swarm for HA
```

แนวทาง deployment ที่แนะนำคือ **Jenkins เป็น release orchestrator และ Portainer เป็น controlled deployment interface** โดย Jenkins เรียก Portainer API เพื่อ deploy image ที่ระบุด้วย immutable tag/digest สำหรับ production. Portainer Git-based stack เหมาะสำหรับเก็บ Compose configuration เป็น source of truth และ Portainer webhook เหมาะสำหรับ workflow ที่ง่าย แต่ webhook ของ stack เป็น **Business Edition feature** และให้ control/audit ได้น้อยกว่า API-based orchestration จาก Jenkins. citeturn473407search0turn139046search2turn955598view0

## Version baseline และ capability constraints

ณ วันที่ตรวจสอบ Jenkins stable LTS คือ **2.580.3**, ออกวันที่ 25 พฤศจิกายน 2026 และ Jenkins ระบุ tested JDK เป็น Java 21 และ 25; weekly release อยู่ที่ 2.593 เมื่อ 1 ธันวาคม 2026. สำหรับ production แนะนำให้ใช้ LTS และ pin Jenkins รวมถึง plugin versions ผ่าน compatibility/security review แทนการติดตาม weekly โดยอัตโนมัติ. citeturn936444search0turn936444search1turn936444search2

Harbor documentation ปัจจุบันมี **Harbor 2.16.0** และรองรับ OCI artifacts, Trivy-based vulnerability scanning, robot accounts, tag immutability, retention policies และ Cosign/Notation signatures. Harbor เริ่มรองรับ Cosign ตั้งแต่ 2.5 และสามารถบังคับ content trust เพื่อไม่ให้ pull unsigned artifacts ได้. citeturn936444search3turn936444search4turn489285search5

Portainer ต้องระวังเรื่อง release stream เป็นพิเศษ. ข้อมูล upstream ล่าสุดที่ตรวจสอบพบ **Portainer 2.45.4 LTS** เป็น release ล่าสุดในสาย 2.45 LTS และ release lifecycle ระบุ 2.45 LTS เริ่มเดือนสิงหาคม 2026 โดย maintenance ถึงพฤษภาคม 2027. ในขณะเดียวกันมี **Portainer 3.1.0 STS** ประกาศในเดือนพฤศจิกายน 2026 ดังนั้นไม่ควรเขียน automation โดยสมมติว่า API ของ 2.39 หรือ 2.45 เหมือน 3.x โดยไม่ตรวจ Swagger/API ของ instance จริง. citeturn890914search2turn890914search4turn139046search1

มีข้อสังเกตสำคัญว่า Portainer public API documentation ที่ search index ปัจจุบันยังอ้าง API documentation ของ **BE/CE 2.39.0** แม้ release stream เดินมาถึง 2.45.x และ 3.x แล้ว ดังนั้นตัวอย่าง API ในรายงานนี้ถือเป็น **verified pattern แต่ยังต้อง validate endpoint/schema กับ exact installed version ก่อน production**. Portainer เองระบุว่า HTTP API สามารถ automate สิ่งที่ทำผ่าน UI และ API token inherit permission ของ user ที่สร้าง token. citeturn139046search0turn473407search0

Portainer สามารถจัดการได้ทั้ง Docker Standalone และ Docker Swarm. สำหรับ Swarm Portainer รองรับ Agent, Docker API/socket และ Edge Agent หลายแบบ แต่การต่อ Docker API โดยตรงถูกระบุว่าเป็น legacy option และ Portainer แนะนำ Agent/Edge Agent ตามกรณีใช้งาน. citeturn799994search7turn799994search9turn799994search10

ความสามารถที่เกี่ยวข้องกับ CI/CD มีรายละเอียดดังนี้:

| Capability | CE | BE | Standalone | Swarm | ข้อสังเกต |
|---|---:|---:|---:|---:|---|
| HTTP API | Yes | Yes | Yes | Yes | token จำกัดตามสิทธิ์ user |
| Git-based stack | Yes | Yes | Yes | Yes | Compose file จาก Git |
| GitOps polling/webhook update | มีใน stack workflow ปัจจุบัน | Yes | Yes | Yes | ต้อง validate edition/version จริง |
| Stack webhook | No | **Yes** | Yes | Yes | ไม่รองรับ Edge environment |
| Relative-path Git volumes | No | **Yes** | Yes | Yes | BE-only |
| Registry credentials | Yes | Yes | Yes | Yes | สามารถเลือก registry ต่อ stack |
| Swarm rolling update/rollback | N/A | N/A | No native orchestrated rollout | Yes | ใช้ `update_config` / `rollback_config` |

Portainer ระบุชัดว่า stack webhook เป็น Business Edition และใช้ได้เฉพาะ non-Edge environments. Git repository stack สามารถเลือก branch/reference และ Compose path ได้ ส่วน GitOps update สามารถ poll Git หรือรับ webhook และ Portainerจะเทียบ commit hash ก่อน deploy. citeturn139046search2turn955598view0turn139046search6

Docker Standalone กับ Swarm ไม่ควรถูกมองว่า equivalent ในเรื่อง deployment semantics. Compose บน single host เหมาะกับ workload ที่ยอมรับ single-host failure domain ได้ ขณะที่ Swarm มี native service update/rollback configuration เช่น `update_config` และ `rollback_config`. citeturn748052search5turn748052search6

## Architecture และ deployment strategy ที่แนะนำ

สำหรับ DEV ให้ Jenkins build/test image จาก feature/develop flow แล้ว push ไป Harbor project สำหรับ development จากนั้น deploy ไป Docker Standalone ผ่าน Portainer API. การ deploy DEV สามารถ auto-deploy หลัง CI ผ่านได้ เพราะ blast radius ต่ำ แต่ควรใช้ tag ที่ trace กลับ commit ได้ เช่น `sha-a82f912` แทน `latest` อย่างเดียว. GitHub สามารถตั้ง protected branches หรือ rulesets ให้ PR ต้องผ่าน status checks ก่อน merge ได้. citeturn859366search0turn859366search1

สำหรับ staging/UAT ควร promote **image digest เดิม** ที่สร้างใน CI แทน rebuild ใหม่ เพื่อรักษา chain of custody. Harbor tag immutability ทำให้ tag ที่ match rule ไม่สามารถถูก overwrite/re-tag/delete ได้ และ digest ยังคงเป็น content identity ที่เชื่อถือได้กว่า mutable tag. citeturn936444search5turn496480search9

สำหรับ PROD ควรใช้ explicit release เช่น:

```text
harbor.example.internal/platform/orders-api:1.8.3
sha256:92b1...
```

Jenkins ต้อง resolve digest หลัง push และบันทึก `release tag → digest → Git commit → Jenkins build`. Production deployment ควรอ้าง digest โดยตรง หรืออย่างน้อย immutable release tag พร้อม verify digest ก่อน deploy. OCI Distribution Specification กำหนด API สำหรับ content-addressed OCI artifacts และ Harbor รองรับโมเดลนี้. citeturn496480search9turn936444search5

### การเปรียบเทียบวิธี Deploy ผ่าน Portainer

**Portainer API** เป็นตัวเลือกที่แนะนำสำหรับ pipeline หลัก เพราะ Jenkins สามารถ control release version, approval, deployment timestamp, response/error, post-deploy health check และ rollback logic ได้โดยตรง. API key inherit สิทธิ์ของ Portainer user ดังนั้นควรสร้าง automation identity แยก DEV/UAT/PROD และไม่ใช้ administrator token. citeturn473407search0

**Stack webhook** ใช้ง่ายกว่าและเหมาะกับ non-critical environment แต่เป็น BE-only และ URL เองทำหน้าที่เสมือน deployment credential จึงต้องเก็บเป็น secret. Webhook สามารถ redeploy หรือเปลี่ยน tag และรับ environment variables ผ่าน query string ได้ ซึ่งทำให้ควบคุมง่ายแต่ก็เพิ่มความเสี่ยงถ้า URL หลุดหรือ pipeline ส่ง variable ไม่ถูกต้อง. citeturn139046search2

**Git-based stack/GitOps** เหมาะสำหรับ configuration-as-code เพราะ Portainerเก็บ commit hash ของ deployment ล่าสุดและสามารถ poll หรือใช้ webhook trigger เพื่อตรวจ commit ใหม่. ข้อเสียคือ Jenkins จะสูญเสีย orchestration ownership บางส่วน เพราะ deployment decision เกิดใน Portainer และ image update ที่ใช้ mutable tag อาจไม่สัมพันธ์แบบหนึ่งต่อหนึ่งกับ Git commit ของ Compose repository. ดังนั้น production ควรเปลี่ยน Git config ให้ระบุ immutable digest/tag ใน PR แล้วให้ Jenkins/approval process เป็นผู้ merge/publish deployment commit. citeturn139046search6turn955598view0

ข้อเสนอที่สมดุลคือ:

```text
DEV
GitHub -> Jenkins -> Harbor -> Portainer API
Automatic after CI

UAT
GitHub release/* -> Jenkins -> Harbor
                  -> approval
                  -> Portainer API

PROD
GitHub main/release tag
        |
        v
Jenkins
  verify digest/signature/scan
        |
  manual approval
        |
        v
Portainer API
        |
        v
deploy immutable Harbor digest
        |
 health + smoke test
        |
 success / rollback
```

ถ้าองค์กรต้องการให้ Git เป็น deployment source of truth อย่างเข้มข้น สามารถใช้ repository แยก เช่น `application-deployments` แล้วให้ Jenkins update digest ผ่าน PR; Portainer GitOps รับเฉพาะ merged commit จาก protected branch. วิธีนี้ใกล้ GitOps มากที่สุดโดยไม่ต้องเพิ่ม Argo CD ซึ่งสอดคล้องกับ `AGENTS.md` ที่ระบุว่าไม่ควรนำ platform ใหม่เข้ามาก่อนมี requirement รองรับ. fileciteturn1file0

## Pipeline, Harbor supply-chain controls และตัวอย่าง configuration

GitHub ควรใช้ pull request กับ branch protection/rulesets โดยบังคับ required review, required status checks, conversation resolution และปิด force-push/deletion สำหรับ `main`/release branches ตามความเหมาะสม. GitHub สามารถผูก required status check กับ expected GitHub App source เพื่อลดกรณี integration อื่น spoof status ชื่อเดียวกัน. citeturn859366search0turn859366search1

GitHub webhook ที่เรียก Jenkins ต้องใช้ TLS และ webhook secret. GitHub ส่ง HMAC-SHA256 ใน `X-Hub-Signature-256` และแนะนำให้ receiver verify signature ด้วย constant-time comparison ก่อน process event. Jenkins GitHub plugin รองรับ endpoint รูปแบบ `$JENKINS_BASE_URL/github-webhook/` และสามารถ trigger SCM polling/build เมื่อรับ push webhook. citeturn748052search7turn804132search0

Jenkinsfile ด้านล่างใช้ Declarative Pipeline syntax ที่ตรวจเทียบกับเอกสาร Jenkins ปัจจุบัน; Jenkins แนะนำเก็บ `Jenkinsfile` ใน SCM และ controller ควร orchestration ส่วน workload ทำบน agents. ยังไม่ได้ lint ด้วย Jenkins instance จริงและ plugin/API availability ต้องตรวจจาก controller ที่ใช้งาน. citeturn859366search2turn859366search3turn160073search4

```groovy
pipeline {
    agent { label 'docker-build' }

    options {
        disableConcurrentBuilds(abortPrevious: true)
        timeout(time: 45, unit: 'MINUTES')
        skipDefaultCheckout(true)
    }

    environment {
        HARBOR_HOST = 'harbor.example.internal'
        HARBOR_PROJECT = 'platform'
        IMAGE_NAME = 'orders-api'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                script {
                    env.GIT_SHA = sh(
                        script: 'git rev-parse --short=12 HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = "sha-${env.GIT_SHA}"
                    env.IMAGE = "${env.HARBOR_HOST}/${env.HARBOR_PROJECT}/${env.IMAGE_NAME}:${env.IMAGE_TAG}"
                }
            }
        }

        stage('Test') {
            steps {
                sh './ci/test.sh'
            }
        }

        stage('Build and SBOM') {
            steps {
                sh '''
                    set -eu
                    docker buildx build \
                      --pull \
                      --sbom=true \
                      --provenance=mode=max \
                      --tag "$IMAGE" \
                      --load \
                      .
                '''
            }
        }

        stage('Scan') {
            steps {
                sh '''
                    set -eu
                    trivy image \
                      --exit-code 1 \
                      --severity HIGH,CRITICAL \
                      "$IMAGE"
                '''
            }
        }

        stage('Push') {
            steps {
                withCredentials([
                    usernamePassword(
                        credentialsId: 'harbor-ci-push',
                        usernameVariable: 'HARBOR_USER',
                        passwordVariable: 'HARBOR_PASSWORD'
                    )
                ]) {
                    sh '''
                        set +x
                        printf '%s' "$HARBOR_PASSWORD" |
                          docker login "$HARBOR_HOST" \
                          --username "$HARBOR_USER" \
                          --password-stdin

                        docker push "$IMAGE"
                        docker logout "$HARBOR_HOST"
                    '''
                }
            }
        }

        stage('Resolve Digest') {
            steps {
                script {
                    env.IMAGE_DIGEST = sh(
                        script: '''
                            docker buildx imagetools inspect "$IMAGE" \
                              --format '{{json .Manifest.Digest}}' |
                              tr -d '"'
                        ''',
                        returnStdout: true
                    ).trim()
                }
            }
        }

        stage('Sign') {
            steps {
                sh '''
                    set -eu
                    cosign sign --yes \
                      "${HARBOR_HOST}/${HARBOR_PROJECT}/${IMAGE_NAME}@${IMAGE_DIGEST}"
                '''
            }
        }

        stage('Production Approval') {
            when {
                branch 'main'
            }
            steps {
                input(
                    message: "Deploy ${IMAGE_TAG} (${IMAGE_DIGEST}) to PROD?",
                    ok: 'Deploy'
                )
            }
        }

        stage('Deploy') {
            when {
                branch 'main'
            }
            steps {
                withCredentials([
                    string(
                        credentialsId: 'portainer-prod-api-key',
                        variable: 'PORTAINER_API_KEY'
                    )
                ]) {
                    sh '''
                        set +x

                        ./ci/deploy-portainer.sh \
                          --image-digest "$IMAGE_DIGEST"
                    '''
                }
            }
        }

        stage('Health Check') {
            when {
                branch 'main'
            }
            steps {
                sh './ci/verify-deployment.sh'
            }
        }
    }

    post {
        always {
            deleteDir()
        }
    }
}
```

Docker Buildx รองรับ `--sbom` และ `--provenance`; provenance ใช้ SLSA provenance schema และ BuildKit เก็บ attestation ร่วมกับ image index. อย่างไรก็ตาม `--load` จะมีข้อจำกัดเรื่อง attestation หาก Docker daemon ใช้ classic image store; สำหรับ production builder ควรใช้ `docker-container` Buildx driver และ push โดยตรงด้วย `--push` เพื่อรักษา attestations ใน registry. citeturn748052search0turn748052search1turn748052search2

SBOM ควรใช้ format ที่องค์กรและ tooling รองรับ เช่น SPDX; SPDX เป็น ISO/IEC 5962:2021 และ current SPDX document family อยู่ที่ 3.0. SLSA specification ที่ตรวจสอบอยู่ที่ version 1.2 และกำหนด provenance model สำหรับการบันทึกว่า artifact ถูกสร้างจาก source/build process ใด. citeturn804132search1turn804132search33turn804132search15

การ sign ควรใช้ Cosign พร้อม KMS/HSM หรือ controlled signing identity แทนเก็บ private key เป็น plain Jenkins credential ถ้า infrastructure รองรับ. Cosign รองรับ self-managed/KMS keys และ keyless identity-based signing; Harbor สามารถเก็บ signature เป็น OCI accessory และ enforce signed-artifact pull policy. citeturn496480search40turn496480search43turn936444search4

Harbor CI push credential ควรเป็น project robot account ที่มีเพียง push/pull เท่าที่ต้องใช้. Harbor เตือนว่าบาง permission เช่น `Update Project Member` หรือ tag-retention control สามารถให้ผลเทียบเท่าสิทธิ์ที่ทรงพลังหรือทำให้ artifacts ถูกลบทางอ้อม จึงไม่ควรให้ CI robot account. citeturn489285search6turn489285search7

สำหรับ production Harbor project ควรเปิด tag immutability สำหรับ release tags และกำหนด retention policy ที่ไม่ลบ releases ที่ยังเป็น rollback target. Harbor สามารถ block pull ของ artifact ตาม vulnerability severity และสามารถบังคับ signed artifacts ก่อน pull ได้. citeturn936444search5turn489285search1turn489285search2turn489285search4

ตัวอย่าง Compose ควรอ้าง image จาก external variable โดยไม่ฝัง secret:

```yaml
services:
  api:
    image: ${IMAGE_REF:?IMAGE_REF is required}
    restart: unless-stopped

    environment:
      ASPNETCORE_ENVIRONMENT: ${APP_ENVIRONMENT:-Production}

    ports:
      - "8080:8080"

    healthcheck:
      test: ["CMD", "curl", "-fsS", "http://localhost:8080/health/ready"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 20s

    read_only: true

    tmpfs:
      - /tmp

    security_opt:
      - no-new-privileges:true
```

Production deployment environment จึงส่งเพียง:

```text
IMAGE_REF=harbor.example.internal/platform/orders-api@sha256:...
APP_ENVIRONMENT=Production
```

Portainer รองรับการกำหนด environment variables แยกจาก Compose และสามารถเลือก registry credential ที่จะใช้กับ stack ได้. ใน Swarm `env_file` ไม่ทำงานผ่าน `docker stack deploy` ตามข้อจำกัดที่ Portainer ระบุ จึงต้องออกแบบ secrets/configuration ต่างจาก Docker Standalone. citeturn799994search0turn955598view0

## Security model, approvals, rollback และ operations

Jenkins controller ไม่ควร mount `/var/run/docker.sock` และไม่ควรทำ Docker builds บน controller. Docker เอกสารระบุว่าผู้ที่ควบคุม Docker daemon มีอำนาจสูงมากบน host และการเปิด daemon API โดยไม่มี TLS อาจนำไปสู่ privilege escalation; ถ้าต้อง remote-control daemon ให้ใช้ SSH หรือ TLS client certificates และจำกัด network exposure. citeturn748052search3turn748052search4

แนะนำแยก Jenkins agents อย่างน้อยเป็น `untrusted-ci`, `docker-build`, `signing`, และ `deploy-prod`. Agent ที่ใช้ signing หรือ production deployment ไม่ควรรัน PR ที่ไม่ได้ trust. Jenkins เองเตือนชัดว่าหาก fork PR สามารถรัน code ภายใน scope ของ `withCredentials` ผู้ส่ง PR สามารถแก้ test/code เพื่อขโมย credential ได้ แม้ไม่ได้แก้ Jenkinsfile. citeturn160073search0turn160073search3

สำหรับ GitHub fork PR ให้ run เฉพาะ checkout/lint/build/test ที่ไม่มี secrets, registry push, signing หรือ deployment credentials. GitHub Branch Source มี trust policies สำหรับ fork PR และ Jenkins documentation แนะนำ trust เฉพาะ users ที่มี Admin/Write permission เมื่อเหมาะสม. citeturn160073search1

Credentials ควร scope ต่ำที่สุด เช่น Harbor credential ที่ Jenkins Folder/project แทน Global และ production Portainer API token ควรแยกจาก DEV/UAT. Jenkins แนะนำให้กำหนด credentials ที่ lowest applicable scope และเตือนว่า masking log ไม่สามารถป้องกัน malicious Pipeline ที่ตั้งใจดึง secret ได้. citeturn160073search2turn160073search3

Portainer API identity สำหรับ Jenkins ควรเป็น non-admin user ซึ่งเห็นเฉพาะ production environment/stack ที่อนุญาต เพราะ API token inherit permission ของ user. Harbor deployment credential ใน Portainer ควรเป็น read-only robot account และแยกจาก CI push robot. citeturn473407search0turn489285search6

Network path ที่ควรอนุญาตโดยหลักคือ:

```text
GitHub          -> Jenkins webhook endpoint : HTTPS
Jenkins Agent   -> GitHub                  : HTTPS
Jenkins Agent   -> Harbor                  : HTTPS
Jenkins         -> Portainer               : HTTPS 9443
Portainer Agent -> Docker environment      : restricted internal network
Docker runtime  -> Harbor                  : HTTPS
Operator        -> Portainer               : restricted management network
```

ไม่ควรเปิด Jenkins admin UI, Harbor admin, Portainer หรือ Docker Engine API ต่อ public Internet โดยตรงหากไม่มีเหตุผลและ compensating controls. Docker ระบุว่า remote daemon API ต้องได้รับการป้องกันด้วย TLS/SSH และ Portainerรองรับ TLS สำหรับ management access. citeturn748052search3turn799994search7

Concurrency ต้องป้องกัน deploy ซ้อน environment เดียวกัน. สำหรับ Jenkins สามารถใช้ `disableConcurrentBuilds`; ใน production ที่มีหลาย application ควรเพิ่ม resource/environment lock เพื่อไม่ให้ release A และ release B update stack เดียวกันพร้อมกัน. Declarative Pipeline รองรับ pipeline-level options เช่น timeout/retry/checkout behavior และ production approval สามารถใช้ Pipeline `input` stage. citeturn859366search2

Rollback ต้องบันทึก previous known-good digest ก่อน deploy. ถ้า health check/smoke test fail ให้ redeploy previous digest. ใน Docker Standalone rollback นี้คือ pipeline-level action; ส่วน Swarm รองรับ service-level `rollback_config` และ `update_config.failure_action: rollback`. citeturn748052search6

Database migration เป็นข้อยกเว้นสำคัญ: image rollback ไม่ได้แปลว่า schema rollback ปลอดภัย ดังนั้น production pipeline ควรใช้ backward-compatible migrations หรือ expand/contract strategy และไม่ควร claim automatic rollback ถ้ามี irreversible migration. ข้อนี้สอดคล้องโดยตรงกับ rollback policy ใน `AGENTS.md`. fileciteturn1file0

ด้าน audit ควรบันทึกอย่างน้อย `Git commit`, PR, Jenkins build URL/ID, image tag, image digest, SBOM/provenance reference, signature verification result, Harbor scan status, approver, Portainer stack/environment, previous digest, new digest และ health/smoke result. Harbor มี audit/project metadata ส่วน Jenkins/GitHub/Portainer มี event/build/deployment records ตามแต่ edition และ configuration. citeturn489285search10turn473407search0

## Sequence diagram และ implementation roadmap

ลำดับ production ที่แนะนำคือ:

```mermaid
sequenceDiagram
    actor Dev as Developer
    participant GH as GitHub
    participant J as Jenkins
    participant H as Harbor
    participant P as Portainer
    participant D as Docker Runtime
    participant O as Operator

    Dev->>GH: Pull Request
    GH->>J: Signed webhook
    J->>GH: Checkout exact commit
    J->>J: Test / Quality / Security

    J->>J: Build OCI image
    J->>J: Generate SBOM + provenance
    J->>J: Vulnerability scan

    J->>H: Push immutable image
    H-->>J: OCI digest

    J->>H: Sign / verify image
    J->>H: Verify scan/policy

    J->>O: Production approval
    O-->>J: Approved

    J->>P: Deploy immutable digest
    P->>H: Pull image
    H-->>P: Authorized artifact
    P->>D: Replace/roll out workload

    J->>D: Health / smoke check

    alt healthy
        J->>GH: Report deployment success
    else failed
        J->>P: Restore previous digest
        P->>D: Roll back
        J->>GH: Report deployment failure
    end
```

GitHub status checks/branch protection สามารถทำให้ merge รอ CI result ได้ ขณะที่ Jenkins Pipeline-as-Code ทำให้ build/deploy process ถูก version และ review ไปพร้อม source. citeturn859366search0turn859366search3

Implementation ควรทำเป็นช่วงเพื่อลดความเสี่ยง: ช่วงแรกกำหนด exact versions, topology, TLS/PKI, GitHub branch rules, Harbor projects/robots และ Portainer environment RBAC; ต่อด้วย Jenkins CI ที่ยังไม่ deploy; จากนั้นเพิ่ม image push, digest recording, Trivy/SBOM/signing; ต่อด้วย DEV deployment ผ่าน Portainer; UAT approval; และท้ายสุด PROD approval, health check, rollback, audit/observability. แนวทาง incremental นี้สอดคล้องกับ policy ที่ให้ใช้ reversible decisions และห้ามเปลี่ยน architecture ที่มี risk สูงโดยไม่ document/approve. fileciteturn1file0

Acceptance criteria ขั้นต่ำควรกำหนดให้ PR ที่ CI fail ไม่ merge ได้, untrusted PR ไม่เข้าถึง Harbor/Portainer/signing secrets, release image ไม่ถูก overwrite, production deploy ระบุ digest เดียวกับ UAT, unsigned/blocked-vulnerability image ไม่ถูก deploy ตาม policy ที่เปิดใช้, simultaneous production deployment ถูก serialize, failed health check ทำ rollback ไป known-good version ได้เมื่อ application/data model อนุญาต, และทุก deployment trace กลับ Git commit/approver/digest ได้. Harbor มี primitives สำหรับ immutability, vulnerability deployment security และ content trust ส่วน GitHub/Jenkins มี primitives สำหรับ required CI/approval orchestration ที่รองรับ criteria เหล่านี้. citeturn936444search5turn489285search2turn489285search4turn859366search0

## ข้อจำกัด ข้อมูลที่ยังต้องยืนยัน และ recommendation สุดท้าย

ก่อนนำ architecture นี้ไปใช้จริงยังต้องยืนยัน `PORTAINER_VERSION_EDITION`, `JENKINS_VERSION`, `HARBOR_VERSION`, Docker Engine/Compose versions, Docker Standalone หรือ Swarm ต่อ environment, application type, database migration model, number of hosts, network zones/firewall, ingress/load balancer, availability target, RPO/RTO, release frequency, vulnerability thresholds, approval roles, identity provider และวิธีเก็บ signing keys. ตาม `AGENTS.md` ค่าองค์กรที่ยังไม่อนุมัติควรระบุเป็น `TBD` แทนการสมมติ. fileciteturn1file0

หาก production เป็น single Docker host และ downtime จาก host failure ยอมรับได้ การเริ่มด้วย Docker Standalone + Compose + Portainer เป็นทางเลือกที่ง่ายที่สุดและสอดคล้อง baseline. หากต้องการ multi-node scheduling, rolling update, node failure tolerance และ service-level rollback ควรพิจารณา Docker Swarm ผ่าน ADR ก่อนเปลี่ยน runtime architecture. Docker ระบุ Compose เหมาะกับ single-server deployment และ Swarm/Compose deploy specification มี rolling update/rollback semantics เพิ่มเติม. citeturn748052search5turn748052search6

สำหรับ Portainer edition ถ้าใช้ **CE** ให้เลือก **Jenkins → Portainer API** เป็น deployment path หลัก เพราะไม่ต้องพึ่ง stack webhook ซึ่งเป็น BE-only. ถ้าใช้ **BE** สามารถใช้ webhook/GitOps automation เพิ่มได้ แต่ production ที่ต้องการ approval, digest verification, controlled rollback และ evidence trail ยังคงเหมาะกับ Jenkins-orchestrated Portainer API มากกว่า. citeturn139046search2turn473407search0

Reference architecture ที่แนะนำสุดท้ายคือ:

```text
                         ┌─────────────────────────────┐
                         │           GitHub            │
                         │ PR / Ruleset / Release Tag  │
                         └──────────────┬──────────────┘
                                        │ signed webhook
                                        ▼
                         ┌─────────────────────────────┐
                         │           Jenkins           │
                         │                             │
                         │ Test                        │
                         │ Quality Gate                │
                         │ Secret / Dependency Scan    │
                         │ Docker Build                │
                         │ SBOM + Provenance           │
                         │ Image Scan                  │
                         │ Push                        │
                         │ Sign / Verify               │
                         │ Approval                    │
                         │ Deploy / Verify / Rollback  │
                         └───────┬─────────┬───────────┘
                                 │         │
                          push   │         │ API
                                 ▼         ▼
                      ┌──────────────┐  ┌───────────────┐
                      │    Harbor    │  │   Portainer   │
                      │              │  │               │
                      │ Immutable    │  │ DEV / UAT /   │
                      │ Digest       │  │ PROD control  │
                      │ SBOM         │  └───────┬───────┘
                      │ Signature    │          │
                      │ Scan policy  │          ▼
                      └──────┬───────┘   ┌───────────────┐
                             │ pull      │ Docker Runtime │
                             └──────────>│ Standalone /  │
                                        │ Swarm         │
                                        └───────────────┘
```

การออกแบบนี้แยก responsibility ชัดเจน: **GitHub = source/review governance, Jenkins = CI/CD orchestration, Harbor = trusted artifact authority, Portainer = controlled runtime management, Docker = execution platform**. หลักสำคัญคือ build ครั้งเดียวแล้ว promote artifact เดิม, deploy ด้วย immutable digest, ไม่ให้ CI credential ของ untrusted PR, แยก Harbor push/pull identities, จำกัด Portainer API token ต่อ environment, บังคับ TLS, ทำ approval ก่อน production และออกแบบ rollback/health/audit ตั้งแต่ต้น. แนวทางดังกล่าวสอดคล้องกับ policy ใน `AGENTS.md` และใช้ capability ที่ตรวจสอบจาก official documentation โดยยังคงแยกส่วนที่ “ตรวจสอบ capability แล้ว” ออกจากสิ่งที่ “เสนอให้ใช้” อย่างชัดเจน. fileciteturn1file0 citeturn160073search0turn489285search6turn473407search0turn748052search4