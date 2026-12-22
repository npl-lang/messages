#!/bin/sh
# I2 可见 demo：常见 IQ 特性（XEP-0199 ping / 0030 disco / 0092 version /
# 0202 time / 0012 last），真实 TCP 客户端逐条收发并断言。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52230}
HTTP=${MESSAGES_HTTP_PORT:-18095}
CONTROL=${MESSAGES_CONTROL_PORT:-18195}
DB="$TMP/messages-iq-$$.db"
LOG="$TMP/messages-iq-$$.log"
PY="$TMP/messages-iq-$$.py"
TRANSCRIPT="$TMP/messages-iq-transcript-$$.txt"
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

s = socket.create_connection(('127.0.0.1', PORT), timeout=4)
s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
recv_until(s, '<stream:features>')
cred = base64.b64encode(b'\\x00alice\\x00s3cret').decode()
s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>"+cred+"</auth>").encode())
recv_until(s, '<success')
s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
recv_until(s, '<stream:features>')
s.sendall(b"<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>")
recv_until(s, '<jid>')

def ask(label, xml, marker, *expect):
    s.sendall(xml.encode())
    r = recv_until(s, marker)
    show('S->C ' + label, r)
    for e in expect:
        assert e in r, label + ' missing ' + e
    return r

ask('XEP-0199 ping', "<iq type='get' id='p1'><ping xmlns='urn:xmpp:ping'/></iq>",
    "id='p1'", "type='result'", "id='p1'")
ask('XEP-0030 disco#info', "<iq type='get' id='d1'><query xmlns='http://jabber.org/protocol/disco#info'/></iq>",
    "id='d1'", "type='result'", "category='server'", "urn:xmpp:ping")
ask('XEP-0092 version', "<iq type='get' id='v1'><query xmlns='jabber:iq:version'/></iq>",
    "id='v1'", "npl-messages", "0.1.0")
ask('XEP-0012 last', "<iq type='get' id='l1'><query xmlns='jabber:iq:last'/></iq>",
    "id='l1'", "seconds='0'")
ask('XEP-0202 time', "<iq type='get' id='t1'><time xmlns='urn:xmpp:time'/></iq>",
    "id='t1'", "<tzo>+00:00</tzo>", "<utc>")
# 未知 IQ 回 feature-not-implemented，会话保持 bound
ask('unknown IQ', "<iq type='get' id='u1'><foo xmlns='urn:x'/></iq>",
    'feature-not-implemented', "id='u1'")
# 之后仍能正常发消息（会话未断）
s.sendall(b"<message to='nobody@localhost' id='z1'><body>still bound</body></message>")
r = recv_until(s, 'recipient-unavailable')
show('S->C still bound', r)
assert 'recipient-unavailable' in r
s.close()
print('iq-features flow: ping/disco/version/last/time + unknown IQ error (asserted)')
PYEOF

if ! python3 "$PY" > "$TRANSCRIPT" 2>&1; then
  cat "$TRANSCRIPT"; echo "FAIL IQ 特性断言未通过"; cat "$LOG"; exit 1
fi
cat "$TRANSCRIPT"
echo "iq-features demo passed"
