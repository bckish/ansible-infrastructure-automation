# Ansible Infrastructure Automation

An original, reusable Ansible baseline for configuring Linux application hosts. It installs
Nginx, writes a health endpoint, and applies a small hardened Nginx configuration. The project
is intentionally safe to explore locally: its example inventory uses placeholder hostnames and
does not contain credentials.

## What it demonstrates

- Inventory and group variables
- Idempotent role-based automation
- Package, service, template, and file management
- Check mode and syntax validation before a real deployment

## Prerequisites

- Ansible Core 2.14+
- SSH access to a Debian/Ubuntu target with a sudo-capable account

## Run locally

Copy and edit the example inventory; do not commit private IP addresses or keys.

```bash
cp inventory/hosts.example.ini inventory/hosts.ini
ansible-playbook --syntax-check -i inventory/hosts.ini playbooks/site.yml
ansible-playbook --check -i inventory/hosts.ini playbooks/site.yml
ansible-playbook -i inventory/hosts.ini playbooks/site.yml
```

## Repository layout

```text
inventory/       example target inventory
group_vars/      non-secret defaults
playbooks/       deployment entry points
roles/nginx/     reusable web-server role
```

## Security note

Keep real secrets in Ansible Vault or a CI secret store. The included inventory is an example
only and the project never provisions cloud resources by itself.

## Docker-only golden-image lab

```bash
bash golden-image/verify.sh
```

Requires Packer 1.16.2, Docker and network access to public package repositories. Packer's pinned Docker plugin v1.1.5 uses a digest-pinned Python base image and provisions a simple synthetic health service through Ansible Core 2.22.0. The playbook is run twice and the second run must report `changed=0` and `failed=0`. Build-only tooling is removed before the resulting image is committed and tagged locally as `portfolio-golden-lab:local`.

Verified 30 November 2026: Packer format and configuration validation passed, both Ansible runs passed (second run zero changes), and the resulting image served `golden-ready` on loopback with UID/GID 10001, root-owned read-only application files, a read-only root filesystem, no capabilities and no external network. Only the disposable test container is removed; the local image remains available. This is an image-baking exercise using Docker, not an EC2 AMI, ECR registry push or production Nginx role deployment. See [Packer Docker builder](https://developer.hashicorp.com/packer/integrations/hashicorp/docker/latest/components/builder/docker).

## Scope-limited Docker housekeeping

```bash
bash housekeeping/verify.sh
```

The independent exercise creates four disposable containers and one named volume. `housekeeping/plan.py` defaults to a JSON dry-run and requires an exact lab-run label. It accepts only a local Unix-socket Docker context. Explicit `--apply` rechecks each candidate and removes only stopped, unmounted, non-restarting containers with that exact label. It never performs a host-wide prune, forced removal, or deletion of images, volumes or networks. To inspect a specific disposable run, use `python3 housekeeping/plan.py --scope YOUR_LAB_SCOPE`, replacing the value with its `bootcamp-<timestamp>-<pid>` label; add `--apply` only after reviewing the plan.

Verified 30 November 2026: dry-run preserved all fixtures; apply removed exactly one eligible exited container; running, unlabeled and mounted containers (and their volume) remained intact; second apply was a no-op. The test then removed only its own remaining fixtures. CI repeats the same isolated scenario. No user workload or unrelated storage is cleaned.
