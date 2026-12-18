# 测试用例库 · 索引与图例

> 配套 `docs/EXECUTION-PLAN.md`（迭代与演化）、`docs/AGENT-RULES.md`（执行规则唯一权威）与 `docs/tasks/`（任务库）。
> 每条用例绑定至少一个 `T-*` 任务；每个任务绑定至少一条 `TC-*` 用例；无期望值的用例视为不合格（沿用 `IMPLEMENTATION.md` §24）。

## 图例

用例表统一 7 列：

| 列 | 含义 |
| --- | --- |
| `ID` | `TC-<域>-NNN`，稳定编号；区间引用写法 `TC-XXX-001..005` 表示逐条 |
| `层级` | `U` 单元 / `I` 集成（内存 DB + fake clock + 进程内客户端）/ `E` E2E（真实进程与真实字节）/ `X` 互通（Docker 对端）/ `S` 安全 / `L` 负载长稳 |
| `迭代` | 该用例首次必须通过的版本 `I1`…`I10`；之后进入永久回归集 |
| `关联任务` | 由哪个 `T-*` 任务交付 |
| `前置 / 输入` | 精确输入值、夹具、状态 |
| `步骤` | 执行动作（函数/命令/字节流） |
| `期望结果（可断言）` | 精确返回值、字符串、数量、错误条件、HTTP 码、XML 结构；禁止"工作正常"式描述 |

**执行方式**：`U/I` 走 `npl test`；`E` 走 `docs/tests/04-e2e-scenarios.md` 的脚本；`X/S/L` 走 `docs/tests/05-interop-load-security.md` 与 `tests/interop/`、`tests/load/`。

## 分文件

| 文件 | 域 | 内容 |
| --- | --- | --- |
| `01-foundation.md` | ROOT STOR JOBS TEST TELE DNS WEB PG SCHEMA CI | 底座单元/集成用例 |
| `02-xmpp.md` | XMPP XEP AUTH ENC SESS CONN MSG PRES S2S | 协议与领域服务单元/集成用例 |
| `03-social.md` | AP BLOG FED BRDG PSUB MUC BOT | 社交与联邦单元/集成用例 |
| `04-e2e-scenarios.md` | E2E | 字节级场景 `SCN-*` 与 `TC-E2E-*` 断言（I1 两人互发消息完整脚本） |
| `05-interop-load-security.md` | X S L OPS DOC PERF E2E(prod) | 互通、安全、负载、运维/文档验收用例 |

## 用例计数（域 × 文件）

| 文件 | 域与条数 | 合计 |
| --- | --- | --- |
| `01-foundation.md` | ROOT 26, STOR 90, JOBS 37, TEST 24, TELE 32, DNS 23, WEB 53, PG 22, SCHEMA 56, CI 23 | 386 |
| `02-xmpp.md` | XMPP 91, XEP 69, AUTH 35, ENC 24, SESS 25, CONN 55, MSG 64, PRES 38, S2S 34 | 435 |
| `03-social.md` | AP 30, BLOG 30, FED 60, BRDG 25, PSUB 35, MUC 40, BOT 20 | 240 |
| `04-e2e-scenarios.md` | E2E 99（按迭代分段编号）+ `SCN-*` 字节级场景 | 99 |
| `05-interop-load-security.md` | X 60, S 60, L 20, OPS 20, DOC 10, PERF 20 | 190 |
| **合计** | | **1350** |

按迭代：I1 206 / I2 235 / I3 120 / I4 109 / I5 87 / I6 140 / I7 129 / I8 117 / I9 84 / I10 123。
按层级：U 373 / I 407 / E 205 / S 242 / X 61 / L 62。

> 计数由 `scripts/doc-consistency.sh`（`T-DOC-006`，已提前到 I1）自动核对；逐行权威以各用例文件的 `ID` 列为准。完成状态记入 `docs/TRACEABILITY.md`。

## 覆盖率规则

1. **任务覆盖**：每个 `T-*` 的「用例」列至少有一条真实存在的 `TC-*`。
2. **用例覆盖**：每条 `TC-*` 的「关联任务」列指向真实存在的 `T-*`；**且任务「用例」列必须包含所有指向它且迭代不晚于它的用例（双向一致）**——任务的「用例」列由用例侧反向生成，不允许手写后失配。
3. **迭代序**：用例的 `迭代` 不得早于其关联任务的 `迭代`（否则该迭代无法通过）；任务「用例」列**只收录迭代 ≤ 任务迭代的用例**——更晚迭代的用例可以在「关联任务」列引用该任务（作为未来回归），但不计入该任务的 DoD（例如 `TC-E2E-038`(I3) 引用 `T-MSG-005`(I2)，但 `T-MSG-005` 的 DoD 只含 I2 的 `TC-MSG-027..035`）。
4. **规范覆盖**：`docs/XMPP-DETAIL.md` 与 `PLAN.md §7` 的每个 RFC/XEP 至少有一条 `TC-*` 与一条 `T-*`，且在 `docs/protocol-matrix.md` 有同名行与目标迭代。
5. **场景覆盖**：`USER-JOURNEY.md` 每个 J 步骤及其失败分支至少映射一条 `TC-*`（见 `TRACEABILITY.md` §3）。
6. **迭代覆盖**：每个迭代的退出门禁脚本所断言的用例，必须全部在该迭代或之前出现。
7. **回归覆盖**：进入某迭代后，之前所有 `U/I/E` 用例进入永久回归集；CI 失败即阻塞发布。
8. **版本 pin**：`store-version` / 版本表行数等断言必须等于该迭代的迁移末值（I1=5、I2=9、I3=17、I4=17、I5=19、I6=26、I7=36、I8=47、I9=52、I10=56）；`TC-SCHEMA-NNN` 例外，它在**只注册到 `NNN+4` 的隔离库**上断言单迁移版本号（见 `01-foundation.md` 的 SCHEMA 段前置条件）。

## 期望值纪律

- 精确值：时间戳 UTC epoch 毫秒整数；ID 为 UUID v7 文本（断言格式而非固定值）；布尔落库 `0/1`。
- XML 断言用确定性属性顺序的 golden 字符串或 SXML 结构等价；JSON 断言用 JCS 规范化后比较。
- 错误断言必须给出具体条件名（`bad-request`/`not-authorized`/…）与类型（`cancel`/`modify`/`auth`/`wait`）。
- 时间与随机数相关用例必须用 `(testkit clock)` / `(testkit fake-dns)` / 固定种子，禁止依赖真实时钟与网络（除非明确标 `X`/可选）。
