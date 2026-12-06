# AGENTS.md — CI/CD Pipeline Platform Governance (Foundational Tier)

> **Project:** `ci-cd-pipline-platform`  
> **Tier:** Foundational (Level 1 — Basic CI/CD Loop)  
> **Pipeline Flow:** `GitHub SCM` -> `Jenkins CI/CD` -> `Harbor Registry` -> `Portainer CE (Docker)`  
> **Status:** Active Baseline  

---

## 1. Foundational Core Principles

1. **Git as the Single Source of Truth:** Application code, `Dockerfile`, `docker-compose.yml`, `Jenkinsfile`, and CI helper scripts must be version-controlled in Git.
2. **Build Once, Promote by Immutable Reference:** Jenkins builds the container image once and tags it with `<version>-<build_num>-<git_sha>` (plus `@sha256:<digest>` when resolved). Production deployments MUST NOT rely on `:latest` alone.
3. **No SonarQube Container at Foundational Tier:** SonarQube Server, `sonarqube-db`, and `sonarsource/sonar-scanner-cli` are intentionally excluded to keep infrastructure lightweight. Native **Lint + Unit Tests** act as the baseline Quality Gate. (An extension point is preserved between Build/Test and Push for future Enterprise upgrade.)
4. **Optional Security Scanning:** Container vulnerability scanning via Trivy is controlled by the Jenkins boolean parameter `ENABLE_TRIVY_SCAN` (default `false`) and/or Harbor's built-in scan-on-push policy.
5. **Portainer CE via HTTP API (No Bypass):** Because Portainer Community Edition (CE) does not include Business Edition (BE) Stack Webhooks, Jenkins orchestrates deployments via the **Portainer HTTP API** (`PUT /api/stacks/{id}?endpointId={endpointId}`) using a scoped non-admin API key. Manual container edits in Production without Git/CI traceability are prohibited.
6. **No Real Secrets in Git:** Never commit passwords, tokens, private keys, or API keys. Use Jenkins Credentials, Harbor robot accounts, and `.env` / `stack.env` outside Git.
7. **Health Verification & Automated Rollback:** Every deployed service must expose `/health` returning HTTP `2xx`. If post-deploy verification fails, the pipeline fails immediately and triggers rollback to the previous `IMAGE_REF` when `ENABLE_AUTO_ROLLBACK` is enabled.
8. **Multi-Stage Hardened Containers:** Dockerfiles must separate build dependencies from minimal runtime images and execute as an unprivileged user (non-root).
9. **Mark Unknowns as `TBD`:** Never fabricate production capacities, compliance certifications, SLA targets, or organization-specific endpoints. Leave unverified values explicitly marked `TBD`.

---

## 2. Branching & Deployment Policy

```text
feature/*  --(PR)-->  develop   --(Auto Deploy)-->   DEV  (Portainer CE Stack)
main       --(PR)-->  approval  --(Manual Gate)-->  PROD (Portainer CE Stack)
```

- **DEV:** Auto-deploys on `develop` (or manual run with `DEPLOY_ENV=DEV`) after Lint, Unit Tests, and Build pass.
- **PROD:** Requires explicit `input` manual approval on `main`/`master` (or `DEPLOY_ENV=PROD`), deploys the exact Harbor tag/digest, and verifies `/health`.

---

## 3. Technical Standards for Contributors & AI Agents

1. **Jenkinsfile Encoding:** All `Jenkinsfile*` files MUST be saved as **UTF-8 without BOM** (BOM bytes `0xEF 0xBB 0xBF` break Jenkins Groovy compilation).
2. **Dynamic Environment Variables:** Do NOT pre-declare `GIT_COMMIT_SHORT`, `TARGET_BRANCH`, `RELEASE_TAG`, `FULL_IMAGE_NAME`, or `DEPLOY_IMAGE_REF` inside `environment {}`; assign them dynamically inside `script {}`.
3. **Workspace Cleanup:** Use native `deleteDir()` in `post { always {} }` instead of `cleanWs()`.
4. **Shell Scripts:** All `.sh` scripts in `ci/` and `platform/` MUST use **LF (`\n`) line endings** and handle secrets via environment variables, never CLI arguments where avoidable or echoed output.
5. **Docker Networks:** Services connect only to the two foundational networks: `management-net` (Jenkins, Harbor integration, Portainer CE) and `app-net` (deployed workloads).
6. **Strict Repository Separation:** Changes in `ci-cd-pipline-platform` must remain self-contained and never weaken governance in `Enterprise-DevOps-Platform`.
