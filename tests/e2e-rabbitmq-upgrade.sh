#!/usr/bin/env bash
# A RabbitMQ data directory written by the previous line starts under the image
# this template pins now, and the messages in it are still there.
#
# What it does, on throwaway containers and one throwaway volume (never this
# stack's own):
#   1. starts the OLD line (default rabbitmq:4.3-management, the newest 4.3,
#      which is what a host that took this template's last 4.3 release runs),
#      declares a durable queue and publishes two persistent messages, one
#      small (kept in the queue index) and one of 16 KiB (kept in the shared
#      message store, the file format 4.4 changed), then stops it cleanly;
#   2. starts the image the compose file pins (read from its x-images block,
#      the same way the Trivy job reads it) on the same volume and under the
#      same node name, and checks that it runs the new line, that the queue is
#      there with both messages, and that both come back byte for byte;
#   3. publishes a third message under the new line and restarts it, so a store
#      that now holds files of both formats is shown to start again.
#
# The node name is the same in both runs on purpose: RabbitMQ keeps its data
# under rabbit@<hostname>, and a container without a hostname gets a new one
# every time it is created. THIS COMPOSE FILE DOES NOT PIN ONE, so on a real
# host a recreate starts a new node next to the old directory and the old queue
# is never read (the stack-level upgrade drill covers that path). This script
# covers the other one: the data directory itself, which is what an override
# with a fixed hostname, or a later change here, would put in front of 4.4.
#
# The management port is published on 127.0.0.1 only, the credentials never
# appear in a command line (docker gets the variable names, curl its config on
# standard input), and every run ends by removing what it made.
#
# Override for another pair of lines:
#   RABBITMQ_FROM_IMAGE=rabbitmq:4.4-management RABBITMQ_FROM_SERIES=4.4 \
#     bash tests/e2e-rabbitmq-upgrade.sh
set -euo pipefail

compose="${DOCKER_COMPOSE_FILE:-nextcloud-onlyoffice-traefik-letsencrypt-docker-compose.yml}"
from_image="${RABBITMQ_FROM_IMAGE:-rabbitmq:4.3-management}"
from_series="${RABBITMQ_FROM_SERIES:-4.3}"

fail() { echo "FAIL: $*" >&2; dump_logs; exit 1; }
note() { echo "  - $*"; }

# The image the compose file ships, resolved the way the Trivy job resolves it.
to_image="$(grep -m1 -oE '\$\{RABBITMQ_IMAGE_TAG:-.*' "$compose" \
  | sed -E -e ':a' -e 's/\$\{[A-Z0-9_]+:-([^{}]*)\}/\1/' -e 'ta')"
[ -n "$to_image" ] || { echo "FAIL: no RABBITMQ_IMAGE_TAG default in $compose" >&2; exit 1; }
to_series="$(sed -E 's/^[^:]+:([0-9]+\.[0-9]+).*/\1/' <<<"$to_image")"
[ "$to_series" != "$from_series" ] || { echo "FAIL: the pinned image ($to_image) is on the line the drill starts from ($from_series): nothing to upgrade" >&2; exit 1; }

# A hostname never repeated between runs of the whole script, identical within it.
host="rmq-upgrade-drill"
vol="rmq-upgrade-drill-$$"
old="rmq-drill-old-$$"
new="rmq-drill-new-$$"
work="$(mktemp -d)"

RABBITMQ_DEFAULT_USER="drill"
RABBITMQ_DEFAULT_PASS="$(openssl rand -hex 16)"
export RABBITMQ_DEFAULT_USER RABBITMQ_DEFAULT_PASS

dump_logs() {
  local c
  for c in "$old" "$new"; do
    if docker inspect "$c" >/dev/null 2>&1; then
      echo "--- last log lines of $c" >&2
      docker logs --tail 40 "$c" 2>&1 | sed -E 's/(password|pass)[=: ]+[^ ]+/\1 <redacted>/Ig' >&2 || true
    fi
  done
}

