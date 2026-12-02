#!/usr/bin/env bash
# The ONLYOFFICE Docs Community image runs on its own, and this stack gives it
# nothing it ignores. Run against the live stack, after the connector check.
#
# Why this exists. Until v2.3.0 the stack ran a PostgreSQL, a Redis and a
# RabbitMQ for the document server and passed it DB_*, REDIS_SERVER_* and AMQP_*
# settings. The image's start script (10.0.0) sets the availability of all
# three to false unless PRODUCT_EDITION is set, and the Community image sets
# none; ONLYOFFICE's README lists those settings as Enterprise and Developer
# edition parameters. Measured on the running stack: 0 tables in that database,
# 0 keys in that Redis, 0 connections on that broker, while the healthcheck was
# true and the connector converted a file. A healthcheck cannot tell "connected"
# from "not asking": nothing here looked at what the services held.
#
#   1. Edition. PRODUCT_EDITION is empty. If it is not, the pinned image is a
#      commercial edition, which can use a database, a broker and a cache, and
#      this stack wires none of them: fail and say so.
#   2. No dead configuration. The running container's environment has no DB_*,
#      REDIS_SERVER_* or AMQP_* variable (names only, never values). The check
#      is proven on a container started with those names planted: it must fail.
#   3. State. What the document server keeps on its named volumes survives a
#      recreate of its container, and what it keeps elsewhere does not. The
#      second marker is the plant: if a recreate kept it, the first would prove
#      nothing.
#
# COMPOSE_OVERRIDES: space-separated extra compose files, the same set the
# connector check started the document server with (CI's private-address
# allowance), so the recreate does not change its configuration.
set -euo pipefail

compose="${DOCKER_COMPOSE_FILE:-nextcloud-onlyoffice-traefik-letsencrypt-docker-compose.yml}"
project="${COMPOSE_PROJECT_NAME:-nextcloud-onlyoffice}"
service="onlyoffice-document"
volume_dir="/var/lib/onlyoffice/documentserver/App_Data/cache/files"
loose_dir="/var/tmp"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  - $*"; }

dc() {
  local -a files=(-f "$compose")
  local f
  for f in ${COMPOSE_OVERRIDES:-}; do files+=(-f "$f"); done
  docker compose "${files[@]}" -p "$project" "$@"
}

# Reads variable NAMES on stdin, prints the ones a Community image ignores.
dead_names() { grep -E '^(DB_[A-Z_]+|REDIS_SERVER_[A-Z_]+|AMQP_[A-Z_]+)$' || true; }

wait_healthy() {
  for _ in $(seq 1 60); do
    if [ "$(dc exec -T "$service" curl -fsS http://localhost/healthcheck 2>/dev/null || true)" = true ]; then
      return 0
    fi
    sleep 5
  done
  return 1
}

echo "Document server standalone check: project $project"

echo "1. edition"
edition="$(dc exec -T "$service" printenv PRODUCT_EDITION 2>/dev/null | tr -d '\r' || true)"
[ -z "$edition" ] || fail "PRODUCT_EDITION is '$edition': a commercial edition can use a database, a broker and a cache, and this stack wires none of them"
note "PRODUCT_EDITION is empty: the Community image, which runs without a database, a broker or a cache"

echo "2. no dead configuration"
live="$(dc exec -T "$service" printenv | cut -d= -f1 | dead_names | paste -sd' ' -)"
[ -z "$live" ] || fail "the document server is given settings its image ignores: $live"
note "no DB_*, REDIS_SERVER_* or AMQP_* variable in the running container"
image="$(docker inspect -f '{{.Image}}' "$(dc ps -q "$service")" 2>/dev/null || true)"
[ -n "$image" ] || fail "could not read the document server's image from the running container"
planted="$(docker run --rm --entrypoint printenv -e DB_HOST=planted -e AMQP_URI=planted -e REDIS_SERVER_HOST=planted "$image" | cut -d= -f1 | dead_names | paste -sd' ' -)"
[ -n "$planted" ] || fail "the check did not notice planted DB_HOST, AMQP_URI and REDIS_SERVER_HOST: it proves nothing"
note "plant: a container started with those names planted is caught ($planted)"

echo "3. state across a recreate"
id="$(openssl rand -hex 6)"
dc exec -T "$service" sh -c "echo kept > '$volume_dir/.standalone-$id' && echo lost > '$loose_dir/standalone-$id'"
dc up -d --force-recreate --no-deps "$service" >/dev/null 2>&1
wait_healthy || fail "the document server did not answer its healthcheck within 5 minutes of being recreated"
kept="$(dc exec -T "$service" cat "$volume_dir/.standalone-$id" 2>/dev/null | tr -d '\r' || true)"
[ "$kept" = kept ] || fail "the marker on the named cache volume did not survive a recreate"
note "the marker on the named volume ($volume_dir) survived"
lost="$(dc exec -T "$service" cat "$loose_dir/standalone-$id" 2>/dev/null | tr -d '\r' || true)"
[ -z "$lost" ] || fail "the plant outside any volume survived a recreate: the first marker proves nothing"
note "plant: the marker outside any volume did not survive, so the check can tell the two apart"
dc exec -T "$service" rm -f "$volume_dir/.standalone-$id"

echo "PASS: the document server runs on its own and keeps what it keeps on its volumes"
