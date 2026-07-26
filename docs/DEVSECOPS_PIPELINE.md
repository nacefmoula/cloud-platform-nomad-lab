# 🛡️ Enterprise DevSecOps CI/CD Pipeline Architecture

[![🛡️ Enterprise DevSecOps CI/CD Pipeline](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml)

## 📌 Executive Summary & Architectural Vision

This document details the production-grade DevSecOps pipeline powering the **Cloud Platform Nomad Lab**. Engineered according to **SLSA Level 3** (Supply-chain Levels for Software Artifacts) and **NIST SP 800-218 (SSDF)** standards, this pipeline bridges cloud-native CI automation with on-premises HashiCorp infrastructure deployment.

Unlike traditional pipelines that rely on unverified mutable container tags or public SSH exposure, this architecture enforces:
1. **Immutable Artifact Flow**: Every release candidate is built, scanned, signed, and deployed using exact Git commit SHA digests (`${{ github.sha }}`).
2. **Cryptographic Supply-Chain Verification**: Container images are signed with **Sigstore Cosign** and generated alongside **SPDX SBOM** compliance artifacts.
3. **Multi-Engine Shift-Left Security**: Concurrent scanning across Secrets (Gitleaks), SAST (CodeQL & Semgrep), IaC (Checkov), and SCA (Trivy).
4. **Hybrid Network Execution**: Public cloud runners handle isolated code validation; an internal **Self-Hosted Runner** executes zero-trust deployment playbooks within the private `192.168.10.0/24` subnet.
5. **Verified Self-Healing Rollback**: Automated live health probes trigger intelligent cluster state reverts and verify recovery before completing execution.

---

## 🏗️ End-to-End Pipeline Architecture Diagram

```mermaid
flowchart TD
    subgraph Phase1["Phase 1: Source & Spec Validation"]
        A[Git Push / PR] --> B[yamllint]
        A --> C[ShellCheck]
        A --> D[HashiCorp Nomad Spec Validate]
    end

    subgraph Phase2["Phase 2: App Quality & Testing Matrix"]
        D --> E[Lockfile npm ci]
        E --> F[TypeCheck: tsc --noEmit]
        E --> G[Unit Tests & Coverage Execution]
        E --> H[Enforceable npm audit critical]
    end

    subgraph Phase3["Phase 3: Multi-Engine Security Gates"]
        H --> I[Gitleaks Secret Scan]
        H --> J[Trivy Filesystem SCA]
        H --> K[Checkov IaC Security]
        H --> L[Semgrep SAST Engine]
        H --> M[GitHub CodeQL SAST]
    end

    subgraph Phase4["Phase 4: Container Supply Chain"]
        I & J & K & L & M --> N[Docker Buildx Build]
        N --> O[Push Private Registry 192.168.10.21:5000]
        O --> P[Trivy Image Vulnerability Gate]
        O --> Q[Sigstore Cosign Image Sign & Verify]
        O --> R[SPDX SBOM Generation & Upload]
    end

    subgraph Phase5["Phase 5-8: Self-Hosted Deploy & Verification"]
        Q & R --> S[Self-Hosted Runner Bastion 192.168.10.10]
        S --> T[Ansible Immutable SHA Tag Deploy]
        T --> U[Live HTTP Retry Health Probes]
        U -- Probes Pass --> V[Dynamic $GITHUB_STEP_SUMMARY Report]
        U -- Probes Fail --> W[Nomad Self-Healing Revert Engine]
        W --> X[Re-verify Cluster Recovery] --> V
    end
```

---

## 🔬 Detailed Technical Breakdown & DevSecOps Rationale

### 1. Phase 1: Source & Specification Validation
* **Controls**: `yamllint`, `shellcheck`, HashiCorp `nomad job validate`.
* **Technical Implementation**:
  * Yamllint validates workflow and playbook syntax against strict formatting standards.
  * ShellCheck analyzes bash deployment scripts (`scripts/*.sh`) for unquoted variables, subshell leaks, and POSIX compliance.
  * HashiCorp Nomad CLI (`nomad job validate`) parses HCL job specs for `backend`, `frontend`, `postgres`, `redis`, and `minio` prior to execution.
* **Why We Aimed For This**: **Fail-Fast Principle**. Syntax and specification errors are caught in seconds before allocating runner resources or attempting expensive container compilations.

---

### 2. Phase 2: Application Quality & Testing Matrix
* **Controls**: Strict `npm ci` with `package-lock.json` caching, `tsc --noEmit`, Jest unit testing, `npm audit --audit-level=critical`.
* **Technical Implementation**:
  * Dependency trees are strictly pinned using `package-lock.json` lockfile integrity hashes.
  * `npm audit` is configured to block pipeline execution if **CRITICAL** dependency vulnerabilities are present.
  * Type safety is verified via TypeScript AST parsing (`npm run typecheck`).
* **Why We Aimed For This**: **Deterministic Reproducibility**. Eliminates silent dependency drift caused by unpinned transitive modules and prevents broken code from entering security scanning phases.

---

### 3. Phase 3: Enforceable Security Gates (Multi-Engine SAST, SCA & IaC)
* **Controls**: Gitleaks, Trivy FS, Checkov, Semgrep, GitHub CodeQL.
* **Technical Implementation**:
  * **Gitleaks**: Scans deep commit history (`fetch-depth: 0`) for leaked API keys, tokens, or certificates.
  * **Trivy FS**: Analyzes filesystem dependencies against Aqua Security vulnerability databases (blocks on `CRITICAL`).
  * **Checkov**: Validates Ansible playbooks and Nomad HCL configurations against CIS Benchmarks and SLSA rules.
  * **Semgrep**: Runs static application security testing using standard security rulesets (`p/ci`), preventing shell injection vulnerabilities.
  * **GitHub CodeQL**: Performs semantic control-flow and data-flow analysis on JavaScript/TypeScript application code.
* **Why We Aimed For This**: **Defense-in-Depth**. Single scanners have inherent blind spots. Combining secret detection, AST code analysis, dependency auditing, and IaC policy enforcement eliminates security gaps across all repository layers.

---

### 4. Phase 4: Container Supply Chain Security & Immutable Artifact Flow
* **Controls**: Docker Buildx, Private Registry (`192.168.10.21:5000`), Sigstore Cosign, Trivy Image, SPDX SBOM.
* **Technical Implementation**:
  * Images are compiled and tagged using the exact Git commit digest (`192.168.10.21:5000/${service}:${github.sha}`).
  * Images are pushed directly to the internal private container registry (`192.168.10.21:5000`).
  * Sigstore Cosign signs the container image digest (`cosign sign`) and verifies signature authenticity (`cosign verify`) before deployment.
  * Generates standard SPDX JSON Software Bill of Materials (SBOM) artifacts (`actions/upload-artifact`).
* **Why We Aimed For This**: **Immutable Delivery Guarantee**. The pipeline guarantees that the exact container binary that was scanned and verified is the exact container binary deployed to production. Public un-namespaced tags are forbidden to prevent Docker Hub scope failures and supply chain substitution attacks.

---

### 5. Phase 5 & 6: Immutable Infrastructure Deployment & Live Health Probes
* **Controls**: Self-Hosted GitHub Actions Runner, Ansible Automation, HTTP Retry Probes.
* **Technical Implementation**:
  * Executes directly on a **Self-Hosted Runner** installed on the Management Bastion (`192.168.10.10`) inside the private network (`192.168.10.0/24`).
  * Triggers Ansible playbooks with the exact commit SHA parameter (`ansible-playbook playbooks/deploy_applications.yml -e 'image_tag=${github.sha}'`).
  * Probes cluster endpoints (`/api/health`, Nomad `:4646`, Consul `:8500`, Vault `:8200`, Traefik `:8080/ping`) using exponential retry loops (`curl --retry 10 --retry-delay 3`).
* **Why We Aimed For This**:
  * **Zero Public Exposure**: Private cluster ports are never exposed to public internet runners.
  * **Resilient Verification**: Retries allow Next.js/NestJS containers ~30 seconds to boot up and register in Traefik's routing table, eliminating false-positive deployment failures.

---

### 6. Phase 7: Verified Self-Healing Rollback System
* **Controls**: Nomad Job Revert Engine (`nomad job revert`), Allocation Status Probes, Health Re-Verification.
* **Technical Implementation**:
  * If post-deployment HTTP probes fail, the workflow triggers an automatic rollback:
    ```bash
    nomad job revert backend-api 1
    nomad job revert frontend-ui 1
    ```
  * The pipeline pauses, waits for allocations to reach `running` state (`nomad status`), and re-executes health probes to confirm complete cluster recovery.
* **Why We Aimed For This**: **Autonomous Resilience**. Prevents degraded or broken releases from persisting in production and ensures the infrastructure automatically recovers to its last known good state.

---

### 7. Phase 8: Dynamic DevSecOps Audit Reporting
* **Controls**: GitHub Step Summary (`$GITHUB_STEP_SUMMARY`).
* **Technical Implementation**:
  * Dynamically queries step outcomes (`${{ steps.deploy_step.outcome }}`, `${{ steps.verify_step.outcome }}`) and renders an auditable markdown matrix inside the GitHub Actions UI.
* **Why We Aimed For This**: **Compliance Visibility**. Provides engineering leadership and security auditors with transparent, real-time proof of security enforcement for every commit.

---

## 📊 Summary Control Matrix

| Pipeline Phase | Security / Quality Control | Target Engine | Enforcement Policy |
| :--- | :--- | :--- | :--- |
| **Phase 1** | Source & Spec Validation | Yamllint, ShellCheck, Nomad CLI | Block on Syntax Error |
| **Phase 2** | Application Quality | `npm ci`, Typecheck, Tests, `npm audit` | Block on Critical Vulnerability |
| **Phase 3** | Security Scans | CodeQL, Gitleaks, Trivy FS, Checkov, Semgrep | Block on SAST / IaC / Secret Finding |
| **Phase 4** | Container Supply Chain | Docker Buildx, Cosign, SPDX SBOM | Block on Unsigned / Vulnerable Image |
| **Phase 5** | Immutable Deployment | Ansible & Self-Hosted Runner | Deploy Commit SHA Image Digest |
| **Phase 6** | End-to-End Health Probes | HTTP Retry Probes | Assert 200 OK Across All Services |
| **Phase 7** | Self-Healing Rollback | Nomad Revert Engine | Automatic State Recovery & Re-probe |
| **Phase 8** | Compliance Audit | Dynamic `$GITHUB_STEP_SUMMARY` | Auditable Execution Summary |

---

## 🚀 Quick Execution Guide

```bash
# Trigger pipeline manually via GitHub CLI
gh workflow run devsecops-pipeline.yml --ref main

# Inspect active runner status on Management Bastion
sudo systemctl status actions.runner.*

# Verify live production endpoints after pipeline deployment
curl -sSf http://192.168.10.30/
curl -sSf http://192.168.10.30/api/health
```
