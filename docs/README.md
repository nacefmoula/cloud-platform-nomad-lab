# 📚 Cloud Platform Project Documentation

Welcome to the documentation suite for the **Cloud Platform Nomad Lab** project.

## 📖 Primary Documentation Files

* **[Production Architecture & Engineering Report (`PRODUCTION_ARCHITECTURE_REPORT.md`)](file:///data/cloud-platform/docs/PRODUCTION_ARCHITECTURE_REPORT.md)**  
  *Detailed, senior-engineer production report covering architectural vision, network topology, HashiCorp Nomad/Consul/Vault control plane, stateful datastores, enterprise observability stack, NestJS/Next.js microservices layer, zero-touch automation, security audit, and jury access matrix.*

* **[Project Handover Summary (`PROJECT_STATE_HANDOVER.md`)](file:///data/cloud-platform/docs/PROJECT_STATE_HANDOVER.md)**  
  *Executive state handover log summarizing infrastructure status, credentials, and verification commands.*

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
