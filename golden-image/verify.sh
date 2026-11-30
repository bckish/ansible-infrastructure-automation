#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export CHECKPOINT_DISABLE=1
packer init lab.pkr.hcl
packer fmt -check lab.pkr.hcl
packer validate lab.pkr.hcl
packer build lab.pkr.hcl
name="golden-lab-$(date +%s)-$$"
trap 'docker rm -f "$name" >/dev/null 2>&1 || true' EXIT
docker run -d --name "$name" --read-only --cap-drop ALL --security-opt no-new-privileges --network none portfolio-golden-lab:local >/dev/null
docker exec "$name" python -c 'import os,stat; assert os.getuid()==10001 and os.getgid()==10001; f=os.stat("/opt/portfolio/health.py"); assert f.st_uid==0 and stat.S_IMODE(f.st_mode)==0o444'
for _ in $(seq 1 20); do if docker exec "$name" python -c 'import urllib.request; assert urllib.request.urlopen("http://127.0.0.1:8080/healthz",timeout=2).read()==b"golden-ready"' >/dev/null 2>&1; then echo 'PASS: Packer/Ansible image ran non-root and passed actual health request'; exit 0; fi; sleep 1; done
echo 'Golden image health check failed' >&2; exit 1
