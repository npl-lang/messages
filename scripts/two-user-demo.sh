#!/bin/sh
# T-E2E-001 / SCN-I1-01..06：两人互发消息演示 + I1 负例组（退出门禁）。
# 真实起 messages serve 进程 + 真实 TCP 客户端，逐条断言并打印收发字节。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52221}
HTTP=${MESSAGES_HTTP_PORT:-18086}
CONTROL=${MESSAGES_CONTROL_PORT:-18186}
DB="$TMP/messages-two-user-$$.db"
LOG="$TMP/messages-two-user-$$.log"
TRANSCRIPT="$TMP/messages-two-user-transcript-$$.txt"
PYCLIENT="$TMP/messages-two-user-client-$$.py"
rm -f "$DB" "$LOG" "$TRANSCRIPT"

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
    for p in $(lsof -t -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null); do
      kill "$p" 2>/dev/null || true
    done
  fi
  rm -f "$DB" "$LOG" "$PYCLIENT"
}
trap cleanup EXIT INT TERM

echo "== 准备账号 =="
MESSAGES_DB_DSN="$DB" npl run messages admin add-user alice --password s3cret >/dev/null
MESSAGES_DB_DSN="$DB" npl run messages admin add-user bob --password hunter2 >/dev/null

echo "== 启动 serve =="
# 端口必须先空闲：否则 healthz 可能由遗留进程应答，导致假通过。
python3 - "$PORT" "$HTTP" "$CONTROL" <<'PY'
import socket, sys
for p in sys.argv[1:]:
    x = socket.socket(); x.settimeout(0.3)
    if x.connect_ex(('127.0.0.1', int(p))) == 0:
        print('FAIL 端口已被占用（遗留 serve）: ' + p); sys.exit(1)
PY
MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 \
MESSAGES_XMPP_PORT="$PORT" MESSAGES_HTTP_PORT="$HTTP" MESSAGES_CONTROL_PORT="$CONTROL" \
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
import socket, base64, sys, time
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

def expect_stream_error(label, payload, condition):
    s, _ = connect()
    s.sendall(payload)
    s.settimeout(3)
    buf = b''
    try:
        while b'</stream:stream>' not in buf:
            d = s.recv(4096)
            if not d: break
            buf += d
    except socket.timeout:
        pass
    out = buf.decode('utf-8', 'replace')
    show('S->Cx ' + label, out)
    assert '<stream:error>' in out and condition in out, label + ' expected ' + condition
    assert '</stream:stream>' in out, label + ' expected stream close'
    s.settimeout(2)
    try:
        assert s.recv(4096) == b'', label + ' connection should be closed'
    except socket.timeout:
        raise AssertionError(label + ' connection was not closed')
    s.close()

# --- SCN-I1-02 / TC-E2E-011：错误口令必须被拒绝 ---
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

# --- alice -> bob（bob 此后再未发送任何字节，空闲接收方 / TC-CONN-053） ---
a.sendall("<message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>".encode())
show('C1->S message id=m1', "<message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>")
t0 = time.time()
got = recv_until(b, 'hello bob')
latency = time.time() - t0
show('S->C2 message id=m1', got)
assert '<body>hello bob</body>' in got, 'TC-E2E-006 alice->bob'
assert "id='m1'" in got, 'TC-E2E-006 id'
assert "from='alice@localhost/" in got, 'TC-E2E-008 from rewritten to sender full JID'
assert "to='bob@localhost/" in got, 'TC-E2E-008 to rewritten to recipient full JID'
assert latency < 0.5, 'TC-CONN-053 idle receiver latency %.3fs' % latency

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

# --- SCN-I1-03 / TC-E2E-012：发往不存在/离线本地 JID ---
a.sendall("<message to='carol@localhost' type='chat' id='m4'><body>anyone?</body></message>".encode())
show('C1->S message id=m4', "<message to='carol@localhost' type='chat' id='m4'><body>anyone?</body></message>")
err12 = recv_until(a, 'recipient-unavailable')
show('S->C1 error id=m4', err12)
assert '<error' in err12 and 'recipient-unavailable' in err12, 'TC-E2E-012 recipient-unavailable'
assert "type='wait'" in err12, 'TC-E2E-012 error type wait'

# --- SCN-I1-06 / TC-E2E-015：流关闭后重连，旧会话不残留 ---
a.sendall(b'</stream:stream>')
close_resp = recv_until(a, '</stream:stream>')
show('S->C1 stream close', close_resp)
assert '</stream:stream>' in close_resp, 'TC-E2E-015 stream close reply'
a.close()
a2, h3 = connect()
assert '<success' in auth(a2, 'alice', 's3cret'), 'TC-E2E-015 reconnect auth'
jid_a2 = bind(a2)
show('S->C1 reconnect bind', jid_a2)
assert '<jid>' in jid_a2 and jid_a2 != jid_a, 'TC-E2E-015 new full JID'
b.sendall("<message to='alice@localhost' type='chat' id='m5'><body>after reconnect</body></message>".encode())
show('C2->S message id=m5', "<message to='alice@localhost' type='chat' id='m5'><body>after reconnect</body></message>")
got5 = recv_until(a2, 'after reconnect')
show('S->C1 message id=m5', got5)
assert '<body>after reconnect</body>' in got5, 'TC-E2E-015 only new session receives'
assert "from='bob@localhost/" in got5, 'TC-E2E-015 from bob'
a2.close()

# --- SCN-I1-04 / TC-E2E-010：未认证先发 stanza ---
expect_stream_error('unauthenticated stanza',
                    b"<message to='bob@localhost'><body>early</body></message>",
                    'not-authorized')

# --- SCN-I1-05 / TC-E2E-013：四类畸形输入，断开且服务存活 ---
expect_stream_error('DTD', b'<!DOCTYPE x>', 'dtd-forbidden')
expect_stream_error('depth 33', b'<a>' * 33 + b'</a>' * 33, 'depth-limit')
expect_stream_error('oversize stanza',
                    b'<message><body>' + b'x' * 65536 + b'</body></message>',
                    'stanza-too-large')
expect_stream_error('invalid utf8', b'\xff', 'invalid-utf8')

# 服务仍存活：新连接能完成认证
probe, _ = connect()
assert '<success' in auth(probe, 'bob', 'hunter2'), 'TC-E2E-013 service alive after attacks'
probe.close()

print('flow: alice -> bob -> alice + 6 negative scenarios (bytes asserted)')
PYEOF

if ! python3 "$PYCLIENT" > "$TRANSCRIPT" 2>&1; then
  cat "$TRANSCRIPT"
  echo "FAIL 两用户收发/负例断言未通过"
  cat "$LOG"
  exit 1
fi
cat "$TRANSCRIPT"

# --- TC-E2E-014：日志脱敏与 c2s 指标 ---
if grep -qE 'hello bob|hi alice|s3cret|hunter2|after reconnect' "$LOG"; then
  echo "FAIL TC-E2E-014 日志中出现消息正文或口令"; exit 1
fi
METRICS=$(curl -sf "http://127.0.0.1:$HTTP/metrics")
echo "$METRICS" | grep -q 'xmpp_connections' || { echo "FAIL 缺少 xmpp_connections"; exit 1; }
echo "$METRICS" | grep -q 'xmpp_stanzas_total' || { echo "FAIL 缺少 xmpp_stanzas_total"; exit 1; }
echo "TC-E2E-014 log/metrics asserted"

echo "two-user demo passed"
