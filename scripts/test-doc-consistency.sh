#!/bin/sh
# T-DOC-006 用例验证：TC-DOC-006
# 基线 exit 0；随后注入 9 类破坏，每次必须非 0 且错误信息指出文件与条目。
set -u

cd "$(dirname "$0")/.." || exit 1
TMP="${TMPDIR:-/private/var/folders/2c/99km9vvs33xdxhbl_8mjdcv00000gp/T/opencode}"
BACKUP="$TMP/messages-doc-backup-$$"
mkdir -p "$BACKUP"
cp -a docs "$BACKUP/docs"

trap 'rm -rf "$BACKUP"' EXIT INT TERM

PASS=0
FAIL=0
ok()  { echo "PASS  $1"; PASS=$((PASS + 1)); }
bad() { echo "FAIL  $1 :: $2"; FAIL=$((FAIL + 1)); }

restore() { rm -rf docs; cp -a "$BACKUP/docs" docs; }

apply() {
  # apply <mutation-name>：用 Python 精确替换一处文档文本
  python3 - "$1" <<'PY'
import sys
name = sys.argv[1]
def edit(path, old, new):
    s = open(path, encoding='utf-8').read()
    if old not in s:
        print(f'mutation {name}: pattern not found in {path}', file=sys.stderr)
        sys.exit(2)
    open(path, 'w', encoding='utf-8').write(s.replace(old, new, 1))

if name == 'delete-case-ref':
    edit('docs/tasks/01-foundation.md',
         '| TC-CI-001..003, TC-CI-014 |', '| TC-CI-001..003 |')
elif name == 'dangling-tc':
    edit('docs/tasks/01-foundation.md',
         '| TC-CI-001..003, TC-CI-014 |', '| TC-CI-001..003, TC-CI-999 |')
elif name == 'case-before-task':
    edit('docs/tests/02-xmpp.md',
         '| TC-XMPP-001 | U | I1 | T-XMPP-001 |',
         '| TC-XMPP-001 | U | I1 | T-XMPP-001, T-XMPP-017 |')
elif name == 'dep-cycle':
    edit('docs/tasks/01-foundation.md',
         '| T-CI-001 | I1 | 门禁脚本 |',
         '| T-CI-001 | I1 | 门禁脚本 |')
    # T-CI-001 行第五列为依赖；用整行替换更稳妥
    s = open('docs/tasks/01-foundation.md', encoding='utf-8').read()
    lines = s.splitlines(True)
    for i, l in enumerate(lines):
        if l.startswith('| T-CI-001 |'):
            c = l.strip().split('|')
            c[5] = ' T-CI-002 '
            lines[i] = '|'.join(c) + '\n'
            break
    open('docs/tasks/01-foundation.md', 'w', encoding='utf-8').write(''.join(lines))
elif name == 'usecase-mismatch':
    edit('docs/tasks/02-xmpp.md',
         '| T-XMPP-002 | I1 | 序列化 | `lib/xmpp/serializer.sld`',
         '| T-XMPP-002 | I1 | 序列化 | `lib/xmpp/serializer.sld`')
    s = open('docs/tasks/02-xmpp.md', encoding='utf-8').read()
    lines = s.splitlines(True)
    for i, l in enumerate(lines):
        if l.startswith('| T-XMPP-002 |'):
            c = l.strip().split('|')
            c[6] = ' TC-XMPP-012 '
            lines[i] = '|'.join(c) + '\n'
            break
    open('docs/tasks/02-xmpp.md', 'w', encoding='utf-8').write(''.join(lines))
elif name == 'count-wrong':
    edit('docs/tasks/README.md', '| I1 | 21 | 17 | 0 | 4 | 42 |',
         '| I1 | 22 | 17 | 0 | 4 | 42 |')
elif name == 'ledger-missing-task':
    s = open('docs/TRACEABILITY.md', encoding='utf-8').read()
    s = s.replace('T-CI-001..004, ', '', 1)
    open('docs/TRACEABILITY.md', 'w', encoding='utf-8').write(s)
elif name == 'protocol-row-missing':
    s = open('docs/protocol-matrix.md', encoding='utf-8').read()
    s = s.replace('| RFC 6120 流错误条件全表 | planned | I2 | T-XMPP-010 | TC-XMPP-063..066 | — |\n', '', 1)
    open('docs/protocol-matrix.md', 'w', encoding='utf-8').write(s)
elif name == 'version-pin-wrong':
    edit('docs/tests/01-foundation.md',
         '`store-version=5`；两次返回值恒等于',
         '`store-version=6`；两次返回值恒等于')
else:
    sys.exit(2)
PY
}

expect_fail() {
  label=$1 mutation=$2 needle=$3
  apply "$mutation" || { bad "$label" "注入失败"; restore; return; }
  OUT="$TMP/messages-dc-$$.log"
  sh scripts/doc-consistency.sh >"$OUT" 2>&1
  rc=$?
  if [ "$rc" -eq 0 ]; then
    bad "$label" "注入后仍退出 0"
  elif grep -qF "$needle" "$OUT"; then
    ok "$label"
  else
    bad "$label" "错误信息未指出 $needle: $(tail -3 "$OUT")"
  fi
  rm -f "$OUT"
  restore
}

echo "== T-DOC-006 用例验证 =="

# 基线
sh scripts/doc-consistency.sh >"$TMP/messages-dc-base-$$.log" 2>&1
if [ $? -eq 0 ]; then ok "TC-DOC-006 baseline exit=0"; else bad "TC-DOC-006 baseline" "$(tail -5 "$TMP/messages-dc-base-$$.log")"; fi
rm -f "$TMP/messages-dc-base-$$.log"

expect_fail "TC-DOC-006 #1 delete-case-ref"   delete-case-ref       '任务 T-CI-001 的用例列缺少'
expect_fail "TC-DOC-006 #2 dangling-tc"       dangling-tc           '引用不存在的用例 TC-CI-999'
expect_fail "TC-DOC-006 #3 case-before-task"  case-before-task      '用例 TC-XMPP-001(I1) 早于关联任务 T-XMPP-017(I4)'
expect_fail "TC-DOC-006 #4 dep-cycle"         dep-cycle             '依赖成环'
expect_fail "TC-DOC-006 #5 usecase-mismatch"  usecase-mismatch      '任务 T-XMPP-002 的用例列多出 TC-XMPP-012'
expect_fail "TC-DOC-006 #6 count-wrong"       count-wrong           'docs/tasks/README.md 迭代 I1 文件 01-foundation 计数 22'
expect_fail "TC-DOC-006 #7 ledger-missing"    ledger-missing-task   'TRACEABILITY.md §4 迭代 I1 任务域缺少 T-CI-001'
expect_fail "TC-DOC-006 #8 protocol-missing"  protocol-row-missing  'protocol-matrix.md 缺少协议行'
expect_fail "TC-DOC-006 #9 version-pin"       version-pin-wrong     '用例 TC-STOR-001(I1) 版本 pin'

echo "== 汇总 PASS=$PASS FAIL=$FAIL =="
if [ "$FAIL" -ne 0 ]; then exit 1; fi
echo "doc-consistency tests passed"
