#!/bin/sh
# I2 可见 demo：STARTTLS + 加密通道下两人互发消息（T-CONN-004 / T-CONN-009）。
# 真实起 messages serve 进程 + openssl s_client 握手验证 + 两个 TLS 客户端。
set -eu
cd "$(dirname "$0")/.."

TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52225}
HTTP=${MESSAGES_HTTP_PORT:-18090}
CONTROL=${MESSAGES_CONTROL_PORT:-18190}
DB="$TMP/messages-tls-login-$$.db"
LOG="$TMP/messages-tls-login-$$.log"
CERT="$TMP/messages-tls-login-$$.crt"
KEY="$TMP/messages-tls-login-$$.key"
PY="$TMP/messages-tls-login-$$.py"
TRANSCRIPT="$TMP/messages-tls-login-transcript-$$.txt"
rm -f "$DB" "$LOG" "$CERT" "$KEY" "$PY" "$TRANSCRIPT"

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
  rm -f "$DB" "$LOG" "$CERT" "$KEY" "$PY"
}
trap cleanup EXIT INT TERM

echo "== 生成自签证书 =="
openssl req -x509 -newkey rsa:2048 -nodes -keyout "$KEY" -out "$CERT" \
  -days 2 -subj '/CN=localhost' >/dev/null 2>&1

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
echo "== 启动 serve（强制 STARTTLS）=="
MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 \
MESSAGES_XMPP_PORT="$PORT" MESSAGES_HTTP_PORT="$HTTP" MESSAGES_CONTROL_PORT="$CONTROL" \
MESSAGES_TLS_CERT_FILE="$CERT" MESSAGES_TLS_KEY_FILE="$KEY" \
MESSAGES_ALLOW_PLAINTEXT=1 \
MESSAGES_DB_DSN="$DB" \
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
import socket, base64, hashlib, hmac, os, re, ssl, sys, time
PORT = $PORT
HOST = '127.0.0.1'
CTX = ssl.create_default_context()
CTX.check_hostname = False
CTX.verify_mode = ssl.CERT_NONE
CTX12 = ssl.create_default_context()
CTX12.check_hostname = False
CTX12.verify_mode = ssl.CERT_NONE
CTX12.maximum_version = ssl.TLSVersion.TLSv1_2

def show(label, data): print(label + ': ' + data.strip())

def recv_until(s, marker, timeout=5):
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
    s = socket.create_connection((HOST, PORT), timeout=5)
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    h = recv_until(s, '<stream:features>')
    assert '<starttls' in h and '<required' in h, 'TC-CONN-021 STARTTLS required advertised'
    return s, h

def starttls(s, ctx=CTX):
    s.sendall(b"<starttls xmlns='urn:ietf:params:xml:ns:xmpp-tls'/>")
    p = recv_until(s, '<proceed')
    assert '<proceed' in p, 'TC-CONN-021 proceed'
    t = ctx.wrap_socket(s, server_hostname='localhost')
    # RFC 6120：TLS 握手后客户端先发新流头，服务端再回新流头 + features。
    t.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    return t, recv_until(t, '<stream:features>')

def auth(s, u, p):
    cred = base64.b64encode(('\\x00'+u+'\\x00'+p).encode()).decode()
    s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>"+cred+"</auth>").encode())
    return recv_until(s, '<success')


def scram_auth(s, u, p):
    """SCRAM-SHA-256 客户端（RFC 7677），校验 ServerSignature v=。"""
    cn = base64.b64encode(os.urandom(18)).decode()
    cf = 'n,,n=' + u + ',r=' + cn
    s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='SCRAM-SHA-256'>"
               + base64.b64encode(cf.encode()).decode() + "</auth>").encode())
    ch = recv_until(s, '</challenge>')
    assert '<challenge' in ch, 'SCRAM server-first challenge'
    sf = base64.b64decode(re.search(r'<challenge[^>]*>([^<]+)</challenge>', ch).group(1)).decode()
    kv = dict(x.split('=', 1) for x in sf.split(','))
    salt = base64.b64decode(kv['s']); it = int(kv['i']); nonce = kv['r']
    salted = hashlib.pbkdf2_hmac('sha256', p.encode(), salt, it)
    ck = hmac.new(salted, b'Client Key', hashlib.sha256).digest()
    sk = hashlib.sha256(ck).digest()
    srvk = hmac.new(salted, b'Server Key', hashlib.sha256).digest()
    cfwo = 'c=' + base64.b64encode(b'y,,').decode() + ',r=' + nonce
    am = cf.split(',', 2)[2] + ',' + sf + ',' + cfwo
    proof = bytes(a ^ b for a, b in zip(ck, hmac.new(sk, am.encode(), hashlib.sha256).digest()))
    s.sendall(("<response xmlns='urn:ietf:params:xml:ns:xmpp-sasl'>"
               + base64.b64encode((cfwo + ',p=' + base64.b64encode(proof).decode()).encode()).decode()
               + "</response>").encode())
    su = recv_until(s, '</success>')
    v = base64.b64decode(re.search(r'<success[^>]*>([^<]+)</success>', su).group(1)).decode()
    expected = 'v=' + base64.b64encode(hmac.new(srvk, am.encode(), hashlib.sha256).digest()).decode()
    assert v == expected, 'TC-E2E-021 SCRAM ServerSignature mismatch'
    return su


