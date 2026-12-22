# 任务执行标准、规则与选取算法

> 本文是**执行规则的唯一权威**：任务怎么算完成、怎么验证、怎么选下一个任务、怎么同步账本，全在这里。
> `docs/EXECUTION-PLAN.md` 只负责分析结论、迭代定义与演化路径（其 §2.4/§6.11/§7 均为指向本文的指针）；
> 任务内容在 `docs/tasks/`，用例与期望值在 `docs/tests/`，协议/迁移/账本登记在 `docs/protocol-matrix.md`、`docs/schema-migrations.md`、`docs/TRACEABILITY.md`。
> `npl` 工具链的用法以官网 https://npl.kimmy.fun 为准，按官网与仓库既有约定执行，不要臆造命令。

---

## 1. ID 体系与用例层级

| 类型 | 格式 | 存放 |
| --- | --- | --- |
| 任务 | `T-<域>-NNN` | `docs/tasks/0*.md` |
| 用例 | `TC-<域>-NNN` | `docs/tests/0*.md` |
| 场景 | `SCN-<迭代>-NN` | `docs/tests/04-e2e-scenarios.md` |
| 迭代 | `I1`…`I10`（`v0.1.0`…`v1.0.0`） | `docs/EXECUTION-PLAN.md` §5/§6 |
| 迁移 | `0005_<name>.sql`… | `pkgs/storage/migrations/`、`docs/schema-migrations.md` |

域代码：`ROOT STOR JOBS TEST TELE DNS WEB PG SCHEMA CI XMPP XEP AUTH ENC SESS CONN MSG PRES S2S AP BLOG FED BRDG PSUB MUC BOT SEC PERF OPS DOC E2E X L S`。

| 层级码 | 含义 | 执行方式 |
| --- | --- | --- |
| `U` | 单元 | `(npl test)`，SRFI 64 兼容 |
| `I` | 集成 | `testkit` 内存 SQLite + fake clock + 进程内客户端 |
| `E` | 端到端 | 真实 `messages serve` 进程 + 真实 TCP/HTTP 字节 |
| `X` | 互通 | Docker 对端（Prosody/ejabberd/Mastodon/slixmpp 等） |
| `S` | 安全/攻击 | 畸形输入、重放、SSRF、限流、TLS 扫描 |
| `L` | 负载/长稳/故障注入 | 压测客户端、soak、chaos |

计数与图例见 `docs/tasks/README.md`、`docs/tests/README.md`。

---

## 2. 拆分与依赖纪律

1. **垂直切片优先**：一个任务 = 一个清晰小增量（一个文件/一个独立子功能）+ 一组能立刻跑的用例；不做水平分层式"先写完所有库"。
2. **任务必须可验收**：每个 `T-*` 绑定 ≥1 条 `TC-*`；每条 `TC-*` 指向 ≥1 个 `T-*`；双向绑定由 `scripts/doc-consistency.sh` 断言。无用例或期望值的条目不合格。
3. **依赖只向下**：遵守 `AGENTS.md` §4 / `PLAN.md` §4.2 分层；任务「依赖」列写前置任务 ID；依赖图无环、无自依赖、无更晚迭代的前向依赖。
4. **用例列纪律**：任务「用例」列只收录迭代不晚于该任务的用例（更早迭代用例作为回归计入），不得绑定更晚迭代用例。
5. **规范纪律**：精确数值/时间戳/ID/SQL 遵循 `AGENTS.md` §5；新增表先写 `pkgs/storage/migrations/000N_*.sql`，再按 `AGENTS.md` §7.3 / `docs/schema-migrations.md` §3 生成内嵌数据并登记，且必须幂等、双后端（I4 起）通过。
6. **偏离必须登记**：I1 的明文 PLAIN 等偏离见 `docs/EXECUTION-PLAN.md` §5.7，只允许存在到 I2 结束。

---

## 3. 全局完成判定（DoD）

任务行不重复写 DoD；**所有任务统一适用**：

