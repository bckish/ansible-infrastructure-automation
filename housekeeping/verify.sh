#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
scope="bootcamp-$(date +%s)-$$"
label="org.bckish.bootcamp.housekeeping=$scope"
image=alpine:3.24.3@sha256:be2656061b536c1883c4034790e21d0a09c5aaaf51968b89368a3c0371ea2c9a
stopped='' ; running='' ; foreign='' ; mounted='' ; volume=''
cleanup(){
  for id in "$stopped" "$running" "$foreign" "$mounted"; do
    if [[ -n $id ]]; then docker container rm -f "$id" >/dev/null 2>&1 || true; fi
  done
  if [[ -n $volume ]]; then docker volume rm "$volume" >/dev/null 2>&1 || true; fi
}
trap cleanup EXIT
python3 plan.py --scope "$scope" >/dev/null
stopped=$(docker create --label "$label" --network none "$image" true)
docker start -a "$stopped" >/dev/null
running=$(docker run -d --label "$label" --network none "$image" sleep 300)
foreign=$(docker create --network none "$image" true)
docker start -a "$foreign" >/dev/null
if docker volume inspect "$scope-volume" >/dev/null 2>&1; then echo 'Fixture volume already exists' >&2; exit 1; fi
volume=$(docker volume create --label "$label" "$scope-volume")
mounted=$(docker create --label "$label" --network none -v "$volume:/data" "$image" true)
docker start -a "$mounted" >/dev/null
plan=$(python3 plan.py --scope "$scope")
python3 -c 'import json,sys; p=json.loads(sys.argv[1]); assert p["mode"]=="dry-run" and [x["id"] for x in p["eligible"]]==[sys.argv[2]] and not p["removed"]' "$plan" "$stopped"
docker container inspect "$stopped" >/dev/null
result=$(python3 plan.py --scope "$scope" --apply)
python3 -c 'import json,sys; p=json.loads(sys.argv[1]); assert p["removed"]==[sys.argv[2]]' "$result" "$stopped"
if docker container inspect "$stopped" >/dev/null 2>&1; then echo 'Eligible fixture still exists' >&2; exit 1; fi
test "$(docker container inspect --format '{{.State.Status}}' "$running")" = running
test "$(docker container inspect --format '{{.State.Status}}' "$foreign")" = exited
test "$(docker container inspect --format '{{.State.Status}}' "$mounted")" = exited
docker volume inspect "$volume" >/dev/null
python3 plan.py --scope "$scope" --apply | python3 -c 'import json,sys; p=json.load(sys.stdin); assert p["eligible"]==p["removed"]==[]'
echo 'PASS: dry-run preserved all fixtures; apply removed one scoped exited container; running, unlabeled and mounted fixtures untouched; second apply no-op'
