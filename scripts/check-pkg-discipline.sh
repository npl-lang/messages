#!/bin/sh
# T-CI-003 pkg 纪律检查（TC-CI-004）：校验 package.lock 与 package.meta 一致、resolve 可复现。
set -eu
cd "$(dirname "$0")/.."
TMP="${TMPDIR:-/tmp}"
SNAP="$TMP/messages-pkg-snap-$$.txt"
trap 'rm -f "$SNAP"' EXIT INT TERM

echo "== T-CI-003 pkg 纪律检查 =="
find . -name package.lock -not -path './.git/*' | sort | xargs -I{} sh -c 'echo "{} $(cat {})"' > "$SNAP"

npl pkg resolve
npl pkg check

find . -name package.lock -not -path './.git/*' | sort | xargs -I{} sh -c 'echo "{} $(cat {})"' > "$SNAP.after"
if diff -q "$SNAP" "$SNAP.after" >/dev/null; then
  echo "PASS  TC-CI-004 resolve reproducible (no lock drift)"
else
  echo "FAIL  TC-CI-004 resolve changed package.lock"
  diff "$SNAP" "$SNAP.after" || true
  exit 1
fi
echo "pkg discipline passed"