1. 代码落在任务行指定的文件/函数中，遵守 §2 纪律；
2. 任务绑定的全部 `TC-*` 用例**落成可执行的测试文件或脚本**并逐条通过；`E` 层用例必须真实起进程发真实请求，不许只在文档里写"已覆盖"；
3. 按官网说明完成依赖解析、构建与测试（报告里给出实际命令与退出码；须用 `npl test --all` 覆盖所有子包测试）；**测试通过以输出扫描为准**：`npl test --all` 在断言失败时仍返回退出码 0、只打印 `FAIL ...`，门禁必须扫描输出而非只看退出码（见 §8 第 5 条）；改过 `package.meta` 时按工具链要求更新并提交 `package.lock`；
4. 涉及建表的走 §2.5 流程；
5. 状态账本三处同步（§7）：`docs/IMPLEMENTATION.md` 对应条目改 `TESTED` 并写实测结果；`docs/protocol-matrix.md` 对应行改 `done`、补目标迭代与用例路径；`docs/TRACEABILITY.md` 完成度账本勾选；
6. `scripts/doc-consistency.sh` 退出 0（**I1 起每次提交必跑**；该脚本本身是 `T-DOC-006`，未落地前按 `docs/TRACEABILITY.md` §5 清单人工核对并在报告里说明）；
7. 每完成一个任务单独提交一次 `git commit`，message 带任务 ID。

> `scripts/doc-consistency.sh` 的九项断言：双向绑定、ID 唯一且无悬空引用、迭代序、依赖无环/无自依赖/无前向、计数与两个 README 一致、`TRACEABILITY.md` §4 账本完整、协议矩阵覆盖、迁移版本 pin、`schema-migrations.md` 与 SQL 源一致。

---

## 4. 门禁分层与迭代发布门禁

全量用例含 7 天 soak 与 Docker 互通，不可能在一次同步门禁里跑完，故分三层：

| 层 | 触发 | 范围 | 预算 |
| --- | --- | --- | --- |
| **PR 门禁** | 每次提交 / PR | 仓库门禁脚本（依赖校验 + 构建 + 全部 `TC-U`/`TC-I`，**含失败断言输出扫描**）+ `doc-consistency.sh` + I1–I3 的 `TC-E` 与对应演示脚本 | ≤ 15 分钟 |
| **nightly** | 每日定时（`T-CI-016`） | PR 全部 + I4–I10 的 `TC-E` + 全部历史演示脚本 + `TC-X-*` + `TC-S-*` + `TC-PERF-001..007` + fuzz + 迁移演练 | ≤ 2 小时 |
| **发布门禁** | 发版本号前（`T-CI-015`） | nightly 全部 + 本迭代退出脚本 + `TC-OPS-*` + 升级/回滚演练 + **soak/chaos 最近一次报告归档**（`TC-L-008..020`/`TC-PERF-008..020` 不同步执行，只校验报告在有效期内：soak ≤14 天、chaos ≤7 天） | ≤ 4 小时 + 报告校验 |

**迭代发布门禁**：上一迭代全部 `TC-U/TC-I/TC-E`（按上表分层执行）+ 本迭代全部用例 + 本迭代退出脚本 + 历史全部演示脚本，四项全绿才发版本号。

**迭代完成判定**（`EXECUTION-PLAN.md` §6.11）：`TRACEABILITY.md` 中该迭代任务全部勾选、绑定用例全绿、退出门禁实跑通过、前一迭代门禁仍通过、协议/迁移/文档登记同步。只完成部分任务只能标 `wip`，不得发布版本号。

---

## 5. 回归规则

1. `scripts/two-user-demo.sh` 是**永久回归脚本**：I2 起 TLS 参数化、I4 起 `--driver postgresql`，但"alice 与 bob 互发消息"断言永不变。
2. 每版新增 feature 不得改变已有 XML/JSON 输出的确定性属性顺序（golden 夹具对比）。
3. 每版新增迁移必须幂等且不影响旧表列语义；`doctor` 版本检查逐版更新期望值。
4. 每版新增配置项必须带默认值，旧配置可启动。

---

## 6. 选取算法（下一个任务）

