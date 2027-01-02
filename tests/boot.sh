#!/usr/bin/env bash
# Boots the real server under the real Proton, using the repo's docker-compose.yml.
# Needs Docker on an amd64 host and downloads the game, so it is not a test-*.sh.
#
#   tests/boot.sh <image> [<older image>]
#
# With an older image, that one boots first and <image> then takes over its /data.
set -euo pipefail

IMAGE="${1:?usage: boot.sh <image> [<older image>]}"
OLD_IMAGE="${2:-}"
TIMEOUT="${BOOT_TIMEOUT:-600}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SERVICE=alchemy-factory

work="$(mktemp -d)"
mkdir "$work/data"
cp "$ROOT/docker-compose.yml" "$work/"
cd "$work"

finish() {
  code=$?
  if [ "$code" -ne 0 ]; then
    echo "--- container log"
    docker compose logs --no-color --tail 200 || true
  fi
  docker compose down --timeout 30 >/dev/null 2>&1 || true
  exit "$code"
}
trap finish EXIT

fail() { echo "  FAIL: $*"; exit 1; }

# Prints the first matching stdout line of the current container.
wait_for() { # pattern
  local deadline=$((SECONDS + TIMEOUT)) line
  while [ "$SECONDS" -lt "$deadline" ]; do
    line="$(docker compose logs --no-color --no-log-prefix "$SERVICE" 2>/dev/null | grep -m1 -E "$1" || true)"
    if [ -n "$line" ]; then echo "$line"; return 0; fi
    # The compose file restarts a crashed container; waiting longer would only hide why.
    if [ "$(docker inspect -f '{{.RestartCount}}' "$(docker compose ps -aq "$SERVICE")")" != 0 ]; then
      echo "  container crashed and restarted" >&2
      return 1
    fi
    sleep 5
  done
  return 1
}

boot() { # image
  echo "== boot $1"
  # Unlisted, so test servers never show up in the public browser.
  cat > docker-compose.override.yml <<YAML
services:
  $SERVICE:
    image: $1
    environment:
      SERVER_NAME: ci-boot-test
      SERVER_PUBLIC: "0"
      MAX_PLAYERS: "7"
      AUTO_RESTART: "0"
YAML
  docker compose up -d --quiet-pull
  wait_for '\[ServerConfig\] loaded:' || fail "no config line"
  wait_for 'join code: [A-Z0-9]+' || fail "no join code"
  docker compose logs --no-color --no-log-prefix "$SERVICE" > boot.log
  grep -F '[ServerConfig]' boot.log
  grep -qE 'maxClients=7([^0-9]|$)' boot.log || fail "MAX_PLAYERS was not applied"
  grep -qF 'serverPwd=<set>' boot.log || fail "SERVER_PASSWORD was not applied"
  echo "  ok: booted with our settings"
}

if [ -n "$OLD_IMAGE" ]; then boot "$OLD_IMAGE"; fi
boot "$IMAGE"

echo "== documented joincode commands"
commands="$(grep -hE '^docker compose exec .*joincode' "$ROOT/README.md" "$ROOT"/docs/*.md | sort -u)"
[ -n "$commands" ] || fail "no joincode command found in the docs"
while read -r command; do
  out="$(bash -c "$command" < /dev/null)" || fail "$command"
  [[ "$out" =~ ^[A-Z0-9]+$ ]] || fail "$command printed '$out'"
  echo "  ok: $command"
done <<< "$commands"

echo "== stays up"
sleep 60
docker compose exec -T "$SERVICE" pgrep -f AlchemyFactoryServer >/dev/null || fail "server process is gone"
[ "$(docker compose logs --no-color "$SERVICE" | grep -c 'starting server (attempt')" = 1 ] \
  || fail "server needed more than one attempt"
echo "  ok: still running after 60s"

echo "== saves on the volume"
docker compose exec -T "$SERVICE" find /data/server/AlchemyFactory/Saved/SaveGames -type f 2>/dev/null || echo "  none"
echo "all checks passed"
