#!/bin/sh
# T-ROOT-005 停机门禁：serve 收到 shutdown 指令后 2 秒内退出、端口释放、无残留。
# 用 with-server.sh 起服务，内部命令验证健康端点；退出时 helper 发 shutdown 指令。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52237}
HTTP=${MESSAGES_HTTP_PORT:-18104}
CONTROL=${MESSAGES_CONTROL_PORT:-18105}
PASS=0
FAIL=0
ok()  { echo "PASS  $1"; PASS=$((PASS + 1)); }
bad() { echo "FAIL  $1 :: $2"; FAIL=$((FAIL + 1)); }

# 记录启动前的 driver 进程数（用于判断是否新增残留）
before=$(ps -axo command= | grep -c 'npl-driver.*program serve' || true)

MESSAGES_XMPP_PORT="$PORT" MESSAGES_HTTP_PORT="$HTTP" MESSAGES_CONTROL_PORT="$CONTROL" \
  sh scripts/with-server.sh sh -c 'curl -sf "http://127.0.0.1:$HTTP/healthz" | grep -q "ok"' \
  > "$TMP/messages-shutdown-$$.log" 2>&1
if [ $? -eq 0 ]; then ok "TC-ROOT-017 serve ready + graceful exit"; else bad "TC-ROOT-017" 'with-server failed'; fi

sleep 0.3
# 三个端口必须全部释放
for p in "$PORT" "$HTTP" "$CONTROL"; do
  if python3 - "$p" <<'PYEOF'
import socket, sys
s = socket.socket(); s.settimeout(0.3)
raise SystemExit(0 if s.connect_ex(('127.0.0.1', int(sys.argv[1]))) != 0 else 1)
PYEOF
  then ok "TC-ROOT-017 port $p released"; else bad "TC-ROOT-017 port $p" 'still listening'; fi
done

after=$(ps -axo command= | grep -c 'npl-driver.*program serve' || true)
if [ "$after" -le "$before" ]; then ok "TC-ROOT-017 no leftover driver"; else bad "TC-ROOT-017 leftover" "$before -> $after"; fi

echo "== 汇总 PASS=$PASS FAIL=$FAIL =="
if [ "$FAIL" -ne 0 ]; then exit 1; fi
echo "shutdown tests passed"
