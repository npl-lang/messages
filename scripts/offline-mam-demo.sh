#!/bin/sh
# I2 可见 demo：离线消息（XEP-0160/0203）+ MAM 归档（XEP-0313）。
# alice 在 bob 离线时发消息 → bob 上线按序收到带 <delay> 的消息 → MAM 查询出归档。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52229}
HTTP=${MESSAGES_HTTP_PORT:-18094}
CONTROL=${MESSAGES_CONTROL_PORT:-18194}
DB="$TMP/messages-offline-$$.db"
LOG="$TMP/messages-offline-$$.log"
PY="$TMP/messages-offline-$$.py"
TRANSCRIPT="$TMP/messages-offline-transcript-$$.txt"
rm -f "$DB" "$LOG" "$PY" "$TRANSCRIPT"

cleanup() {
  # 首选：正规的 shutdown 指令，让 serve 经 supervisor 优雅停机。
  if [ -n "${SERVE_PID:-}" ] && kill -0 "$SERVE_PID" 2>/dev/null; then
    MESSAGES_CONTROL_PORT="$CONTROL" npl run messages shutdown >/dev/null 2>&1 || true
    i=0
    while [ "$i" -lt 20 ]; do
      kill -0 "$SERVE_PID" 2>/dev/null || break
      sleep 0.1; i=$((i + 1))
    done
  fi
  # 兜底：未响应指令时按 PID 与端口清理（npl-driver 子进程常被 reparent）。
  if [ -n "${SERVE_PID:-}" ]; then
    pkill -P "$SERVE_PID" 2>/dev/null || true
    kill "$SERVE_PID" 2>/dev/null || true
    wait "$SERVE_PID" 2>/dev/null || true
  fi
  if command -v lsof >/dev/null 2>&1; then
    for p in $(lsof -t -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null); do kill "$p" 2>/dev/null || true; done
  fi
  rm -f "$DB" "$LOG" "$PY"
}
trap cleanup EXIT INT TERM

echo "== 准备账号 =="
MESSAGES_DB_DSN="$DB" npl run messages admin add-user alice --password s3cret >/dev/null
MESSAGES_DB_DSN="$DB" npl run messages admin add-user bob --password hunter2 >/dev/null

# 端口必须先空闲：否则 healthz 可能由遗留进程应答，导致假通过。
python3 - "$PORT" "$HTTP" "$CONTROL" <<'PYEOF'
import socket, sys
for p in sys.argv[1:]:
    x = socket.socket(); x.settimeout(0.3)
    if x.connect_ex(('127.0.0.1', int(p))) == 0:
        print('FAIL 端口已被占用（遗留 serve）: ' + p); sys.exit(1)
PYEOF
echo "== 启动 serve =="
MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 \
MESSAGES_XMPP_PORT="$PORT" MESSAGES_HTTP_PORT="$HTTP" MESSAGES_CONTROL_PORT="$CONTROL" \
MESSAGES_ALLOW_PLAINTEXT=1 MESSAGES_DB_DSN="$DB" \
  npl run messages serve > "$LOG" 2>&1 &
SERVE_PID=$!
i=0
while [ "$i" -lt 40 ]; do
  if ! kill -0 "$SERVE_PID" 2>/dev/null; then echo "FAIL serve 已退出"; cat "$LOG"; exit 1; fi
  if curl -sf "http://127.0.0.1:$HTTP/healthz" >/dev/null 2>&1; then break; fi
  i=$((i + 1)); sleep 0.5
done
if [ "$i" -ge 40 ]; then echo "FAIL serve 未启动"; cat "$LOG"; exit 1; fi

cat > "$PY" <<PYEOF
import socket, base64
PORT = $PORT

def show(label, data): print(label + ': ' + data.strip())

def recv_until(s, marker, timeout=4):
    s.settimeout(timeout); buf = b''
    try:
        while marker.encode() not in buf:
            d = s.recv(4096)
            if not d: break
            buf += d
    except socket.timeout: pass
    return buf.decode('utf-8', 'replace')

def connect():
    s = socket.create_connection(('127.0.0.1', PORT), timeout=4)
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    return s, recv_until(s, '<stream:features>')

def auth(s, u, p):
    cred = base64.b64encode(('\\x00'+u+'\\x00'+p).encode()).decode()
    s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>"+cred+"</auth>").encode())
    return recv_until(s, '<success')

def bind(s):
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    recv_until(s, '<stream:features>')
    s.sendall(b"<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>")
    return recv_until(s, '<jid>')

# --- alice 登录，bob 尚未上线 ---
a, _ = connect()
assert '<success' in auth(a, 'alice', 's3cret')
bind(a)
a.sendall(b"<message to='bob@localhost' type='chat' id='off1'><body>offline hello</body></message>")
err = recv_until(a, 'recipient-unavailable')
show('S->C1 offline error', err)
assert 'recipient-unavailable' in err and "type='wait'" in err, 'TC-MSG-020 offline stored'

# --- bob 上线：收到带 <delay> 的离线消息 ---
b, _ = connect()
assert '<success' in auth(b, 'bob', 'hunter2')
bind(b)
got = recv_until(b, 'offline hello')
show('S->C2 offline delivery', got)
assert '<body>offline hello</body>' in got, 'TC-MSG-021 offline delivery'
assert "<delay xmlns='jabber:x:delay' stamp='" in got, 'TC-MSG-021 XEP-0203 delay stamp'
assert "from='alice@localhost/" in got, 'TC-MSG-021 from rewritten'

# --- MAM 查询：归档中出现该消息 ---
b.sendall(b"<iq type='set' id='mam1'><query xmlns='urn:xmpp:mam:2' queryid='q1'/></iq>")
mam = recv_until(b, 'complete=')
show('S->C2 MAM result/fin', mam)
assert "urn:xmpp:mam:2" in mam and 'queryid=\'q1\'' in mam, 'TC-XEP-032 mam queryid echo'
assert 'offline hello' in mam, 'TC-MSG-027 archived stanza in MAM result'
assert "complete='true'" in mam and '<count>' in mam, 'TC-XEP-035 fin + RSM count'
a.close(); b.close()
print('offline+mam flow: offline store -> delayed delivery -> MAM archive (asserted)')
PYEOF

if ! python3 "$PY" > "$TRANSCRIPT" 2>&1; then
  cat "$TRANSCRIPT"; echo "FAIL 离线/MAM 断言未通过"; cat "$LOG"; exit 1
fi
cat "$TRANSCRIPT"
echo "offline-mam demo passed"
