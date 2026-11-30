packer {
  required_plugins {
    docker = {
      source  = "github.com/hashicorp/docker"
      version = "= 1.1.5"
    }
  }
}

source "docker" "lab" {
  image  = "python:3.13-slim@sha256:7249d5587b78209a006dc4a3b5340678f84ea729239193aa559962cd8c1fce50"
  commit = true
  changes = [
    "USER 10001:10001",
    "EXPOSE 8080",
    "ENTRYPOINT [\"python\", \"/opt/portfolio/health.py\"]",
    "LABEL org.opencontainers.image.title=portfolio-golden-lab"
  ]
}

build {
  sources = ["source.docker.lab"]
  provisioner "file" {
    source      = "playbook.yml"
    destination = "/tmp/playbook.yml"
  }
  provisioner "shell" {
    inline = [
      "set -eu",
      "python -m venv /tmp/ansible-lab",
      "/tmp/ansible-lab/bin/pip install --disable-pip-version-check --no-cache-dir ansible-core==2.22.0",
      "/tmp/ansible-lab/bin/ansible-playbook -i localhost, -c local /tmp/playbook.yml",
      "/tmp/ansible-lab/bin/ansible-playbook -i localhost, -c local /tmp/playbook.yml > /tmp/ansible-again.log",
      "grep -E 'changed=0.*failed=0' /tmp/ansible-again.log",
      "rm -rf /tmp/ansible-lab",
      "rm -f /tmp/playbook.yml /tmp/ansible-again.log"
    ]
  }
  post-processor "docker-tag" {
    repository = "portfolio-golden-lab"
    tags       = ["local"]
  }
}
