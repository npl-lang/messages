#!/bin/sh
# T-CI-001 用例验证：TC-CI-001..003, TC-CI-014
# 用法：sh scripts/test-check.sh
# 本脚本用真实命令验证 scripts/check.sh 与三条门禁命令，并以退出码汇总结果。
set -u

cd "$(dirname "$0")/.." || exit 1

PASS=0
FAIL=0
ok()  { echo "PASS  $1"; PASS=$((PASS + 1)); }
bad() { echo "FAIL  $1 :: $2"; FAIL=$((FAIL + 1)); }

TMP="${TMPDIR:-/private/var/folders/2c/99km9vvs33xdxhbl_8mjdcv00000gp/T/opencode}"
OUT="$TMP/messages-ci-check-$$.log"
trap 'rm -f "$OUT"' EXIT INT TERM

# run <label> <cmd...> : 执行并把输出写入 $OUT，返回命令退出码。
run() {
  LABEL=$1
  shift
  "$@" >"$OUT" 2>&1
  return $?
}

echo "== T-CI-001 用例验证 =="

# --- TC-CI-001: npl pkg check 退出 0，输出不含 lock out of date ---
run "TC-CI-001" npl pkg check
rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-CI-001 pkg check exit=0"; else bad "TC-CI-001 pkg check exit=$rc" "$(tail -5 "$OUT")"; fi
if grep -qi "lock out of date" "$OUT"; then
  bad "TC-CI-001 stale lock" "$(grep -i "lock out of date" "$OUT" | head -2)"
else
  ok "TC-CI-001 no stale lock"
fi

# --- TC-CI-002: npl build --lib 退出 0，0 编译错误 ---
run "TC-CI-002" npl build --lib
rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-CI-002 build exit=0"; else bad "TC-CI-002 build exit=$rc" "$(tail -5 "$OUT")"; fi
if grep -qiE "compile failed|error:" "$OUT"; then
  bad "TC-CI-002 compile errors" "$(grep -iE "compile failed|error:" "$OUT" | head -3)"
else
  ok "TC-CI-002 zero compile errors"
fi

# --- TC-CI-003: npl test 退出 0，0 失败断言，声明的测试文件存在 ---
run "TC-CI-003" npl test
rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-CI-003 test exit=0"; else bad "TC-CI-003 test exit=$rc" "$(tail -5 "$OUT")"; fi
if grep -qiE "^FAIL|fail-count[^0]|assertions? failed" "$OUT"; then
  bad "TC-CI-003 failed assertions" "$(grep -iE "^FAIL|failed" "$OUT" | head -3)"
else
  ok "TC-CI-003 zero failed assertions"
fi
missing=0
for meta in package.meta pkgs/*/package.meta; do
  [ -f "$meta" ] || continue
  dir=$(dirname "$meta")
  for t in $(grep -o '"tests/[^"]*\.scm"' "$meta" | tr -d '"'); do
    if [ ! -f "$dir/$t" ]; then
      bad "TC-CI-003 missing declared test" "$dir/$t"
      missing=$((missing + 1))
    fi
  done
done
if [ "$missing" -eq 0 ]; then ok "TC-CI-003 all declared test files present"; fi

# --- TC-CI-014: 完整门禁串 + --locked 模式全绿 ---
run "TC-CI-014" sh scripts/check.sh
rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-CI-014 check.sh exit=0"; else bad "TC-CI-014 check.sh exit=$rc" "$(tail -8 "$OUT")"; fi
if grep -q "check passed" "$OUT"; then ok "TC-CI-014 check.sh marker"; else bad "TC-CI-014 check.sh marker" "$(tail -3 "$OUT")"; fi

NPL_FLAGS="--locked"
export NPL_FLAGS
run "TC-CI-014 locked" sh scripts/check.sh
rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-CI-014 locked check.sh exit=0"; else bad "TC-CI-014 locked check.sh exit=$rc" "$(tail -8 "$OUT")"; fi
unset NPL_FLAGS

echo "== 汇总 PASS=$PASS FAIL=$FAIL =="
if [ "$FAIL" -ne 0 ]; then exit 1; fi
echo "ci-check passed"
