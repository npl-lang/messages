#!/bin/sh
# T-TEST-001 脚本化 XMPP 客户端测试（TC-TEST-006/016）：真实 serve 进程 + (testkit xmpp-client)。
set -eu
cd "$(dirname "$0")/.."
TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52223}
HTTP=${MESSAGES_HTTP_PORT:-18088}
DB="$TMP/messages-xc-$$.db"
LOG="$TMP/messages-xc-$$.log"
CLIENT="tests/e2e/xmpp-client-probe.scm"
rm -f "$DB" "$LOG"
cleanup() {
  [ -n "${PID:-}" ] && pkill -P "$PID" 2>/dev/null || true
  [ -n "${PID:-}" ] && kill "$PID" 2>/dev/null || true
  [ -n "${PID:-}" ] && wait "$PID" 2>/dev/null || true
  if command -v lsof >/dev/null 2>&1; then
    for p in $(lsof -t -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null); do kill "$p" 2>/dev/null || true; done
  fi
  rm -f "$DB" "$CLIENT"
}
trap cleanup EXIT INT TERM

MESSAGES_DB_DSN="$DB" npl run messages admin add-user alice --password s3cret >/dev/null
MESSAGES_DB_DSN="$DB" npl run messages admin add-user bob --password hunter2 >/dev/null
MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 MESSAGES_XMPP_PORT="$PORT" \
MESSAGES_HTTP_PORT="$HTTP" MESSAGES_ALLOW_PLAINTEXT=1 MESSAGES_DB_DSN="$DB" \
  npl run messages serve > "$LOG" 2>&1 &
PID=$!
i=0; while [ "$i" -lt 40 ]; do curl -sf "http://127.0.0.1:$HTTP/healthz" >/dev/null 2>&1 && break; i=$((i+1)); sleep 0.5; done
[ "$i" -lt 40 ] || { echo "FAIL serve"; cat "$LOG"; exit 1; }

cat > "$CLIENT" <<EOF
(import (scheme base) (scheme write) (npl string) (testkit xmpp-client))
(define a (make-xmpp-client "127.0.0.1" $PORT))
(define b (make-xmpp-client "127.0.0.1" $PORT))
(xmpp-connect! a)
(xmpp-header! a "localhost")
(xmpp-auth! a "alice" "s3cret")
(xmpp-bind! a "localhost")
(xmpp-connect! b)
(xmpp-header! b "localhost")
(xmpp-auth! b "bob" "hunter2")
(xmpp-bind! b "localhost")
(unless (eq? (xmpp-state a) 'bound) (error "alice not bound"))
(unless (eq? (xmpp-state b) 'bound) (error "bob not bound"))
(xmpp-send! a "<message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>")
(define r1 (xmpp-recv! b))
(unless (string-contains r1 "<body>hello bob</body>") (error "m1 body mismatch"))
(unless (string-contains r1 "id='m1'") (error "m1 id mismatch"))
(xmpp-send! b "<message to='alice@localhost' type='chat' id='m2'><body>hi alice</body></message>")
(define r2 (xmpp-recv! a))
(unless (string-contains r2 "<body>hi alice</body>") (error "m2 body mismatch"))
(display "TC-TEST-006/016 client assertions passed")(newline)
(xmpp-close! a)
(xmpp-close! b)
EOF
npl run "$CLIENT" || { echo "FAIL client"; cat "$LOG"; exit 1; }
echo "xmpp-client tests passed"
