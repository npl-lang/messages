#!/bin/sh
# T-DOC-006 文档一致性检查（九项断言，见 docs/AGENT-RULES.md §3 / docs/TRACEABILITY.md §5）。
# 用法：sh scripts/doc-consistency.sh
# 退出码：0 = 全部一致；非 0 = 发现不一致（逐条打印 FAIL 与文件/条目）。
set -eu

python3 - "$@" <<'PY'
import re, glob, os, sys

ROOT = os.getcwd()
errors = []
checks = 0

def fail(code, msg):
    errors.append(f"[{code}] {msg}")

def itnum(s):
    m = re.fullmatch(r'I(\d+)', (s or '').strip())
    return int(m.group(1)) if m else 999

def cells(line):
    return [x.strip() for x in line.strip().strip('|').split('|')]

def expand_ids(s):
    """展开 `T-XXX-001..003` / `TC-XXX-001..003` 区间，逗号分隔。"""
    out = []
    for tok in re.split(r'[,、]', s or ''):
        tok = tok.strip()
        if not tok or tok in ('—', '-'):
            continue
        m = re.fullmatch(r'([A-Z0-9-]+-)(\d+)\.\.(\d+)', tok)
        if m:
            w = len(m.group(2))
            out += [m.group(1) + str(i).zfill(w)
                    for i in range(int(m.group(2)), int(m.group(3)) + 1)]
        else:
            out.append(tok)
    return out

# ---------- 解析任务 / 用例 ----------
tasks = {}   # id -> (file, line, iter, deps, cases)
for f in sorted(glob.glob('docs/tasks/0*.md')):
    for ln, line in enumerate(open(f, encoding='utf-8'), 1):
        if re.match(r'^\|\s*T-', line):
            c = cells(line)
            if len(c) < 6:
                fail('A1', f"{f}:{ln} 任务行列数不足 6")
                continue
            tid = c[0]
            if tid in tasks:
                fail('A1', f"{f}:{ln} 重复任务 ID {tid}（首次见 {tasks[tid][0]}:{tasks[tid][1]}）")
            tasks[tid] = (f, ln, c[1], expand_ids(c[4]), expand_ids(c[5]))

tests = {}   # id -> (file, line, iter, reltasks)
for f in sorted(glob.glob('docs/tests/0*.md')):
    for ln, line in enumerate(open(f, encoding='utf-8'), 1):
        if re.match(r'^\|\s*TC-', line):
            c = cells(line)
            if len(c) < 7:
                fail('A1', f"{f}:{ln} 用例行列数不足 7")
                continue
            cid = c[0]
            if cid in tests:
                fail('A1', f"{f}:{ln} 重复用例 ID {cid}（首次见 {tests[cid][0]}:{tests[cid][1]}）")
            tests[cid] = (f, ln, c[2], expand_ids(c[3]))

# ---------- A1 ID 唯一 / 无悬空 / 至少一条引用 ----------
for tid, (f, ln, it, deps, cases) in tasks.items():
    for c in cases:
        if c not in tests:
            fail('A1', f"{f}:{ln} 任务 {tid} 引用不存在的用例 {c}")
    for d in deps:
        if d not in tasks:
            fail('A1', f"{f}:{ln} 任务 {tid} 依赖不存在的任务 {d}")
    if not cases:
        fail('A1', f"{f}:{ln} 任务 {tid} 未绑定任何用例")
for cid, (f, ln, it, rels) in tests.items():
    for t in rels:
        if t not in tasks:
            fail('A1', f"{f}:{ln} 用例 {cid} 关联不存在的任务 {t}")
    if not rels:
        fail('A1', f"{f}:{ln} 用例 {cid} 未关联任何任务")
checks += 1