def scram_plus_auth(s, u, p):
    """SCRAM-SHA-256-PLUS / tls-server-end-point (RFC 5802/5929)。"""
    cb = hashlib.sha256(s.getpeercert(binary_form=True)).digest()
    cn = base64.b64encode(os.urandom(18)).decode()
    gs2 = 'p=tls-server-end-point,,'
    cf = gs2 + 'n=' + u + ',r=' + cn
    s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='SCRAM-SHA-256-PLUS'>"
               + base64.b64encode(cf.encode()).decode() + "</auth>").encode())
    ch = recv_until(s, '</challenge>')
    assert '<challenge' in ch, 'SCRAM-PLUS server-first challenge'
    sf = base64.b64decode(re.search(r'<challenge[^>]*>([^<]+)</challenge>', ch).group(1)).decode()
    kv = dict(x.split('=', 1) for x in sf.split(','))
    salt = base64.b64decode(kv['s']); it = int(kv['i']); nonce = kv['r']
    salted = hashlib.pbkdf2_hmac('sha256', p.encode(), salt, it)
    ck = hmac.new(salted, b'Client Key', hashlib.sha256).digest()
    sk = hashlib.sha256(ck).digest()
    srvk = hmac.new(salted, b'Server Key', hashlib.sha256).digest()
    cbind = gs2 + 'ssl-server-end-point=' + base64.b64encode(cb).decode()
    cfwo = 'c=' + base64.b64encode(cbind.encode()).decode() + ',r=' + nonce
    am = cf.split(',', 2)[2] + ',' + sf + ',' + cfwo
    proof = bytes(a ^ b for a, b in zip(ck, hmac.new(sk, am.encode(), hashlib.sha256).digest()))
    s.sendall(("<response xmlns='urn:ietf:params:xml:ns:xmpp-sasl'>"
               + base64.b64encode((cfwo + ',p=' + base64.b64encode(proof).decode()).encode()).decode()
               + "</response>").encode())
    su = recv_until(s, '</success>')
    v = base64.b64decode(re.search(r'<success[^>]*>([^<]+)</success>', su).group(1)).decode()
    assert v == 'v=' + base64.b64encode(hmac.new(srvk, am.encode(), hashlib.sha256).digest()).decode(), 'SCRAM-PLUS v='
    return su

def bind(s):
    s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
    recv_until(s, '<stream:features>')
    s.sendall(b"<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>")
    return recv_until(s, '<jid>')

# --- 非 TLS 直接 SASL 必须被拒绝（T-CONN-009 / TC-CONN-040）---
plain, h = connect()
plain.sendall(b"<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>AGFsaWNlAHMzY3JldA==</auth>")
rej = recv_until(plain, 'policy-violation')
show('S->C plaintext SASL', rej)
assert 'policy-violation' in rej, 'TC-CONN-040 plaintext SASL must be rejected'
plain.close()

# --- alice STARTTLS 登录 ---
a, h1 = connect()
show('S->C1 pre-tls features', h1)
a, f1 = starttls(a)
show('S->C1 TLS stream', f1 + ' [TLS %s / %s]' % (a.version(), a.cipher()[0]))
assert 'SCRAM-SHA-256' in f1 and 'PLAIN' in f1, 'TLS 后应广播 SASL mechanisms（SCRAM 优先）'
ok1 = scram_auth(a, 'alice', 's3cret')
show('S->C1 SCRAM-SHA-256 auth (TLS)', ok1)
assert '<success' in ok1, 'alice TLS auth'
jid_a = bind(a)
show('S->C1 bind', jid_a)

# --- bob STARTTLS 登录 ---
b, h2 = connect()
b, f2 = starttls(b)
assert '<success' in auth(b, 'bob', 'hunter2'), 'bob TLS auth'
jid_b = bind(b)
show('S->C2 bind', jid_b)

# --- 加密通道内互发消息 ---
a.sendall("<message to='bob@localhost' type='chat' id='t1'><body>encrypted hello</body></message>".encode())
got = recv_until(b, 'encrypted hello')
show('S->C2 message id=t1 (over TLS)', got)
assert '<body>encrypted hello</body>' in got and "from='alice@localhost/" in got
b.sendall("<message to='alice@localhost' type='chat' id='t2'><body>encrypted reply</body></message>".encode())
got2 = recv_until(a, 'encrypted reply')
show('S->C1 message id=t2 (over TLS)', got2)
assert '<body>encrypted reply</body>' in got2 and "from='bob@localhost/" in got2
# --- SCRAM-SHA-256-PLUS / tls-server-end-point（TLS 1.2，TC-XMPP-078 / TC-ENC-015）---
c, h3 = connect()
c, f3 = starttls(c, CTX12)
assert 'SCRAM-SHA-256-PLUS' in f3, 'PLUS mechanism advertised'
ok3 = scram_plus_auth(c, 'alice', 's3cret')
show('S->C3 SCRAM-SHA-256-PLUS auth', ok3)
jid_c = bind(c)
show('S->C3 PLUS bind', jid_c)
assert '<jid>' in jid_c

a.close(); b.close(); c.close()
print('tls flow: STARTTLS -> SCRAM-SHA-256/PLUS/PLAIN -> bind -> alice/bob messages (encrypted)')
PYEOF

echo "== openssl s_client -starttls xmpp 握手 =="
HANDSHAKE=$(printf '' | openssl s_client -starttls xmpp -connect "127.0.0.1:$PORT" -servername localhost 2>&1 || true)
echo "$HANDSHAKE" | grep -E 'Protocol|Cipher|subject=' | head -5
echo "$HANDSHAKE" | grep -q 'Protocol' || { echo "FAIL openssl 握手未成功"; cat "$LOG"; exit 1; }

if ! python3 "$PY" > "$TRANSCRIPT" 2>&1; then
  cat "$TRANSCRIPT"; echo "FAIL TLS 登录/收发断言未通过"; cat "$LOG"; exit 1
fi
cat "$TRANSCRIPT"
echo "tls-login demo passed"
