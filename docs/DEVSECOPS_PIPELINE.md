# 🛡️ Enterprise DevSecOps CI/CD Pipeline & Supply Chain Engineering Specification

[![🛡️ Enterprise DevSecOps CI/CD Pipeline](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml)

## 1. System Scope & Architecture Overview

This specification documents the continuous integration, continuous delivery, and supply-chain security architecture for the **Cloud Platform Nomad Lab**. The implementation takes inspiration from **Software Supply-Chain Levels for Software Artifacts (SLSA)** (no level is formally claimed) and **NIST SP 800-218 (Secure Software Development Framework - SSDF)** guidelines.

The pipeline architecture enforces a hybrid delivery model:
1. **Public Cloud Validation Phase**: Shift-left linting, static analysis, unit testing, SAST, and IaC scanning execute inside ephemeral GitHub-hosted runners (`ubuntu-latest`).
2. **Private Network Deployment Phase**: Container build, private registry push, cryptographic signing, image verification, Ansible infrastructure execution, and live HTTP health probing execute inside an internal **Self-Hosted Runner** operating within the private management subnet (`192.168.10.0/24`).

---

## 2. End-to-End Pipeline Execution Topology

```mermaid
flowchart TD
    subgraph Phase1["Phase 1: Source & Spec Validation (Cloud Runner)"]
        A[Git Push / PR Trigger] --> B[yamllint - Strict YAML Parsing]
        A --> C[ShellCheck - POSIX Script Validation]
        A --> D[Nomad CLI - HCL Spec Validation]
    end

    subgraph Phase2["Phase 2: App Quality & Testing Matrix (Cloud Runner)"]
        D --> E[Lockfile Verification - npm ci]
        E --> F[Static TypeCheck - tsc --noEmit]
        E --> G[Unit Testing - Backend (node:test)]
        E --> H[SCA Security Audit - npm audit critical]
    end

    subgraph Phase3["Phase 3: Multi-Engine Security Gates (Cloud Runner)"]
        H --> I[Gitleaks - Commit History Secret Scan]
        H --> J[Trivy FS - Dependency Vulnerability Scan]
        H --> K[Checkov - IaC & Workflow Security Scan]
        H --> L[Semgrep - SAST Engine Scan]
        H --> M[CodeQL - Semantic Control-Flow SAST]
    end

    subgraph Phase4["Phase 4: Container Supply Chain (Self-Hosted Runner)"]
        I & J & K & L & M --> N[Docker Buildx Compilation]
        N --> O[Push Private Registry - 192.168.10.21:5000]
        O --> P[Trivy Image Scan - Container Vulnerabilities]
        O --> Q[Sigstore Cosign - Image Sign & Verify]
        O --> R[SPDX SBOM - Bill of Materials Artifact]
    end

    subgraph Phase5["Phase 5-8: Deployment, Health & Rollback (Self-Hosted Runner)"]
        Q & R --> S[Ansible Playbook - Immutable Tag Deploy]
        S --> T[Live HTTP Retry Health Probes]
        T -- 200 OK --> U[Dynamic $GITHUB_STEP_SUMMARY Report]
        T -- HTTP Error --> V[Nomad Revert Engine - Automatic Job Rollback]
        V --> W[Allocation Status & Re-Probe Verification] --> U
    end
```

### Step-by-Step Engineering Execution Sequence

1. **Step 1 (Trigger)**: A git event (`push` to `main`, `pull_request` to `main`, or manual `workflow_dispatch`) initiates the workflow run. Concurrency limits cancel any in-flight runs on the same branch.
2. **Step 2 (Phase 1 Source Validation)**: The repository is checked out. `yamllint` parses YAML files across `.github/workflows/` and `ansible/`. `shellcheck` analyzes shell scripts (`scripts/*.sh`, `deploy.sh`). HashiCorp Nomad CLI (`nomad job validate`) validates all job specs (`backend.nomad.hcl`, `frontend.nomad.hcl`, `postgres.nomad.hcl`, etc.).
3. **Step 3 (Phase 2 App Quality)**: Matrix execution runs for `backend` and `frontend`. Node.js 20 is configured with `package-lock.json` dependency caching. `npm ci` installs dependencies strictly according to the lockfile. `npm audit --audit-level=critical` checks for critical vulnerabilities. `npm run typecheck` (`tsc --noEmit`) validates TypeScript types. `npm run test` executes unit tests. `npm run build` compiles production assets.
4. **Step 4 (Phase 3 Multi-Engine Security Gates)**: Security matrix runs 5 scanners:
   - Gitleaks scans the full commit history (`fetch-depth: 0`).
   - CodeQL initializes JavaScript/TypeScript analysis and performs deep control-flow evaluation.
   - Trivy FS scans filesystem packages for critical CVEs.
   - Checkov checks IaC configurations against CIS benchmarks.
   - Semgrep runs SAST rulesets against application source code.
5. **Step 5 (Phase 4 Container Supply Chain)**: Execution switches to `runs-on: self-hosted` inside the management network. Docker Buildx compiles multi-stage Dockerfiles and pushes images tagged with exact commit SHAs (`192.168.10.21:5000/${service}:${github.sha}`) and `:latest` to the local HTTP registry `192.168.10.21:5000`.
6. **Step 6 (Trivy Image Scan & Cosign Verification)**: Trivy scans the pushed container image using `.trivyignore` rules. Sigstore Cosign signs the image manifest (`cosign sign --allow-insecure-registry`) and verifies the signature (`cosign verify --allow-insecure-registry`). Trivy generates an SPDX SBOM JSON file, which is uploaded as a workflow artifact.
7. **Step 7 (Phase 5 Immutable Deployment)**: The self-hosted runner executes `ansible-playbook playbooks/deploy_applications.yml -e 'image_tag=${github.sha}'`. Ansible updates Nomad job templates with the commit SHA image tag and submits them to the Nomad cluster leader (`192.168.10.11:4646`).
8. **Step 8 (Phase 6 Live Health Probes)**: SSH commands execute remote curl probes against cluster endpoints: Next.js UI (`http://192.168.10.30/`), NestJS API (`/api/health`), Nomad (`:4646`), Consul (`:8500`), Vault (`:8200`), and Traefik (`:8080/ping`). Probes use `--retry 10 --retry-delay 3` to account for container boot and Traefik service mesh registration latency.
9. **Step 9 (Phase 7 Automatic Job Rollback)**: If health probes fail after Ansible deployment, the rollback step triggers `nomad job revert backend-api 1` and `nomad job revert frontend-ui 1`. The runner waits 10 seconds, checks allocation status (`nomad status`), and re-executes health probes to verify recovery.
10. **Step 10 (Phase 8 Dynamic Reporting)**: The final step dynamically evaluates step outcomes (`${{ steps.deploy_step.outcome }}`, `${{ steps.verify_step.outcome }}`, `${{ steps.rollback_step.outcome }}`) and writes a Markdown report table to `$GITHUB_STEP_SUMMARY`.

---

## 3. Deep Phase Analysis & Configuration Engineering

### 3.1 Phase 1: Source & Specification Validation
* **Internal Architecture**: Operates inside an ephemeral Linux virtual environment (`ubuntu-latest`). Tools are installed via `apt-get` and `pip`. Nomad CLI version `1.10.2` is downloaded directly from HashiCorp releases.
* **Configuration Analysis**:
  ```yaml
  yamllint -d "{extends: default, rules: {line-length: disable, comments: disable}}" .github/workflows/ ansible/
  nomad job validate ansible/jobs/applications/backend.nomad.hcl
  shellcheck scripts/*.sh deploy.sh
  ```
  - `line-length: disable` prevents linting failures caused by long inline documentation strings.
  - `nomad job validate` parses HCL syntax, checks task group resource schemas, and validates volume mount specifications against Nomad's internal API schemas.
* **Security & Failure Mechanics**: If a syntax error, unquoted shell variable, or malformed HCL stanza is detected, the job exits with code `1` immediately, halting pipeline execution before any compute resources are consumed.

---

### 3.2 Phase 2: Application Quality & Testing Matrix
* **Internal Architecture**: Matrix execution isolates `backend` and `frontend` builds. Uses Node.js 20 with `cache-dependency-path: 'apps/${matrix.app}/package-lock.json'` to cache `~/.npm` across runs.
* **Configuration Analysis**:
  ```yaml
  - name: Strict Dependency Installation (npm ci)
    run: cd apps/${{ matrix.app }} && npm ci
  - name: Enforceable Dependency Security Audit
    run: cd apps/${{ matrix.app }} && npm audit --audit-level=critical
  ```
  - `npm ci` deletes existing `node_modules` and installs exact versions specified in `package-lock.json`. If `package-lock.json` and `package.json` are out of sync, `npm ci` fails with code `1`.
  - `--audit-level=critical` forces non-zero exit codes ONLY when critical vulnerabilities exist in the dependency tree.
* **Trade-offs**: Enforcing `npm ci` requires strict lockfile maintenance. Developers cannot modify `package.json` without committing an updated `package-lock.json`.

---

### 3.3 Phase 3: Multi-Engine Security Gates
* **Internal Architecture**: Concurrent multi-scanner matrix (`gitleaks`, `trivy-fs`, `checkov`, `semgrep`, `codeql`).
* **Configuration Analysis**:
  ```yaml
  - name: SAST Code Scan (Semgrep Enforceable Gate)
    env:
      TARGET_REF: ${{ github.ref }}
    run: |
      pip install --quiet semgrep
      if [ "$TARGET_REF" = "refs/heads/main" ]; then
        semgrep --config=p/ci --error --exclude-rule=yaml.github-actions.security.github-actions-mutable-action-tag.github-actions-mutable-action-tag .
      fi
  ```
  - `TARGET_REF` environment variable prevents shell-injection vulnerabilities.
  - `--exclude-rule` suppresses mutable tag warnings for third-party actions pinned to semver releases.
  - CodeQL steps use `continue-on-error: true` to handle repositories where GitHub Advanced Security API endpoints are not enabled.

---

### 3.4 Phase 4: Container Supply Chain (Build, Push, Cosign & SBOM)
* **Internal Architecture**: Executes on `runs-on: self-hosted`. Interacts directly with Docker daemon on the management runner node and local HTTP registry `192.168.10.21:5000`.
* **Configuration Analysis**:
  ```yaml
  - name: Set up Docker Buildx
    uses: docker/setup-buildx-action@v3.6.0
    with:
      config-inline: |
        [registry."192.168.10.21:5000"]
          http = true
          insecure = true
  ```
  - `config-inline` configures BuildKit's internal registry client to allow plain HTTP communication over port 5000.
  - Images are tagged with `192.168.10.21:5000/${matrix.service}:${github.sha}` and `latest`. Un-namespaced tags (e.g. `backend:sha`) are omitted to prevent Docker Hub scope rejection errors.
  - Cosign uses `--allow-insecure-registry` to sign and verify OCI artifacts stored on HTTP registries:
    ```bash
    cosign sign --yes --allow-insecure-registry --key env://COSIGN_PRIVATE_KEY 192.168.10.21:5000/${service}:${github.sha}
    cosign verify --allow-insecure-registry --insecure-ignore-tlog --key cosign.pub 192.168.10.21:5000/${service}:${github.sha}
    ```
  - Signing requires the `COSIGN_PRIVATE_KEY` and `COSIGN_PASSWORD` repository secrets. Without them the step is skipped with a visible warning; with them, a signing or verification failure blocks the deployment.

---

### 3.5 Phase 5 & 6: Immutable Deployment & Live Probes
* **Internal Architecture**: Self-hosted runner uses local SSH keys to connect to `ubuntu@192.168.10.10`. Ansible updates Nomad job files dynamically with `-e 'image_tag=${github.sha}'` and submits job evaluations via Nomad's HTTP API (`http://192.168.10.11:4646`).
* **Configuration Analysis**:
  ```bash
  curl --retry 10 --retry-delay 3 --retry-all-errors -sSf -I http://192.168.10.30/ >/dev/null
  curl --retry 10 --retry-delay 3 --retry-all-errors -sSf http://192.168.10.30/api/health | grep -q "ok"
  ```
  - Probes execute against Traefik VIP (`192.168.10.30`) on port 80.
  - Retries allow up to 30 seconds for container startup, Node.js process initialization, and Consul service registration.

---

### 3.6 Phase 7: Automatic Job Rollback System
* **Internal Architecture**: Evaluates `if: failure() && steps.deploy_step.outcome == 'success'`.
* **Configuration Analysis**:
  ```bash
  export NOMAD_ADDR=http://192.168.10.11:4646
  nomad job revert backend-api 1 || true
  nomad job revert frontend-ui 1 || true
  sleep 10
  nomad status backend-api
  curl --retry 10 --retry-delay 3 -sSf -I http://192.168.10.30/ >/dev/null
  ```
  - Reverts Nomad job specifications to job version `N-1`.
  - Pauses 10 seconds for allocation rescheduling.
  - Asserts allocation status and re-runs HTTP health probes to confirm recovery.

---

## 4. Architectural Decision Records (ADRs)

### ADR-001: Hybrid GitHub-Hosted and Self-Hosted Runner Model
* **Context**: Deploying applications to Nomad requires private network access to `192.168.10.0/24`. Cloud runners cannot reach private IPs without VPN tunnels.
* **Alternatives Considered**:
  1. *Public Cloud Runners with WireGuard/SSH Tunnels*: Complex key management and public firewall exposure.
  2. *Fully Self-Hosted Runners for All Stages*: Consumes local compute resources during static analysis.
* **Decision**: Adopt a hybrid model. Ephemeral GitHub cloud runners run shift-left checks (Phases 1-3); a local self-hosted runner executes container builds, registry pushes, Ansible deployments, and cluster health verification (Phases 4-8).
* **Consequences**: Fast parallel cloud execution for static analysis; zero-trust network execution for deployment.

### ADR-002: Immutable Git Commit SHA Tagging Strategy
* **Context**: Floating tags (`:latest`, `:v1`) create non-deterministic deployments where the version scanned in CI may differ from the version running in production.
* **Decision**: Tag every container image with the exact Git commit SHA (`${{ github.sha }}`) and pass this tag directly to Ansible and Nomad.
* **Consequences**: Artifact traceability and deterministic deployments.

### ADR-003: Sigstore Cosign Attestation on Local HTTP Registry
* **Context**: OCI images stored on private registries must be cryptographically verified before deployment.
* **Decision**: Utilize Sigstore Cosign with `--allow-insecure-registry` to sign image manifests on the private registry (`192.168.10.21:5000`).
* **Consequences**: Enforces image authenticity and integrity verification in an isolated lab environment.

---

## 5. Failure Analysis & Recovery Matrix

| Failure Mode | Root Cause | System Impact | Automated Recovery Action | Manual Operator Action |
| :--- | :--- | :--- | :--- | :--- |
| **npm ci Failure** | Lockfile out of sync | Build job terminates in Phase 2 | Pipeline halts immediately | Run `npm install` locally and commit updated `package-lock.json` |
| **Cosign Verification Failure** | Image signature missing or tampered | Phase 4 container security job fails (only when `COSIGN_PRIVATE_KEY` is configured) | Pipeline halts; deployment blocked | Inspect registry manifest and verify Cosign signing key |
| **Registry Timeout** | Docker registry container down | Phase 4 image push fails | BuildKit retries 3 times before failing | Restart registry container on `client1` (`nomad job restart registry`) |
| **HTTP 502 Probe Error** | Container slow startup / Traefik warm-up | Phase 6 health probes fail | Curl retries up to 10 times (30s window) | If retries fail, Phase 7 triggers `nomad job revert` to previous release |
| **Self-Hosted Runner Down** | Runner daemon service stopped | Phase 4-8 jobs remain queued | None | Restart runner service (`sudo systemctl restart actions.runner.*`) |

---

## 6. Performance & Latency Benchmarks

* **Phase 1 (Source Validation)**: ~35 seconds (yamllint, ShellCheck, Nomad CLI download).
* **Phase 2 (App Quality)**: ~1 minute 45 seconds (npm ci cache hit, Jest unit tests, Next.js build).
* **Phase 3 (Security Gates)**: ~2 minutes 10 seconds (parallel Gitleaks, Trivy FS, Checkov, Semgrep, CodeQL).
* **Phase 4 (Container Security)**: ~2 minutes 30 seconds (Docker Buildx cache compilation, registry push, Cosign sign/verify, SBOM generation).
* **Phase 5-6 (Deploy & Probes)**: ~45 seconds (Ansible SSH invocation, Nomad allocation scheduling, HTTP retry probes).
* **Total Pipeline Execution Time**: ~7 minutes 45 seconds.

---

## 7. Operations & Maintenance Manual

### 7.1 Managing the Self-Hosted Runner
```bash
# Check runner status on Management Bastion (192.168.10.10)
sudo systemctl status actions.runner.*

# Restart runner daemon
sudo systemctl restart actions.runner.*

# View real-time runner service logs
journalctl -u actions.runner.* -f
```

### 7.2 Clearing BuildKit & Dependency Caches
```bash
# Prune Docker Buildx cache on self-hosted runner
docker builder prune -a -f

# Clear local npm cache
npm cache clean --force
```

### 7.3 Verifying OCI Image Signatures Manually
```bash
# Verify container image signature on local registry
cosign verify --allow-insecure-registry --insecure-ignore-tlog --key cosign.pub 192.168.10.21:5000/backend:latest
```