# ---------- A2 双向绑定 ----------
for tid, (f, ln, it, deps, cases) in tasks.items():
    want = {c for c, (cf, cln, cit, rels) in tests.items()
            if tid in rels and itnum(cit) <= itnum(it)}
    got = set(cases)
    for c in sorted(got - want):
        fail('A2', f"{f}:{ln} 任务 {tid} 的用例列多出 {c}（用例侧未指向它或迭代更晚）")
    for c in sorted(want - got):
        fail('A2', f"{f}:{ln} 任务 {tid} 的用例列缺少 {c}（用例侧 {tests[c][0]}:{tests[c][1]} 指向它且迭代不晚）")
checks += 1

# ---------- A3 迭代序 ----------
for cid, (f, ln, it, rels) in tests.items():
    for t in rels:
        if itnum(tasks[t][2]) > itnum(it):
            fail('A3', f"{f}:{ln} 用例 {cid}({it}) 早于关联任务 {t}({tasks[t][2]})")
for tid, (f, ln, it, deps, cases) in tasks.items():
    for c in cases:
        if c in tests and itnum(tests[c][2]) > itnum(it):
            fail('A3', f"{f}:{ln} 任务 {tid}({it}) 的用例 {c} 属于更晚迭代 {tests[c][2]}")
checks += 1

# ---------- A4 依赖图 ----------
for tid, (f, ln, it, deps, cases) in tasks.items():
    if tid in deps:
        fail('A4', f"{f}:{ln} 任务 {tid} 自依赖")
    for d in deps:
        if d in tasks and itnum(tasks[d][2]) > itnum(it):
            fail('A4', f"{f}:{ln} 任务 {tid}({it}) 前向依赖更晚任务 {d}({tasks[d][2]})")
color, stack, cyc = {}, [], []
def dfs(n):
    color[n] = 1
    stack.append(n)
    for d in tasks[n][3]:
        if d not in tasks:
            continue
        if color.get(d) == 1:
            cyc.append(stack[stack.index(d):] + [d])
        elif color.get(d, 0) == 0:
            dfs(d)
    stack.pop()
    color[n] = 2
for t in tasks:
    if color.get(t, 0) == 0:
        dfs(t)
for ring in cyc:
    fail('A4', 'docs/tasks/ 依赖成环: ' + ' -> '.join(ring))
checks += 1

# ---------- A5 计数一致 ----------
task_counts = {name: {} for name in ('01-foundation', '02-xmpp', '03-social', '04-release')}
for tid, (f, ln, it, deps, cases) in tasks.items():
    name = os.path.basename(f)[:-3]
    task_counts.setdefault(name, {})[it] = task_counts.setdefault(name, {}).get(it, 0) + 1
readme = open('docs/tasks/README.md', encoding='utf-8').read()
for m in re.finditer(r'^\|\s*(I\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|', readme, re.M):
    it = m.group(1)
    for i, name in enumerate(('01-foundation', '02-xmpp', '03-social', '04-release')):
        claim = int(m.group(i + 2))
        real = task_counts.get(name, {}).get(it, 0)
        if claim != real:
            fail('A5', f"docs/tasks/README.md 迭代 {it} 文件 {name} 计数 {claim} != 实际 {real}")
    if int(m.group(6)) != sum(int(m.group(i)) for i in range(2, 6)):
        fail('A5', f"docs/tasks/README.md 迭代 {it} 合计列不等于各文件之和")
m = re.search(r'^\|\s*\*\*合计\*\*\s*\|\s*\*\*(\d+)\*\*\s*\|\s*\*\*(\d+)\*\*\s*\|\s*\*\*(\d+)\*\*\s*\|\s*\*\*(\d+)\*\*\s*\|\s*\*\*(\d+)\*\*\s*\|', readme, re.M)
if m:
    for i, name in enumerate(('01-foundation', '02-xmpp', '03-social', '04-release')):
        claim = int(m.group(i + 1))
        real = sum(task_counts.get(name, {}).values())
        if claim != real:
            fail('A5', f"docs/tasks/README.md 合计 {name}={claim} != 实际 {real}")
    if int(m.group(5)) != len(tasks):
        fail('A5', f"docs/tasks/README.md 任务总数 {m.group(5)} != 实际 {len(tasks)}")

