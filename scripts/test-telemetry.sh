#!/bin/sh
# T-TELE-001/011 用例验证：c2s 指标 + 日志脱敏（TC-TELE-026, TC-E2E-014）。
set -eu
cd "$(dirname "$0")/.."
TMP="${TMPDIR:-/tmp}"
PORT=${MESSAGES_XMPP_PORT:-52222}
HTTP=${MESSAGES_HTTP_PORT:-18087}
lsof -ti:"$PORT" 2>/dev/null | xargs kill -9 2>/dev/null || true
lsof -ti:"$HTTP" 2>/dev/null | xargs kill -9 2>/dev/null || true
DB="$TMP/messages-tele-$$.db"
LOG="$TMP/messages-tele-$$.log"
PY="$TMP/messages-tele-$$.py"
rm -f "$DB" "$LOG" "$PY"
cleanup() {
  [ -n "${PID:-}" ] && pkill -P "$PID" 2>/dev/null || true
  [ -n "${PID:-}" ] && kill "$PID" 2>/dev/null || true
  [ -n "${PID:-}" ] && wait "$PID" 2>/dev/null || true
  if command -v lsof >/dev/null 2>&1; then
    for p in $(lsof -t -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null); do kill "$p" 2>/dev/null || true; done
  fi
  rm -f "$DB" "$PY"
}
trap cleanup EXIT INT TERM

MESSAGES_DB_DSN="$DB" npl run messages admin add-user alice --password s3cret >/dev/null
MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 MESSAGES_XMPP_PORT="$PORT" \
MESSAGES_HTTP_PORT="$HTTP" MESSAGES_ALLOW_PLAINTEXT=1 MESSAGES_DB_DSN="$DB" \
  npl run messages serve > "$LOG" 2>&1 &
PID=$!
i=0; while [ "$i" -lt 40 ]; do curl -sf "http://127.0.0.1:$HTTP/healthz" >/dev/null 2>&1 && break; i=$((i+1)); sleep 0.5; done
[ "$i" -lt 40 ] || { echo "FAIL serve"; cat "$LOG"; exit 1; }

cat > "$PY" <<PYEOF
import socket, base64, time, subprocess, sys
PORT=$PORT
def recv_until(s, m, t=3):
    s.settimeout(t); b=b''
    try:
        while m.encode() not in b:
            d=s.recv(4096)
            if not d: break
            b+=d
    except socket.timeout: pass
    return b.decode('utf-8','replace')
def metrics():
    o=subprocess.run(['curl','-s','http://127.0.0.1:$HTTP/metrics'],capture_output=True,text=True).stdout
    return {l.split()[0]:int(l.split()[1]) for l in o.split('\n') if l.startswith('xmpp_')}
# 基线
base=metrics()
assert base.get('xmpp_connections',0)==0 and base.get('xmpp_stanzas_total',0)==0, base
s=socket.create_connection(('127.0.0.1',PORT),timeout=3)
s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
recv_until(s,'<stream:features>')
cred=base64.b64encode(b'\x00alice\x00s3cret').decode()
s.sendall(("<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>"+cred+"</auth>").encode())
recv_until(s,'<success')
s.sendall(b"<?xml version='1.0'?><stream:stream to='localhost' version='1.0' xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>")
recv_until(s,'<stream:features>')
s.sendall(b"<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>")
recv_until(s,'<jid>')
s.sendall(b"<message to='alice@localhost' type='chat' id='m1'><body>secret-body-xyz</body></message>")
time.sleep(0.3)
m=metrics()
assert m.get('xmpp_connections')==1, ('TC-TELE-026 connections',m)
assert m.get('xmpp_stanzas_total')>=3, ('TC-TELE-026 stanzas',m)
s.close()
time.sleep(0.5)
m2=metrics()
assert m2.get('xmpp_connections')==0, ('TC-TELE-026 after close',m2)
print('telemetry metrics asserted')
PYEOF
python3 "$PY" || { echo "FAIL telemetry assertions"; cat "$LOG"; exit 1; }

# TC-E2E-014 日志脱敏：正文与口令不出现
for needle in 'secret-body-xyz' 's3cret'; do
  if grep -q "$needle" "$LOG"; then echo "FAIL log leak: $needle"; cat "$LOG"; exit 1; fi
done
echo "log desensitization asserted"
echo "telemetry tests passed"
