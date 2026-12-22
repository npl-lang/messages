#!/bin/sh
# 依次跑全部可见 demo（I1 回归 + I2 特性）。
set -eu
cd "$(dirname "$0")/.."
for s in two-user-demo.sh tls-login-demo.sh offline-mam-demo.sh iq-features-demo.sh; do
  echo "===== $s ====="
  sh "scripts/$s"
done
echo "all demos passed"
