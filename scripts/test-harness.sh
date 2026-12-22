#!/bin/sh
# T-TEST-003 E2E harness 验证（TC-TEST-022）
set -eu
cd "$(dirname "$0")/.."
lsof -ti:52224 2>/dev/null | xargs kill -9 2>/dev/null || true
lsof -ti:18089 2>/dev/null | xargs kill -9 2>/dev/null || true
PROBE="tests/e2e/harness-probe.scm"
cp scripts/test-harness-probe.scm "$PROBE"
trap 'rm -f "$PROBE"' EXIT INT TERM
npl run "$PROBE"
echo "harness tests passed"