1. 从 `docs/tasks/` 筛出**当前迭代**中未勾选、且「依赖」列全部已勾选的任务；
2. 依赖图无环、无前向依赖由 `doc-consistency.sh` 保证，因此"依赖已满足"是良定义的；
3. 优先选 `XMPP`/`CONN`/`MSG` 等位于关键路径、且能立刻增加一条 E2E 断言的任务；
4. **一次只取一个任务**；实现后按 §3 DoD 逐条核对，再回到第 1 步；
5. 若任务需新建表，先执行 §2.5 流程；
6. 若发现工具链 API 与 `AGENTS.md` §2 不符，以 `~/.npl/dist/current/share/npl/lib/` 源码为准，更新 `AGENTS.md` 并在报告里说明；
7. 改完文档后跑 `scripts/doc-consistency.sh`：任务的「用例」列与 `TRACEABILITY.md` §4 账本**由脚本生成**，不要手写后失配。

---

## 7. 状态账本（三处同步，缺一不可）

`docs/IMPLEMENTATION.md` 的 `TESTED/BUILT/STUB/TODO`、`docs/protocol-matrix.md` 的 `planned/wip/done`、`docs/TRACEABILITY.md` §4 账本勾选列，必须在同一任务内同步，否则 DoD 不成立。

并行多个 Agent 时：只分配依赖已满足且互不重叠的任务，**不要让两个 Agent 同时改这三处共享账本**；用独立 worktree 时合并前重跑验证。

---

## 8. 禁止事项与常见陷阱

1. 不做本次任务之外的功能，不"顺手"实现后续迭代的东西；需要新增需求或改执行顺序时**先停下来报告**，改 `docs/EXECUTION-PLAN.md` 再动工。
2. 不改 `docs/PLAN.md` 的架构结论、不改 `AGENTS.md` 的协作约定。
3. 不新增/删除/改号任务 ID 与用例 ID；用例的期望值不得放宽。
4. `npl` 的用法以官网 https://npl.kimmy.fun 为准，自行查阅；不要臆造命令，也不要照搬任何模板或文档里出现的命令示例。
5. **工具链事实**：`npl test --all` 断言失败时仍返回退出码 0，只在输出打印 `FAIL ...`；因此门禁与用例验证必须扫描输出判定失败（`scripts/check.sh` 已实现），只看退出码会把失败单测放进主分支。
6. `scripts/doc-consistency.sh` 是 I1 任务（`T-DOC-006`）而非既有工具，落地前按 §3 第 6 条处理，不要因为文件不存在就跳过一致性核对。
7. `:memory:` DSN 不跨进程共享，E2E 演示的 DSN 必须是临时文件（见 `EXECUTION-PLAN.md` §5.5）。
8. 协议兼容：从 I2 起强制 STARTTLS，之后**只增 feature 不删 feature**；Schema 只增不改、迁移单事务幂等。
9. 发现文档互相矛盾或账本失配，在报告里写明，不要擅自改规格绕过。
10. 起停 `messages serve` 必须通过 `scripts/with-server.sh` 或脚本里的 `messages shutdown` 指令，结束时确认端口释放、无 `npl-driver` 残留；禁止 `npl run messages serve ... | head` 之类 ad-hoc 组合（曾导致 48 分钟挂起与孤儿进程），也禁止用 `kill $PID` 作为唯一停机手段（`npl run` 的子进程常被 reparent）。

---

## 9. 汇报格式与提交

每个任务结束时用固定格式汇报：

```
任务 ID / 改动文件清单 / 新增测试文件与用例 ID / 实际执行的验证命令与退出码 /
账本三处是否同步 / 遗留问题或阻塞（含发现的文档不一致）/ 下一个建议任务 ID
```

把「下一个建议任务 ID」写进报告，便于下一轮提示词无缝续上；单独 `git commit`，message 带任务 ID。

---

## 10. 规则变更纪律

执行标准、门禁、账本、选取算法有变更时**只改本文**，`docs/EXECUTION-PLAN.md` §2.4/§6.11/§7 与提示词模板只保留指针；`AGENTS.md` §7、`docs/tasks/README.md`、`docs/TRACEABILITY.md` §5/§7 中如引用旧章节，同步改为指向本文。
