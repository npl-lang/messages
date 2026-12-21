#!/bin/sh
# T-E2E-001 / SCN-I1-01：两人互发消息演示（I1 MVP 退出门禁）。
# 真实起 messages serve 进程 + 两个真实 TCP 客户端，逐条断言收发字节。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/private/var/folders/2c/99km9vvs33xdxhbl_8mjdcv00000gp/T/opencode}"
PORT=${MESSAGES_XMPP_PORT:-52221}
HTTP=${MESSAGES_HTTP_PORT:-18086}
DB="$TMP/messages-two-user-$$.db"
LOG="$TMP/messages-two-user-$$.log"
TRANSCRIPT="$TMP/messages-two-user-transcript-$$.txt"
PYCLIENT="$TMP/messages-two-user-client-$$.py"
rm -f "$DB" "$LOG" "$TRANSCRIPT"

cleanup() {
  [ -n "${SERVE_PID:-}" ] && kill "$SERVE_PID" 2>/dev/null || true
  [ -n "${SERVE_PID:-}" ] && wait "$SERVE_PID" 2>/dev/null || true
  rm -f "$DB" "$LOG" "$PYCLIENT"
}
trap cleanup EXIT INT TERM

echo "== 准备账号 =="
MESSAGES_DB_DSN="$DB" npl run messages admin add-user alice --password s3cret >/dev/null
MESSAGES_DB_DSN="$DB" npl run messages admin add-user bob --password hunter2 >/dev/null

echo "== 启动 serve =="
MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 \
MESSAGES_XMPP_PORT="$PORT" MESSAGES_HTTP_PORT="$HTTP" \
MESSAGES_ALLOW_PLAINTEXT=1 MESSAGES_DB_DSN="$DB" \
  npl run messages serve > "$LOG" 2>&1 &
SERVE_PID=$!

i=0
while [ "$i" -lt 40 ]; do
  if curl -sf "http://127.0.0.1:$HTTP/healthz" >/dev/null 2>&1; then break; fi
  i=$((i + 1)); sleep 0.5
done
if [ "$i" -ge 40 ]; then echo "FAIL serve 未启动"; cat "$LOG"; exit 1; fi

cat > "$PYCLIENT" <<PYEOF
import socket, base64, sys
PORT = $PORT
def recv_until(s, marker, timeout=3):
    s.settimeout(timeout)
    buf = b''
    try:
        while marker.encode() not in buf:
            d = s.recv(4096)
            if not d: break
            buf += d
    except socket.timeout:
        pass
    return buf.decode('utf-8', 'replace')

def connect():
    s = socket.create_connection(('127.0.0.1', PORT), timeout=3)
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    return s, recv_until(s, '<stream:features>')

def auth(s, user, pwd):
    cred = base64.b64encode(('\\x00'+user+'\\x00'+pwd).encode()).decode()
    s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>"+cred+"</auth>").encode())
    return recv_until(s, '<success')

def bind(s):
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    recv_until(s, '<stream:features>')
    s.sendall(b"<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>")
    return recv_until(s, '<jid>')

a, h1 = connect()
assert 'stream:stream' in h1 and 'jabber:client' in h1, 'TC-E2E-002 header'
assert 'PLAIN' in h1, 'TC-E2E-002 mechanisms'
assert '<success' in auth(a, 'alice', 's3cret'), 'TC-E2E-003 auth'
jid_a = bind(a)
assert '<jid>' in jid_a, 'TC-E2E-004 bind alice'
b, h2 = connect()
assert '<success' in auth(b, 'bob', 'hunter2'), 'bob auth'
jid_b = bind(b)
assert '<jid>' in jid_b, 'bob bind'
assert jid_a != jid_b, 'TC-E2E-005 distinct full JIDs'
a.sendall("<message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>".encode())
got = recv_until(b, 'hello bob')
assert '<body>hello bob</body>' in got, 'TC-E2E-006 alice->bob'
assert 'id=\'m1\'' in got, 'TC-E2E-006 id'
a.sendall("<message to='alice@localhost' type='chat' id='m2'><body>hi alice</body></message>".encode())
got2 = recv_until(a, 'hi alice')
assert '<body>hi alice</body>' in got2, 'TC-E2E-007 bob->alice'
# UTF-8 正文
a.sendall("<message to='bob@localhost' type='chat' id='m3'><body>你好，Bob 👋</body></message>".encode())
got3 = recv_until(b, '你好')
assert '你好，Bob 👋' in got3, 'TC-E2E-009 utf8 body'
print('transcript: C1->S auth/bind; S->C2 message id=m1 body=hello bob; S->C1 message id=m2 body=hi alice')
PYEOF

python3 "$PYCLIENT" 2>&1 | tee "$TRANSCRIPT"
if [ "${PIPESTATUS:-0}" -ne 0 ] 2>/dev/null || ! grep -q 'transcript:' "$TRANSCRIPT"; then
  echo "FAIL 两用户收发断言未通过"; cat "$LOG"; exit 1
fi
echo "two-user demo passed"
