#!/bin/sh
# T-CI-001 全局静态门禁：npl pkg check && npl build --lib && npl test
# 用法：sh scripts/check.sh
#   NPL_FLAGS="--locked" sh scripts/check.sh   # 以锁定模式运行（TC-CI-014）
set -eu

NPL="${NPL:-npl}"
FLAGS="${NPL_FLAGS:-}"

# 依次执行，任一步失败即整体退出非零（set -e）。
$NPL $FLAGS pkg check
$NPL $FLAGS build --lib
$NPL $FLAGS test

echo "check passed"
