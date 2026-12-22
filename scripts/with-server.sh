#!/bin/sh
# 统一服务起停 helper（T-ROOT-005 / T-ROOT-014 的脚本侧闭环）。
# 用法：sh scripts/with-server.sh [--tls] [--] <command> [args...]
#   --tls            自动生成自签证书并以 MESSAGES_TLS_* 启动（强制 STARTTLS）
#   --port N         XMPP 端口（默认 52236）
#   --http N         HTTP 端口（默认 18102）
#   --control N      控制端口（默认 http+1，可用 MESSAGES_CONTROL_PORT 覆盖）
#   --db PATH        临时文件 DSN（默认 $TMPDIR/messages-with-server-$$.db）
# 其余环境变量（MESSAGES_DOMAIN 等）由调用方设置；启动时校验端口空闲，
# 结束时优先发 `messages shutdown` 指令，未响应再按 PID/端口兜底清理。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52236}
HTTP=${MESSAGES_HTTP_PORT:-18102}
CONTROL=${MESSAGES_CONTROL_PORT:-$((HTTP + 1))}
DB=${MESSAGES_DB_DSN:-$TMP/messages-with-server-$$.db}
LOG="$TMP/messages-with-server-$$.log"
CERT="$TMP/messages-with-server-$$.crt"
KEY="$TMP/messages-with-server-$$.key"
TLS=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --tls) TLS=1; shift ;;
    --port) PORT=$2; shift 2 ;;
    --http) HTTP=$2; shift 2 ;;
    --control) CONTROL=$2; shift 2 ;;
    --db) DB=$2; shift 2 ;;
    --) shift; break ;;
    *) break ;;
  esac
done

rm -f "$LOG" "$DB"
if [ "$TLS" -eq 1 ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -keyout "$KEY" -out "$CERT" \
    -days 2 -subj '/CN=localhost' >/dev/null 2>&1
fi

# 三个端口都必须空闲，避免 healthz 由遗留进程应答造成假通过。
python3 - "$PORT" "$HTTP" "$CONTROL" <<'PYEOF'
import socket, sys
for p in sys.argv[1:]:
    x = socket.socket(); x.settimeout(0.3)
    if x.connect_ex(('127.0.0.1', int(p))) == 0:
        print('FAIL 端口已被占用（遗留 serve）: ' + p); sys.exit(1)
PYEOF

CLEAN_ENV="MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1"
CLEAN_ENV="$CLEAN_ENV MESSAGES_XMPP_PORT=$PORT MESSAGES_HTTP_PORT=$HTTP MESSAGES_CONTROL_PORT=$CONTROL"
CLEAN_ENV="$CLEAN_ENV MESSAGES_ALLOW_PLAINTEXT=1 MESSAGES_DB_DSN=$DB"
if [ "$TLS" -eq 1 ]; then
  CLEAN_ENV="$CLEAN_ENV MESSAGES_TLS_CERT_FILE=$CERT MESSAGES_TLS_KEY_FILE=$KEY"
fi

env $CLEAN_ENV npl run messages serve > "$LOG" 2>&1 &
SERVE_PID=$!

cleanup() {
  # 首选正规 shutdown 指令（serve 经 supervisor 逆序停止组件）。
  if kill -0 "$SERVE_PID" 2>/dev/null; then
    MESSAGES_CONTROL_PORT="$CONTROL" npl run messages shutdown >/dev/null 2>&1 || true
    i=0
    while [ "$i" -lt 20 ]; do
      kill -0 "$SERVE_PID" 2>/dev/null || break
      sleep 0.1; i=$((i + 1))
    done
  fi
  pkill -P "$SERVE_PID" 2>/dev/null || true
  kill "$SERVE_PID" 2>/dev/null || true
  wait "$SERVE_PID" 2>/dev/null || true
  if command -v lsof >/dev/null 2>&1; then
    for p in $(lsof -t -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null); do kill "$p" 2>/dev/null || true; done
  fi
  rm -f "$LOG" "$DB" "$CERT" "$KEY"
}
trap cleanup EXIT INT TERM

i=0
while [ "$i" -lt 40 ]; do
  if ! kill -0 "$SERVE_PID" 2>/dev/null; then echo "FAIL serve 已退出"; cat "$LOG"; exit 1; fi
  if curl -sf "http://127.0.0.1:$HTTP/healthz" >/dev/null 2>&1; then break; fi
  i=$((i + 1)); sleep 0.5
done
if [ "$i" -ge 40 ]; then echo "FAIL serve 未启动"; cat "$LOG"; exit 1; fi

if [ "$#" -gt 0 ]; then
  PORT="$PORT" HTTP="$HTTP" CONTROL="$CONTROL" DB="$DB" "$@"
fi
echo "with-server: done (shutdown instruction sent on exit)"