test_counts = {}
test_domains = {}
for cid, (f, ln, it, rels) in tests.items():
    name = os.path.basename(f)
    test_counts[name] = test_counts.get(name, 0) + 1
    dom = cid.split('-')[1]
    test_domains.setdefault(name, {})
    test_domains[name][dom] = test_domains[name].get(dom, 0) + 1
treadme = open('docs/tests/README.md', encoding='utf-8').read()
for line in treadme.splitlines():
    m = re.match(r'^\|\s*`([^`]+\.md)`\s*\|\s*(.*?)\s*\|\s*(\d+)\s*\|', line)
    if not m:
        continue
    name, domcell, claim = m.group(1), m.group(2), int(m.group(3))
    if name not in test_counts:
        continue
    if claim != test_counts[name]:
        fail('A5', f"docs/tests/README.md 文件 {name} 合计 {claim} != 实际 {test_counts[name]}")
    for dm in re.finditer(r'\b([A-Z][A-Z0-9]*)\s+(\d+)\b', domcell):
        dom, num = dm.group(1), int(dm.group(2))
        if test_domains.get(name, {}).get(dom, 0) != num:
            fail('A5', f"docs/tests/README.md 文件 {name} 域 {dom}={num} != 实际 {test_domains.get(name, {}).get(dom, 0)}")
m = re.search(r'^\|\s*\*\*合计\*\*\s*\|\s*\|\s*\*\*(\d+)\*\*\s*\|', treadme, re.M)
if m and int(m.group(1)) != len(tests):
    fail('A5', f"docs/tests/README.md 用例总数 {m.group(1)} != 实际 {len(tests)}")
checks += 1

# ---------- A6 账本完整 ----------
tr = open('docs/TRACEABILITY.md', encoding='utf-8').read()
sec4 = tr.split('## 4. 迭代完成度账本', 1)[1].split('## 5.', 1)[0]
for line in sec4.splitlines():
    m = re.match(r'^\|\s*(I\d+)\s*\|', line)
    if not m:
        continue
    it = m.group(1)
    c = cells(line)
    if len(c) < 5:
        continue
    want_t = {t for t, v in tasks.items() if v[2] == it}
    want_c = {c for c, v in tests.items() if v[2] == it}
    got_t = set(re.findall(r'T-[A-Z0-9]+-\d+(?:\.\.\d+)?', c[2]))
    got_t = {x for tok in got_t for x in (expand_ids(tok) or [tok])}
    got_c = set(re.findall(r'TC-[A-Z0-9]+-\d+(?:\.\.\d+)?', c[3]))
    got_c = {x for tok in got_c for x in (expand_ids(tok) or [tok])}
    for t in sorted(want_t - got_t):
        fail('A6', f"TRACEABILITY.md §4 迭代 {it} 任务域缺少 {t}（文件 {tasks[t][0]}）")
    for cc in sorted(want_c - got_c):
        fail('A6', f"TRACEABILITY.md §4 迭代 {it} 用例域缺少 {cc}（文件 {tests[cc][0]}）")
    mt = re.search(r'（(\d+) 个）', c[2])
    if mt and int(mt.group(1)) != len(want_t):
        fail('A6', f"TRACEABILITY.md §4 迭代 {it} 任务数 {mt.group(1)} != 实际 {len(want_t)}")
    mc = re.search(r'（(\d+) 条）', c[3])
    if mc and int(mc.group(1)) != len(want_c):
        fail('A6', f"TRACEABILITY.md §4 迭代 {it} 用例数 {mc.group(1)} != 实际 {len(want_c)}")
checks += 1

