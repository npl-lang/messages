#!/bin/sh
# T-CI-001 全局静态门禁：npl pkg check → npl build --lib → npl test --all
# 用法：sh scripts/check.sh
#   NPL_FLAGS="--locked" sh scripts/check.sh   # 以锁定模式运行（TC-CI-014）
set -eu

NPL="${NPL:-npl}"
FLAGS="${NPL_FLAGS:-}"

# 依次执行，任一步失败即整体退出非零（set -e）。
$NPL $FLAGS pkg check
$NPL $FLAGS build --lib

# npl test --all 在断言失败时仍返回退出码 0（仅打印 "FAIL ..."），
# 因此必须同时扫描输出，不能只看退出码（见 docs/AGENT-RULES.md §3 第 3 条 / §8）。
TMP="${TMPDIR:-/tmp}"
OUT="$TMP/messages-check-$$.log"
trap 'rm -f "$OUT"' EXIT INT TERM

if ! $NPL $FLAGS test --all >"$OUT" 2>&1; then
  cat "$OUT"
  echo "check failed: npl test --all 退出非零" >&2
  exit 1
fi
cat "$OUT"
if grep -qiE '^FAIL|assertions? failed|fail-count[^0]' "$OUT"; then
  echo "check failed: npl test --all 输出含失败断言（该命令失败断言时仍返回 0）" >&2
  exit 1
fi

# T-DOC-006 文档一致性（九项断言，I1 起每次提交必跑）
sh scripts/doc-consistency.sh

echo "check passed"
