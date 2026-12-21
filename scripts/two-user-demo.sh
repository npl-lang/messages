#!/bin/sh
# T-E2E-001 / SCN-I1-01：两人互发消息演示（I1 MVP 退出门禁）。
# 真实起 messages serve 进程 + 两个真实 TCP 客户端，逐条断言并打印收发字节。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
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
  # 自己的 serve 进程必须存活：避免端口被遗留进程占用时 healthz 由旧进程应答。
  if ! kill -0 "$SERVE_PID" 2>/dev/null; then
    echo "FAIL 本次 serve 进程已退出（端口可能被占用）"; cat "$LOG"; exit 1
  fi
  if curl -sf "http://127.0.0.1:$HTTP/healthz" >/dev/null 2>&1; then break; fi
  i=$((i + 1)); sleep 0.5
done
if [ "$i" -ge 40 ]; then echo "FAIL serve 未启动"; cat "$LOG"; exit 1; fi

cat > "$PYCLIENT" <<PYEOF
import socket, base64, sys
PORT = $PORT

def show(label, data):
    print(label + ': ' + data.strip())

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

def recv_auth(s, timeout=3):
    s.settimeout(timeout)
    buf = b''
    try:
        while b'<success' not in buf and b'<failure' not in buf:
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
    return recv_auth(s)

def bind(s):
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    recv_until(s, '<stream:features>')
    s.sendall(b"<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>")
    return recv_until(s, '<jid>')

# --- TC-E2E-011：错误口令必须被拒绝 ---
c, hc = connect()
bad = auth(c, 'alice', 'wrong-password')
show('C3->S auth (wrong password)', "<auth mechanism='PLAIN'>...</auth>")
show('S->C3', bad)
assert '<failure' in bad and 'not-authorized' in bad, 'TC-E2E-011 wrong password'
c.close()

# --- alice 登录 ---
a, h1 = connect()
show('S->C1 stream header/features', h1)
assert 'stream:stream' in h1 and 'jabber:client' in h1, 'TC-E2E-002 header'
assert 'PLAIN' in h1, 'TC-E2E-002 mechanisms'
ok1 = auth(a, 'alice', 's3cret')
show('S->C1 auth', ok1)
assert '<success' in ok1, 'TC-E2E-003 auth'
jid_a = bind(a)
show('S->C1 bind', jid_a)
assert '<jid>' in jid_a, 'TC-E2E-004 bind alice'

# --- bob 登录 ---
b, h2 = connect()
show('S->C2 stream header/features', h2)
ok2 = auth(b, 'bob', 'hunter2')
show('S->C2 auth', ok2)
assert '<success' in ok2, 'TC-E2E-003 bob auth'
jid_b = bind(b)
show('S->C2 bind', jid_b)
assert '<jid>' in jid_b, 'bob bind'
assert jid_a != jid_b, 'TC-E2E-005 distinct full JIDs'

# --- alice -> bob（bob 此后再未发送任何字节，空闲接收方） ---
a.sendall("<message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>".encode())
show('C1->S message id=m1', "<message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>")
got = recv_until(b, 'hello bob')
show('S->C2 message id=m1', got)
assert '<body>hello bob</body>' in got, 'TC-E2E-006 alice->bob'
assert "id='m1'" in got, 'TC-E2E-006 id'
assert "from='alice@localhost/" in got, 'TC-E2E-008 from rewritten to sender full JID'
assert "to='bob@localhost/" in got, 'TC-E2E-008 to rewritten to recipient full JID'

# --- bob -> alice（真实回复，不是 alice 自环） ---
b.sendall("<message to='alice@localhost' type='chat' id='m2'><body>hi alice</body></message>".encode())
show('C2->S message id=m2', "<message to='alice@localhost' type='chat' id='m2'><body>hi alice</body></message>")
got2 = recv_until(a, 'hi alice')
show('S->C1 message id=m2', got2)
assert '<body>hi alice</body>' in got2, 'TC-E2E-007 bob->alice'
assert "id='m2'" in got2, 'TC-E2E-007 id'
assert "from='bob@localhost/" in got2, 'TC-E2E-007 reply comes from bob'
assert "to='alice@localhost/" in got2, 'TC-E2E-008 to rewritten'

# --- UTF-8 正文 ---
a.sendall("<message to='bob@localhost' type='chat' id='m3'><body>你好，Bob 👋</body></message>".encode())
show('C1->S message id=m3', "<message to='bob@localhost' type='chat' id='m3'><body>你好，Bob 👋</body></message>")
got3 = recv_until(b, '你好')
show('S->C2 message id=m3', got3)
assert '你好，Bob 👋' in got3, 'TC-E2E-009 utf8 body'

print('flow: alice -> bob -> alice (bytes asserted)')
PYEOF

if ! python3 "$PYCLIENT" > "$TRANSCRIPT" 2>&1; then
  cat "$TRANSCRIPT"
  echo "FAIL 两用户收发断言未通过"
  cat "$LOG"
  exit 1
fi
cat "$TRANSCRIPT"
echo "two-user demo passed"