# ---------- A7 协议矩阵一致 ----------
def protocol_rows(text, ncol):
    out = {}
    for line in text.splitlines():
        if not line.startswith('| ') or '---' in line:
            continue
        c = cells(line)
        if len(c) != ncol or not re.match(r'^(RFC|XEP|STARTTLS|SASL|通道|资源|stream|draft|入站|投递|内容|集合|XMPP|SRV|Bidi|域级|WebFinger|Actor|AS2|JCS)', c[0]):
            continue
        out[c[0]] = c
    return out
sec2 = tr.split('## 2. 协议追溯矩阵', 1)[1].split('## 3.', 1)[0]
s2 = protocol_rows(sec2, 5)
pm = protocol_rows(open('docs/protocol-matrix.md', encoding='utf-8').read(), 6)
for name, c in s2.items():
    if name not in pm:
        fail('A7', f"protocol-matrix.md 缺少协议行 {name}（TRACEABILITY.md §2）")
        continue
    p = pm[name]
    for label, a, b in (('状态', c[1], p[1]), ('任务', c[2], p[3]),
                        ('用例', c[3], p[4]), ('目标迭代', c[4], p[2])):
        if a != b:
            fail('A7', f"协议 {name} 的{label}不一致: TRACEABILITY='{a}' protocol-matrix='{b}'")
for name in pm:
    if name not in s2:
        fail('A7', f"TRACEABILITY.md §2 缺少协议行 {name}（protocol-matrix.md）")
checks += 1

# ---------- A8 迁移一致（已落地版本） ----------
migdir = 'pkgs/storage/migrations'
sql_versions = {}
for f in glob.glob(os.path.join(migdir, '[0-9]*.sql')):
    m = re.match(r'(\d{4})_', os.path.basename(f))
    if m:
        sql_versions[int(m.group(1))] = f
data = open('pkgs/storage/lib/storage/migration-data.sld', encoding='utf-8').read()
schema = open('docs/schema-migrations.md', encoding='utf-8').read()
reg_versions = {int(m.group(1)) for m in re.finditer(r'^\|\s*(\d+)\s*\|', schema, re.M)}
for v, f in sorted(sql_versions.items()):
    if not re.search(r'\b%d\b' % v, data):
        fail('A8', f"{f}: SQL 版本 {v} 在 migration-data.sld 无生成物")
    if v not in reg_versions:
        fail('A8', f"{f}: SQL 版本 {v} 在 docs/schema-migrations.md 无登记行")
for v in sorted(reg_versions):
    if v not in sql_versions:
        fail('A8', f"docs/schema-migrations.md 版本 {v} 无 SQL 源文件")
checks += 1

# ---------- A9 版本 pin ----------
pins = {'I1': 5, 'I2': 9, 'I3': 17, 'I4': 17, 'I5': 19,
        'I6': 26, 'I7': 36, 'I8': 47, 'I9': 52, 'I10': 56}
pat = re.compile(r'store-version\s*[=＝]?\s*(\d+)|版本表\s*(\d+)\s*行|store-version\s*为\s*`?(\d+)')
for cid, (f, ln, it, rels) in tests.items():
    if cid.startswith('TC-SCHEMA-'):
        continue
    exp = cells(open(f, encoding='utf-8').read().splitlines()[ln - 1])[6]
    nums = [int(n) for tup in pat.findall(exp) for n in tup if n]
    if not nums:
        continue
    if pins.get(it) and pins[it] not in nums:
        fail('A9', f"{f}:{ln} 用例 {cid}({it}) 版本 pin {nums} != 期望 {pins[it]}")
checks += 1

# ---------- 汇总 ----------
if errors:
    for e in errors:
        print('FAIL ' + e)
    print(f'doc-consistency: FAILED {len(errors)} error(s) / {checks} checks')
    sys.exit(1)
print(f'doc-consistency: PASS {checks} checks, tasks={len(tasks)}, cases={len(tests)}')
PY
