#!/bin/sh
# 通用 XMPP 客户端互通 demo：两个真实 slixmpp 客户端经 STARTTLS 登录并互发消息。
# 依赖：python3 -m pip install slixmpp（仅本 demo 需要，不纳入 pr-gate）。
set -eu
cd "$(dirname "$0")/.."

if ! python3 -c 'import slixmpp' >/dev/null 2>&1; then
  echo "需要 slixmpp：python3 -m pip install slixmpp"; exit 1
fi

TMP="${TMPDIR:-/tmp}"
PY="$TMP/messages-xmpp-client-$$.py"
SETUP="$TMP/messages-xmpp-client-setup-$$.sh"
trap 'rm -f "$PY" "$SETUP"' EXIT INT TERM

cat > "$PY" <<'PYEOF'
import asyncio, os, ssl, sys
import slixmpp
PORT = int(os.environ.get('PORT', '52239'))
ctx = ssl.create_default_context(); ctx.check_hostname = False; ctx.verify_mode = ssl.CERT_NONE

class Client(slixmpp.ClientXMPP):
    def __init__(self, jid, pwd):
        super().__init__(jid, pwd, ssl_context=ctx)
        self.ready = asyncio.Event(); self.inbox = []
        self.add_event_handler('session_start', lambda e: self.ready.set())
        self.add_event_handler('message', self.on_message)
        self.force_starttls = True; self.disable_starttls = False; self.use_ssl = False
    def on_message(self, msg):
        if msg['type'] in ('chat', 'normal'):
            self.inbox.append(msg['body'])
            print('RECV %s <- %s : %s' % (self.boundjid.bare, msg['from'], msg['body']), flush=True)

async def main():
    a = Client('alice@localhost', 's3cret')
    b = Client('bob@localhost', 'hunter2')
    a.connect(host='127.0.0.1', port=PORT)
    b.connect(host='127.0.0.1', port=PORT)
    await asyncio.wait_for(asyncio.gather(a.ready.wait(), b.ready.wait()), timeout=20)
    print('BOTH LOGGED IN: %s , %s' % (a.boundjid, b.boundjid), flush=True)
    await asyncio.sleep(0.5)
    a.send_message(mto='bob@localhost', mbody='hello from real client', mtype='chat')
    await asyncio.sleep(1.5)
    assert any('hello from real client' in x for x in b.inbox), 'bob did not receive'
    print('OK alice -> bob', flush=True)
    b.send_message(mto='alice@localhost', mbody='hi from real client', mtype='chat')
    await asyncio.sleep(1.5)
    assert any('hi from real client' in x for x in a.inbox), 'alice did not receive'
    print('OK bob -> alice', flush=True)
    a.abort(); b.abort()
    return 0
sys.exit(asyncio.run(main()))
PYEOF

cat > "$SETUP" <<'SHEOF'
#!/bin/sh
set -eu
MESSAGES_DB_DSN="$DB" npl run messages admin add-user alice --password s3cret >/dev/null
MESSAGES_DB_DSN="$DB" npl run messages admin add-user bob --password hunter2 >/dev/null
python3 "$1"
SHEOF

sh scripts/with-server.sh --tls --port 52239 --http 18108 --control 18109 sh "$SETUP" "$PY"
echo "xmpp-client demo passed"