cleanup() {
  docker rm -f "$old" "$new" >/dev/null 2>&1 || true
  docker volume rm -f "$vol" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

port=""
api() { # METHOD PATH [JSON-FILE]
  local method="$1" path="$2" body="${3:-}"
  local -a data=()
  [ -z "$body" ] || data=(--data-binary "@$body")
  printf 'user = "%s:%s"\n' "$RABBITMQ_DEFAULT_USER" "$RABBITMQ_DEFAULT_PASS" \
    | curl -fsS --max-time 30 --config - -X "$method" -H 'content-type: application/json' \
        ${data[@]+"${data[@]}"} "http://127.0.0.1:$port/api$path"
}

ctl() { docker exec -u rabbitmq "$1" "${@:2}"; }

start() { # NAME IMAGE
  docker run -d --name "$1" --hostname "$host" --memory 512m \
    --security-opt no-new-privileges:true \
    -p 127.0.0.1::15672 \
    -e RABBITMQ_DEFAULT_USER -e RABBITMQ_DEFAULT_PASS \
    -v "$vol":/var/lib/rabbitmq "$2" >/dev/null
  port="$(docker port "$1" 15672/tcp | head -1 | sed 's/.*://')"
  for _ in $(seq 1 60); do
    [ "$(docker inspect -f '{{.State.Running}}' "$1")" = true ] || fail "$1 exited while starting"
    # Run as the broker's own user: a root CLI that gets there first writes the
    # Erlang cookie the broker then cannot read.
    if ctl "$1" rabbitmq-diagnostics -q check_running >/dev/null 2>&1 && api GET /overview >/dev/null 2>&1; then
      return 0
    fi
    sleep 3
  done
  fail "$1 did not report running within 3 minutes"
}

version_of() { ctl "$1" rabbitmqctl version | tr -d '\r'; }

publish() { # NAME-OF-QUEUE PAYLOAD
  jq -n --arg q "$1" --arg p "$2" \
    '{properties:{delivery_mode:2},routing_key:$q,payload:$p,payload_encoding:"string"}' > "$work/pub.json"
  api POST /exchanges/%2F/amq.default/publish "$work/pub.json" | jq -e '.routed == true' >/dev/null \
    || fail "a message to $1 was not routed"
}

ready() { ctl "$1" rabbitmqctl -q list_queues name messages | awk -v q="$2" '$1 == q { print $2 }'; }

echo "RabbitMQ upgrade drill: $from_image -> $to_image"

small="small-$(openssl rand -hex 8)"
large="$(openssl rand -hex 8192)"
third="third-$(openssl rand -hex 8)"

docker volume create "$vol" >/dev/null

echo "1. the old line writes the volume"
docker pull -q "$from_image" >/dev/null
start "$old" "$from_image"
v_old="$(version_of "$old")"
case "$v_old" in "$from_series".*) note "running $v_old" ;; *) fail "the starting image runs $v_old, not the $from_series line" ;; esac
echo '{"durable":true,"auto_delete":false}' > "$work/q.json"
api PUT /queues/%2F/drill "$work/q.json" >/dev/null
publish drill "$small"
publish drill "$large"
n="$(ready "$old" drill)"
[ "$n" = 2 ] || fail "expected 2 messages in the queue before the upgrade, found '$n'"
note "queue 'drill' durable, 2 persistent messages (16 B and 16 KiB)"
docker stop -t 60 "$old" >/dev/null
code="$(docker inspect -f '{{.State.ExitCode}}' "$old")"
[ "$code" = 0 ] || fail "the old node did not stop cleanly (exit $code): that would prove a crash recovery, not an upgrade"
node_dirs_before="$(docker run --rm -v "$vol":/v --entrypoint ls "$from_image" -1 /v/mnesia | sort | tr '\n' ' ')"
note "stopped cleanly; the volume holds: $node_dirs_before"
docker rm "$old" >/dev/null

echo "2. the pinned image starts on that volume"
docker pull -q "$to_image" >/dev/null
start "$new" "$to_image"
v_new="$(version_of "$new")"
case "$v_new" in "$to_series".*) note "running $v_new on the volume $v_old wrote" ;; *) fail "the pinned image runs $v_new, not the $to_series line" ;; esac
# A running node also keeps a .pid file there; the stopped one had none.
node_dirs_after="$(docker exec "$new" ls -1 /var/lib/rabbitmq/mnesia | grep -v '\.pid$' | sort | tr '\n' ' ')"
[ "$node_dirs_before" = "$node_dirs_after" ] || fail "the new node did not reuse the old node's directory. before: $node_dirs_before after: $node_dirs_after"
note "same node directories before and after: it read the old data, it did not start beside it"
n="$(ready "$new" drill)"
[ "$n" = 2 ] || fail "expected 2 messages after the upgrade, found '${n:-none}'"
echo '{"count":10,"ackmode":"ack_requeue_true","encoding":"auto"}' > "$work/get.json"
got="$(api POST /queues/%2F/drill/get "$work/get.json" | jq -r '[.[].payload] | sort | join("|")')"
want="$(printf '%s\n%s\n' "$small" "$large" | sort | paste -sd'|' -)"
[ "$got" = "$want" ] || fail "the messages that came back are not the ones that went in"
note "both messages read back byte for byte, including the 16 KiB one from the shared store"
off="$(ctl "$new" rabbitmqctl -q list_feature_flags name state | awk '$2 == "disabled" { print $1 }' | paste -sd' ' -)"
note "feature flags the upgrade left disabled, as RabbitMQ does on any upgrade: ${off:-none}"

echo "3. a store with files of both formats starts again"
publish drill "$third"
docker restart -t 60 "$new" >/dev/null
for _ in $(seq 1 60); do
  ctl "$new" rabbitmq-diagnostics -q check_running >/dev/null 2>&1 && api GET /overview >/dev/null 2>&1 && break
  sleep 3
done
n="$(ready "$new" drill)"
[ "$n" = 3 ] || fail "expected 3 messages after a restart under $v_new, found '${n:-none}'"
note "restarted under $v_new, 3 messages"

echo "PASS: a $v_old volume starts under $v_new with its queue intact"
