# 🚀 Cloud Platform Nomad Lab

[![🛡️ Enterprise DevSecOps CI/CD Pipeline](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml)

Production-grade, enterprise microservices platform built on HashiCorp Nomad, Consul, Vault, Terraform, Ansible, Traefik, and Next.js / NestJS microservices.

---

## 📚 Technical Documentation Suite

* **[🛡️ DevSecOps CI/CD Pipeline Architecture (`docs/DEVSECOPS_PIPELINE.md`)](file:///data/cloud-platform/docs/DEVSECOPS_PIPELINE.md)**  
  *Comprehensive DevSecOps architecture report detailing SLSA Level 3 supply chain security, Sigstore Cosign image signing, CodeQL/Semgrep SAST gates, self-hosted runner network execution, immutable image SHA deployment, live health probes, and self-healing rollback.*

* **[🏗️ Production Architecture & Engineering Report (`docs/PRODUCTION_ARCHITECTURE_REPORT.md`)](file:///data/cloud-platform/docs/PRODUCTION_ARCHITECTURE_REPORT.md)**  
  *Full technical architecture report covering HashiCorp control plane topology, network segmentation (`192.168.10.0/24`), stateful datastores (PostgreSQL, Redis, MinIO), and Prometheus/Grafana observability.*

* **[📖 Operational Runbook (`docs/OPERATIONAL_RUNBOOK.md`)](file:///data/cloud-platform/docs/OPERATIONAL_RUNBOOK.md)**  
  *Operational procedures for cluster bootstrapping, backup/restore verification, Vault unsealing, and disaster recovery.*

---

## ⚡ Quick Start Command Reference

```bash
# 1. Zero-Touch Infrastructure & Application Deployment
./scripts/deploy-platform.sh

# 2. Deploy Microservices Applications
./scripts/deploy-apps.sh

# 3. Teardown Lab Environment
./scripts/destroy-platform.sh
```

---

## 🔒 Security & Compliance Controls

* **Supply Chain Integrity**: Immutable container digest deployment tagged with exact Git commit SHAs (`${{ github.sha }}`).
* **Cryptographic Attestation**: Container images signed and verified via **Sigstore Cosign**.
* **Software Transparency**: SPDX Software Bill of Materials (SBOM) generated for every build.
* **Multi-Engine Scanning**: Integrated Gitleaks secret detection, Checkov IaC scanning, Semgrep & GitHub CodeQL SAST.
* **Autonomous Resilience**: Self-healing Nomad job rollback engine with post-rollback health verification.
