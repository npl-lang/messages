#!/bin/sh
# T-CI-002 全包测试清单（TC-CI-021）：逐包核对 package.meta 的 (tests ...) 声明
# 与实际测试文件、npl test --all 输出一致。
set -u
cd "$(dirname "$0")/.."
TMP="${TMPDIR:-/tmp}"
OUT="$TMP/messages-manifest-$$.log"
trap 'rm -f "$OUT"' EXIT INT TERM

PASS=0; FAIL=0
ok()  { echo "PASS  $1"; PASS=$((PASS+1)); }
bad() { echo "FAIL  $1 :: $2"; FAIL=$((FAIL+1)); }

echo "== T-CI-002 全包测试清单 =="

# 收集所有 package.meta 声明的测试文件
: > "$OUT"
for meta in package.meta pkgs/*/package.meta; do
  [ -f "$meta" ] || continue
  dir=$(dirname "$meta")
  for t in $(grep -o '"tests/[^"]*\.scm"' "$meta" | tr -d '"'); do
    path="${dir#./}/$t"
    path="${path#./}"
    if [ -f "$path" ]; then
      echo "$path" >> "$OUT"
    else
      bad "TC-CI-021 missing declared test" "$meta -> $path"
    fi
  done
done

# 运行 npl test --all，检查每个声明文件至少出现 1 次
npl test --all > "$OUT.run" 2>&1
rc=$?
trap 'rm -f "$OUT" "$OUT.run"' EXIT INT TERM
if [ "$rc" -ne 0 ]; then bad "TC-CI-021 npl test --all" "exit=$rc"; fi
while IFS= read -r path; do
  [ -n "$path" ] || continue
  if grep -qF "$path" "$OUT.run"; then
    ok "TC-CI-021 executed $path"
  else
    bad "TC-CI-021 not executed" "$path"
  fi
done < "$OUT"

# 未声明的测试文件报告为"未纳入"
for f in $(find . -path '*/tests/*.scm' -o -name 'tests/*.scm' | sed 's|^\./||' | sort); do
  if ! grep -qxF "$f" "$OUT"; then
    echo "WARN 未纳入 package.meta: $f"
  fi
done

echo "== 汇总 PASS=$PASS FAIL=$FAIL =="
[ "$FAIL" -eq 0 ] || exit 1
echo "manifest check passed"
