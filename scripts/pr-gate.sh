#!/bin/sh
# T-CI-004 PR 必跑门禁（TC-CI-022）：静态门禁 + 文档一致性 + 两人互发消息演示。
set -eu
cd "$(dirname "$0")/.."

echo "== PR gate =="
sh scripts/check.sh
sh scripts/doc-consistency.sh
sh scripts/check-manifest.sh
sh scripts/check-pkg-discipline.sh
sh scripts/two-user-demo.sh
sh scripts/tls-login-demo.sh
sh scripts/offline-mam-demo.sh
sh scripts/iq-features-demo.sh
sh scripts/test-shutdown.sh
echo "pr gate passed"
