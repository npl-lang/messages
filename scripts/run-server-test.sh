#!/bin/sh
# 端到端验证 messages serve 真正启动并响应 HTTP 请求。
# 用法：sh scripts/run-server-test.sh
set -eu

PORT=${MESSAGES_TEST_HTTP_PORT:-18080}
HOST=127.0.0.1
LOG="${TMPDIR:-/private/var/folders/2c/99km9vvs33xdxhbl_8mjdcv00000gp/T/opencode}/messages-serve-test.log"
BASE="http://$HOST:$PORT"

cleanup() {
  kill "$PID" 2>/dev/null || true; wait "$PID" 2>/dev/null || true
  if command -v lsof >/dev/null 2>&1; then
    for p in $(lsof -t -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null); do kill "$p" 2>/dev/null || true; done
  fi
}
trap cleanup EXIT INT TERM

MESSAGES_HTTP_HOST="$HOST" \
MESSAGES_HTTP_PORT="$PORT" \
MESSAGES_DB_DSN=":memory:" \
  npl run messages serve > "$LOG" 2>&1 &
PID=$!

i=0
while [ "$i" -lt 40 ]; do
  if curl -sf "$BASE/healthz" >/dev/null 2>&1; then break; fi
  i=$((i + 1))
  sleep 0.5
done

check() {
  path=$1
  expected=$2
  code=$(curl -s -o /dev/null -w '%{http_code}' "$BASE$path")
  if [ "$code" != "$expected" ]; then
    echo "FAIL $path: expected $expected got $code"
    cat "$LOG"
    exit 1
  fi
  echo "OK   $path -> $code"
}

check / 200
check /healthz 200
check /readyz 200
check /metrics 200
check /nope 404

body=$(curl -s "$BASE/healthz")
if [ "$body" != '{"status":"ok"}' ]; then
  echo "FAIL /healthz body: $body"
  exit 1
fi
echo "OK   /healthz body"

body=$(curl -s "$BASE/metrics")
case "$body" in
  *http_requests_total*) echo "OK   /metrics body" ;;
  *) echo "FAIL /metrics body: $body"; exit 1 ;;
esac

echo "server test passed"
