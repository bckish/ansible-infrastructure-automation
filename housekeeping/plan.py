"""Plan and optionally remove only explicitly scoped, exited lab containers."""
import argparse
import json
import os
import re
import subprocess

LABEL = "org.bckish.bootcamp.housekeeping"


def docker(*args):
    return subprocess.check_output(["docker", *args], text=True).strip()


def local_daemon():
    if os.environ.get("DOCKER_HOST") and not os.environ["DOCKER_HOST"].startswith("unix://"):
        raise SystemExit("Only a local Unix-socket Docker daemon is permitted")
    endpoint = json.loads(docker("context", "inspect"))[0]["Endpoints"]["docker"]["Host"]
    if not endpoint.startswith("unix://"):
        raise SystemExit("Only a local Unix-socket Docker context is permitted")


def inspect(ident):
    return json.loads(docker("container", "inspect", ident))[0]


def eligible(item, scope):
    return (item["Config"].get("Labels", {}).get(LABEL) == scope
            and item["State"]["Status"] == "exited"
            and not item["Mounts"]
            and item["HostConfig"]["RestartPolicy"]["Name"] in ("no", ""))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--scope", required=True, help="Exact bootcamp-<timestamp>-<pid> fixture label")
    parser.add_argument("--apply", action="store_true", help="Remove eligible stopped containers; default is dry-run")
    args = parser.parse_args()
    if not re.fullmatch(r"bootcamp-[0-9]{10}-[0-9]{1,10}", args.scope):
        parser.error("scope must identify a single disposable lab run")
    local_daemon()
    ids = docker("container", "ls", "-aq", "--no-trunc", "--filter", f"label={LABEL}={args.scope}").splitlines()
    plan = []
    for ident in ids:
        item = inspect(ident)
        if eligible(item, args.scope):
            plan.append({"id": ident, "name": item["Name"].lstrip("/")})
    plan.sort(key=lambda item: item["id"])
    removed = []
    if args.apply:
        for item in plan:
            ident = item["id"]
            if eligible(inspect(ident), args.scope):
                # No force, volumes, image, network or daemon-wide prune operation.
                docker("container", "rm", ident)
                removed.append(ident)
    print(json.dumps({"mode": "apply" if args.apply else "dry-run", "scope": args.scope, "eligible": plan, "removed": removed}, sort_keys=True))


if __name__ == "__main__":
    main()
