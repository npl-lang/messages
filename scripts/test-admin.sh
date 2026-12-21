#!/bin/sh
# T-AUTH-002 用例验证：TC-AUTH-006..008（真实进程 + 临时文件 DB）。
set -u
cd "$(dirname "$0")/.." || exit 1
TMP="${TMPDIR:-/private/var/folders/2c/99km9vvs33xdxhbl_8mjdcv00000gp/T/opencode}"
DB="$TMP/messages-admin-$$.db"
rm -f "$DB"
trap 'rm -f "$DB"' EXIT INT TERM

PASS=0; FAIL=0
ok()  { echo "PASS  $1"; PASS=$((PASS+1)); }
bad() { echo "FAIL  $1 :: $2"; FAIL=$((FAIL+1)); }

run_admin() { MESSAGES_DB_DSN="$DB" npl run messages admin "$@" 2>&1; }

echo "== T-AUTH-002 用例验证 =="

# TC-AUTH-006 add-user alice，退出 0，日志不含口令
OUT=$(run_admin add-user alice --password s3cret); rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-AUTH-006 add-user exit=0"; else bad "TC-AUTH-006 exit=$rc" "$OUT"; fi
case "$OUT" in *s3cret*) bad "TC-AUTH-006 log leaks password" "$OUT";; *) ok "TC-AUTH-006 no password in log";; esac

# TC-AUTH-007 duplicate，退出非 0，输出含"已存在"
OUT=$(run_admin add-user alice --password other); rc=$?
if [ "$rc" -ne 0 ]; then ok "TC-AUTH-007 duplicate exit!=0"; else bad "TC-AUTH-007 duplicate exit=0" "$OUT"; fi
case "$OUT" in *已存在*) ok "TC-AUTH-007 message contains 已存在";; *) bad "TC-AUTH-007 no 已存在" "$OUT";; esac

# TC-AUTH-008 add bob，退出 0
OUT=$(run_admin add-user bob --password hunter2); rc=$?
if [ "$rc" -eq 0 ]; then ok "TC-AUTH-008 add bob exit=0"; else bad "TC-AUTH-008 exit=$rc" "$OUT"; fi

# DB 行数 2（accounts + credentials 各 2）
OUT=$(MESSAGES_DB_DSN="$DB" npl run messages doctor 2>&1)
case "$OUT" in *"全部通过"*) ok "TC-AUTH-008 doctor OK";; *) bad "TC-AUTH-008 doctor" "$OUT";; esac

echo "== 汇总 PASS=$PASS FAIL=$FAIL =="
if [ "$FAIL" -ne 0 ]; then exit 1; fi
echo "admin tests passed"
