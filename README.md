# Cloud Platform Nomad Lab

A private cloud on seven virtual machines, created from code and without any cloud provider. Terraform creates the machines, Ansible configures them, and Nomad runs the applications.

It is a lab: everything runs on one computer, on a private network. The goal was to build each layer of a platform myself, and to see how it behaves when a part of it fails.

You can switch off a machine in a simplified model of this cluster on [my site](https://nacefmoula.github.io/#nomad-lab).

## Architecture

```mermaid
flowchart LR
  user([Browser]) --> edge
  subgraph control["Control: three machines, two must agree"]
    node1 & node2 & node3
  end
  subgraph work["Work: two machines"]
    client1 & client2
  end
  edge["edge<br/>Traefik"] --> client1 & client2
  control -- "place the applications" --> work
  management["management<br/>Ansible"] -- configures --> control & work & edge
```

| Machines | Role | Memory |
|---|---|---|
| `node1`, `node2`, `node3` | Nomad, Consul and Vault servers | 2 GB each |
| `client1`, `client2` | Applications, databases, monitoring | 5 GB each |
| `edge` | Traefik, the only entry for visitors | 2 GB |
| `management` | Runs Ansible | 2 GB |

## What runs on it

- **Applications**: a NestJS API and a Next.js website, two copies of the API.
- **Data**: PostgreSQL, Redis, and MinIO for files.
- **Monitoring**: Prometheus and Grafana for metrics, Loki and Vector for logs.
- **Images**: a private Docker registry.

## Choices worth a look

- **Applications ask Vault for their passwords.** Nomad proves who a service is, and Vault gives it its database password at start.
- **Services find each other.** They register in Consul, and Traefik follows without a restart.
- **A bad version goes back by itself.** Nomad checks the health of a new version and returns to the last good one if it fails.
- **A backup survives the cluster.** `scripts/backup-db.sh` copies the database to MinIO and to the host computer, and a deployment restores the last copy.

## Run it

You need a Linux computer with KVM and libvirt, Terraform, and about 20 GB of free memory. The scripts expect the project in `/data/cloud-platform`.

```bash
git clone https://github.com/nacefmoula/cloud-platform-nomad-lab.git /data/cloud-platform
cd /data/cloud-platform
./deploy.sh      # machines, cluster, databases, applications, then checks
./destroy.sh     # removes everything
```

The variables of `terraform/variables.tf` (image, SSH key, networks) must be set first. The website then answers on `http://192.168.10.30`.

## Folders

| Folder | Content |
|---|---|
| `terraform`, `cloud-init`, `libvirt` | The machines and their networks |
| `ansible/roles`, `ansible/playbooks` | The setup of each machine |
| `ansible/jobs` | The Nomad jobs: infrastructure and applications |
| `apps` | The API and the website |
| `scripts` | Deployment, checks, backup and restore |
| `docs` | [Architecture](docs/PRODUCTION_ARCHITECTURE_REPORT.md), [pipeline](docs/DEVSECOPS_PIPELINE.md), [operations guide](docs/OPERATIONAL_RUNBOOK.md) |

## Limits

- One computer carries all the machines: if it stops, everything stops.
- PostgreSQL has one copy, tied to one machine. It does not move when that machine fails; it is restored from a backup.
- Traffic inside the lab is not encrypted.
- The pipeline signs the images, but a missing signature does not block a release yet.
- The first passwords of the lab are written in the repository. They only serve on this private network; a real platform would generate them.
