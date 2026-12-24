# 📚 Cloud Platform Project Documentation

[![🛡️ Enterprise DevSecOps CI/CD Pipeline](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml/badge.svg)](https://github.com/nacefmoula/cloud-platform-nomad-lab/actions/workflows/devsecops-pipeline.yml)

Welcome to the documentation suite for the **Cloud Platform Nomad Lab** project.

## 📖 Primary Documentation Files

* **[🛡️ DevSecOps CI/CD Pipeline Architecture (`DEVSECOPS_PIPELINE.md`)](DEVSECOPS_PIPELINE.md)**  
  *Technical DevSecOps Lead Architect documentation detailing supply chain security, optional Sigstore Cosign image signing, CodeQL/Semgrep SAST, self-hosted runner execution, immutable image SHA deployment, live health probes, and verified self-healing rollback.*

* **[Production Architecture & Engineering Report (`PRODUCTION_ARCHITECTURE_REPORT.md`)](PRODUCTION_ARCHITECTURE_REPORT.md)**  
  *Detailed, senior-engineer production report covering architectural vision, network topology, HashiCorp Nomad/Consul/Vault control plane, stateful datastores, enterprise observability stack, NestJS/Next.js microservices layer, zero-touch automation, security audit, and jury access matrix.*

* **[Operational Runbook (`OPERATIONAL_RUNBOOK.md`)](OPERATIONAL_RUNBOOK.md)**  
  *Operational procedures for cluster bootstrapping, backup/restore verification, Vault unsealing, and disaster recovery.*

---

## ⚡ Quick Start Command Reference

```bash
# 1. Deploy Entire Infrastructure & Applications (Zero-Touch)
./scripts/deploy-platform.sh

# 2. Deploy Microservices Applications
./scripts/deploy-apps.sh

# 3. Teardown Environment
./scripts/destroy-platform.sh
```
