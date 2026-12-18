# npl-messages 执行总纲：穷尽拆分 + 完整演化路径

> 版本：v1.0（2026-12-18）
> 定位：`docs/PLAN.md` 是**架构权威**，本文是**执行权威**：把设计拆成有编号、有依赖、有用例、有验收的最小增量，并排出从首版到生产版的**完整演化路径**。
> 首版（I1 / v0.1.0）唯一目标：**两个真实客户端登录，互发消息并看到对方正文**。
> 后续演化路径（I2–I10）在本文 §6 逐版给全，并在 `docs/tasks/` 与 `docs/tests/` 中穷尽到文件/函数/用例级别。
> 任何与 `docs/PLAN.md` 冲突的架构描述，以 `docs/PLAN.md` 为准并回头修正本文。

---

## 1. 现状盘点

### 1.1 代码现状（盘点基线）

| 层 | 已落地 | 缺口 |
| --- | --- | --- |
| 根包 | `config` `context` `hooks` `lifecycle` `bridge`(规则表) `app`(doctor/migrate/serve/HTTP 4 端点) `cli`；`src/main.scm` | 无 c2s 监听、无 admin 命令、无 worker、无 lifecycle 接线、`tests/cli.scm` 缺失 |
| 存储 | 方言、迁移 1–4、内嵌数据、`db.sld` | 连接池、事务重试、blob、领域仓储全部缺失；只有 `schema_migrations`/`accounts`/`jobs`/`audit_log` 四张表 |
| 作业 | `jobs/queue.sld`（入队/认领/ack/fail/退避） | worker、租约过期、死信、outbox 投递 |
| 测试设施 | `testkit` clock/db/fixtures；`npl test` 可跑 | 无协议夹具内容、无假 DNS/TLS、无脚本化 XMPP 客户端、无 E2E/互通脚本、无 CI 配置 |
| 平台包 | `telemetry`(metrics/health/log)、`dns`(wire/resolver)、`web`(router/middleware/fetch/sse)、`dbi-postgresql`(桩) | 各包 "BUILT/待补" 部分、`web/server`、libpq 真驱动 |
| 协议包 | `pkgs/xmpp` 与 `pkgs/activity-pub` **仅有占位 `package.meta` + `package.lock`**（无 libraries / tools；原 `(display 42)` 占位入口已清理） | 一切协议代码 |
| 领域包 | 无 | `auth` `encryption` `session` `connection` `messaging` `presence` `s2s` `pubsub` `muc` `microblog` `federation` `bot` 全部 |

### 1.2 文档现状

| 文档 | 覆盖 | 粒度 |
| --- | --- | --- |
| `PLAN.md` v5.1 | 架构、包组织、协议矩阵、安全、测试策略、P0–P6 里程碑 | 阶段级（周） |
| `IMPLEMENTATION.md` | 每个文件的函数签名、"用例"描述、状态标记 | 文件级，但多数用例只有名字没有期望值 |
| `XMPP-DETAIL.md` | RFC/XEP 逐项、命名空间、XML 样例、部分用例表 | 规范级，部分有用例期望 |
| `USER-JOURNEY.md` | J1–J13 场景步骤→文件/函数 | 场景级，失败分支是散文 |
| `protocol-matrix.md` | 协议条目与 planned 状态 | 全表 `planned`，无用例路径 |
| `schema-migrations.md` | 版本 1–4 登记表 | 后续所有业务表未登记 |
| `adr/0001..0003` | 平台库、SQL 方言、连接 I/O 模型 | 决策级 |

### 1.3 为什么"还是不够详细"（逐条差距）

| # | 差距 | 后果 | 本文/配套文档补齐 |
| --- | --- | --- | --- |
| 1 | P0–P6 是 6 个粗阶段，无阶段内任务编号与依赖顺序 | 无法回答"下一个该写哪个文件" | `docs/tasks/*` 约 450 条 `T-*` 任务，含依赖列 |
| 2 | 阶段内没有"最小可演示切片" | P1 需 5–7 周才能看到消息 | I1 垂直切片，首版即两人互发消息 |
| 3 | `IMPLEMENTATION.md` 的"用例"多为名称（如"合法 ping 返回 result"），无输入/期望值/自动化方式 | 无法判定完成 | `docs/tests/*` 每条 `TC-*` 给出前置、输入、步骤、可断言期望 |
| 4 | 无测试用例 ID，函数与用例无法一对一 | 覆盖率不可审计 | 任务行绑定 `TC-*`；`docs/TRACEABILITY.md` 反查 |
| 5 | 无迭代归属、无进入/退出条件、无 out-of-scope | 范围膨胀 | §5/§6 每版给出进入条件、退出门禁、明确不做 |
| 6 | 无版本间演化路径：谁依赖谁、数据如何迁移、旧协议如何兼容、回归怎么跑 | 后续版本不可规划 | §6 演化图 + 每版"升级路径/兼容性/回归" |
| 7 | `protocol-matrix.md` 全 planned，无目标迭代与用例 | 协议完成度不可追踪 | `TRACEABILITY.md` 协议→任务→用例→迭代矩阵 |
| 8 | 迁移只登记 4 版；P1+ 所需表无版本计划 | 建表随意、双后端不可控 | `T-SCHEMA-*` 把 0005…00NN 按迭代排入，并绑定 `docs/schema-migrations.md` 流程 |
| 9 | `USER-JOURNEY.md` 失败分支无用例 | 失败路径不受测 | `TC-*` 中每场景含负例/边界/攻击向量 |
| 10 | 测试策略表只有层次，没有具体场景、夹具内容、脚本 | 无法执行 | `docs/tests/04-e2e-scenarios.md` 给出字节级流与脚本；`05-*` 给出互通/压测/安全脚本 |
| 11 | 安全清单（PLAN §8）没有转成用例 | 安全项无法验收 | `T-SEC-*` / `TC-S-*` |
| 12 | 无 CI/双后端矩阵/互通 Docker 的落地任务 | CI 永远在"以后" | `T-CI-*` 与 `TC-X-*` |
| 13 | 无运维交付（ops.md、deploy/、备份演练、升级手册）的任务化 | 生产化悬空 | `T-OPS-*` / `T-DOC-*` |
| 14 | 状态标记静态（TESTED/BUILT/STUB/TODO），无迭代账本 | 进度不可查 | §7 状态账本规则 + `TRACEABILITY.md` 完成度表 |
| 15 | `AGENTS.md` §7 要求"一次一个小增量、必须带测试"，但没有可挑选的任务队列 | 约定空转 | §7.4 下一个任务选取算法 |
| 16 | 无跨文档一致性校验规则 | 文档互相矛盾 | `TRACEABILITY.md` §5 一致性检查清单 |

---

## 2. 拆分原则与 ID 体系

### 2.1 拆分原则

1. **垂直切片优先**：I1 从 socket 到正文走通一条完整链路，不做水平分层式的"先写完所有库"。
2. **一个任务 = 一个清晰小增量**：一个文件（或文件内一个独立子功能）+ 一组能立刻跑的用例，符合 `AGENTS.md` §7.1。
3. **任务必须可验收**：绑定 `TC-*` 用例，且有明确期望值；无用例或期望值的条目不合格（沿用 `IMPLEMENTATION.md` §24）。
4. **依赖只向下**：遵守 `PLAN.md` §4.2 的分层与 `AGENTS.md` §4 的依赖纪律；任务行 `依赖` 列写前置任务 ID。
5. **每个迭代必须可演示**：有启动命令、有逐步脚本、有断言、有退出门禁；后续版本不得破坏前一版本的演示脚本（回归规则 §7.3）。
6. **规范纪律**：精确数值/时间戳/ID/SQL 遵循 `AGENTS.md` §5；新增表先写 SQL 源文件再跑 `scripts/gen-migrations.scm` 并登记 `docs/schema-migrations.md`。
7. **偏离必须登记**：I1 为快速可见，允许"仅 loopback 明文 PLAIN"这一处对 RFC 6120 的显式偏离（§5.7），I2 必须移除并把移除动作写成任务 `T-CONN-009`。

### 2.2 ID 体系

| 类型 | 格式 | 例子 | 存放 |
| --- | --- | --- | --- |
| 任务 | `T-<域>-NNN` | `T-XMPP-004` | `docs/tasks/0*.md` |
| 用例 | `TC-<域>-NNN` | `TC-XMPP-012` | `docs/tests/0*.md` |
| 场景 | `SCN-<迭代>-NN` | `SCN-I1-01` | `docs/tests/04-e2e-scenarios.md` |
| 迭代 | `I1`…`I10`，对应版本 `v0.1.0`…`v1.0.0` | `I1` = `v0.1.0` | 本文 §5/§6 |
| 迁移 | `0005_<name>.sql`… | `0005_account_credentials.sql` | `pkgs/storage/migrations/`、`docs/schema-migrations.md` |

域代码：`ROOT STOR JOBS TEST TELE DNS WEB PG SCHEMA CI XMPP XEP AUTH ENC SESS CONN MSG PRES S2S AP BLOG FED BRDG PSUB MUC BOT SEC PERF OPS DOC E2E X L S`。

### 2.3 用例层级

| 码 | 层级 | 执行方式 |
| --- | --- | --- |
| `U` | 单元 | `npl test` / `(npl test)`，SRFI 64 兼容 |
| `I` | 集成（无外部依赖） | `testkit` 内存 SQLite + fake clock + 进程内客户端 |
| `E` | 端到端 | 真实 `messages serve` 进程 + 真实 TCP/HTTP 字节 |
| `X` | 互通 | Docker 对端（Prosody/ejabberd/Mastodon/slixmpp 等） |
| `S` | 安全/攻击 | 畸形输入、重放、SSRF、限流、TLS 扫描 |
| `L` | 负载/长稳/故障注入 | 压测客户端、soak、chaos |

### 2.4 全局完成判定（DoD）

任务行不再重复写 DoD；**所有任务统一适用**：

1. 代码落在任务行指定的文件/函数中，遵守 §2.1 纪律；
2. 任务行绑定的全部 `TC-*` 用例存在且通过（任务「用例」列由用例侧 `关联任务` 反向生成，只含迭代不晚于该任务的用例）；
3. `npl pkg resolve`（改过 `package.meta` 时）、`npl pkg check`、`npl build --lib`、`npl test` 全绿；
4. 涉及 `package.meta` 的提交 `package.lock`；涉及建表的走 §2.1.6 流程；
5. `docs/IMPLEMENTATION.md` 对应条目改为 `TESTED` 并写实测结果；协议条目同步 `docs/protocol-matrix.md` 状态、目标迭代与用例路径；
6. `docs/TRACEABILITY.md` 完成度账本勾选；
7. `sh scripts/doc-consistency.sh` 退出 0（`T-DOC-006`，**I1 起即为每次提交的检查项**）：双向绑定、ID 唯一、迭代序、依赖无环/无前向、计数、账本完整、协议矩阵覆盖、迁移版本 pin 九项断言。

---

## 3. 迭代总览与演化图

### 3.1 总览

| 迭代 | 版本 | 代号 | 一句话目标 | 主要任务域 | 退出门禁（演示） |
| --- | --- | --- | --- | --- | --- |
| **I1** | v0.1.0 | 两人互发消息 | 两个脚本化客户端走完整字节流登录并互发 `<message>` | XMPP/c2s/会话/本地路由/admin | `scripts/two-user-demo.sh` |
| I2 | v0.2.0 | 安全与离线 | TLS+SCRAM、离线消息、MAM 基础、可靠作业 | ENC/AUTH/CONN/MSG/STOR/JOBS | `scripts/tls-offline-demo.sh` |
| I3 | v0.3.0 | 完整 IM | roster/presence/订阅 + 常见 XEP | PRES/MSG/XEP/SESS | `scripts/im-demo.sh` |
| I4 | v0.4.0 | 互通与双后端 | 真实客户端/服务端互通、PG 双后端、千级并发 | CI/PG/X/PERF/CONN | `scripts/interop-c2s.sh` + CI 矩阵 |
| I5 | v0.5.0 | XMPP S2S 联邦 | 与 Prosody/ejabberd 双向 s2s | S2S/DNS/CONN/SEC | `scripts/interop-s2s.sh` |
| I6 | v0.6.0 | ActivityPub 身份与端点 | WebFinger/Actor/Inbox/Outbox/验签 | AP/FED/WEB/SCHEMA | `scripts/ap-actor-demo.sh` |
| I7 | v0.7.0 | 微博桥接与联邦投递 | `@alice@domain` 发帖到 Mastodon 并被回复 | BLOG/BRDG/FED/JOBS/XEP | `scripts/bridge-demo.sh` + Mastodon 互通 |
| I8 | v0.8.0 | 群聊与发布订阅 | MUC/PEP/PubSub + 高级消息 XEP | MUC/PSUB/MSG/XEP | `scripts/muc-pubsub-demo.sh` |
| I9 | v0.9.0 | 上传 / WebSocket / Bot | 浏览器登录、上传、组件 bot、推送 | WEB/BOT/CONN/XEP | `scripts/ws-upload-demo.sh` |
| I10 | v1.0.0 | 生产加固与规模化 | 多节点、备份、反滥用、审计、长稳 | OPS/DOC/SEC/PERF/CI | `scripts/production-check.sh` |

> 每个迭代的任务数与用例数的**精确计数**见 `docs/tasks/README.md` 与 `docs/tests/README.md` 的计数表；任务↔用例↔迭代的逐行对应见 `docs/TRACEABILITY.md`。

### 3.2 演化依赖图（严格顺序，允许相邻并行）

```
I1 v0.1.0 两人互发消息
  └─ I2 v0.2.0 安全与离线
       └─ I3 v0.3.0 完整 IM
            ├─ I4 v0.4.0 互通与双后端 ──────┐
            └─ (I6 前置：web/TLS 能力)        │
                 I5 v0.5.0 S2S 联邦 ←─────────┘   (I5 与 I6 可并行，共用 I4 的 TLS/双后端)
                      └─ I6 v0.6.0 AP 身份与端点
                           └─ I7 v0.7.0 微博桥接与联邦投递
                                ├─ I8 v0.8.0 群聊与发布订阅
                                └─ I9 v0.9.0 上传/WS/Bot   (I8/I9 可并行)
                                     └─ I10 v1.0.0 生产加固与规模化
```

**跨版本硬依赖（不可跳过）**：

| 前置 | 后置 | 原因 |
| --- | --- | --- |
| I1 `T-CONN-001` 传输抽象 | I2 STARTTLS / I9 WebSocket | TLS 与 WS 都是同一 `io-pump` 上的传输层替换 |
| I1 `T-CONN-014` 出站唤醒原语 | I2 `T-CONN-005` 事件循环 / I5 s2s 域队列 / I10 多节点路由 | 所有"其它线程投递 → 所有者线程写出"都走同一个 waker；I2 只在其上补定时器与 would-block |
| I1 `T-SESS-*` 出站队列 | I2 离线/I3 Carbons/I10 多节点路由 | 所有投递都经有界出站队列 |
| I2 SCRAM / 通道绑定 | I5 SASL EXTERNAL / I9 SASL2 | 认证框架与 CB 能力复用 |
| I2 `T-XEP-020` RSM | I2 `T-XEP-021` MAM / I3 归档分页 | RSM 已从 I3 提前到 I2（MAM 分页依赖它） |
| I2 `T-STOR-*` 池/重试 / `T-JOBS-*` worker | I7 投递 / I10 多节点 | 出站投递依赖事务+outbox+租约 |
| I3 roster/presence | I5 s2s presence 扇出 / I7 桥接 roster 映射 | 订阅状态机是联邦与桥接的规范数据 |
| I4 双后端 CI | I6/I7/I8 所有建表迁移 | 每版新增表必须在双后端矩阵跑通（**风险**：PG 驱动是 I6–I10 的串行瓶颈，见 §5.7 B） |
| I4 客户端互通基线 | I8 MUC/PubSub 互通 | 复用同一套 Docker 夹具与断言库 |
| I6 验签流水线 | I7 入站活动→微博对象 | 桥接接在已验签的 inbox 之后 |
| I6 集合/Actor | I8 PEP 节点投影 | 借用集合分页与 ID 映射 |
| I1–I9 全部回归脚本 | I10 升级/回滚手册 | 升级演练必须跑全量回归 |

### 3.3 版本间兼容与升级通则

1. **Schema**：只增不改；每版新增迁移在 `docs/schema-migrations.md` 登记；`messages migrate` 幂等；升级前 `doctor` 校验版本；I10 提供回滚手册但**不提供向下迁移 SQL**（回滚=恢复备份 + 旧二进制）。
2. **协议兼容**：从 I2 起强制 STARTTLS，I1 的明文偏离被移除；后续版本**只增 feature 不删 feature**，`stream-features` 与 disco#info 单调增长；`protocol-matrix.md` 记录每版新增条目。
3. **回归**：每个迭代的 CI 必须跑 I1–当前迭代**全部** `TC-U/TC-I/TC-E` 用例与全部历史演示脚本；新增失败即阻塞发布。
4. **配置兼容**：新增配置项必须有默认值；旧配置文件在新版本可启动（`T-ROOT-003` 的 `config-valid?` 回归用例逐版扩充）。
5. **数据兼容**：表加列用 `ALTER TABLE ... ADD COLUMN` 或新表，不改写已有列语义；JSON 以 `TEXT` 存（PLAN §6.3）。

---

## 4. 文档地图

```
docs/
├── PLAN.md                    架构权威（不改其架构结论）
├── EXECUTION-PLAN.md          本文：分析、ID 体系、迭代与演化路径、验收规则
├── TRACEABILITY.md            任务↔用例↔迭代↔协议↔Journey 追溯矩阵与完成度账本
├── tasks/
│   ├── README.md              图例、计数、全局 DoD、选取下一个任务的算法
│   ├── 01-foundation.md      ROOT/STOR/JOBS/TEST/TELE/DNS/WEB/PG/SCHEMA/CI
│   ├── 02-xmpp.md             XMPP/XEP/AUTH/ENC/SESS/CONN/MSG/PRES/S2S
│   ├── 03-social.md           AP/BLOG/FED/BRDG/PSUB/MUC/BOT
│   └── 04-release.md         OPS/DOC/SEC/PERF
├── tests/
│   ├── README.md              图例、层级、场景索引、覆盖率规则
│   ├── 01-foundation.md       TC-U/I 底座用例
│   ├── 02-xmpp.md             TC-U/I/E XMPP 用例
│   ├── 03-social.md           TC-U/I/E AP/微博/群聊用例
│   ├── 04-e2e-scenarios.md    SCN-* 字节级端到端场景（含 I1 两人互发消息）
│   └── 05-interop-load-security.md  TC-X/TC-S/TC-L 互通、安全、负载用例
├── IMPLEMENTATION.md / XMPP-DETAIL.md / USER-JOURNEY.md   规范细节（被引用）
├── protocol-matrix.md / schema-migrations.md / adr/          状态登记（被更新）
```

---

## 5. I1 / v0.1.0「两人互发消息」详细设计

> 本节是首版的**可执行说明书**：实现顺序、字节流、脚本、断言、明确不做、偏离登记。

### 5.1 目标与验收口径

启动一个 `messages serve` 进程，两个独立的客户端（`alice@localhost`、`bob@localhost`）分别完成：TCP 连接 → 流头 → 认证 → 资源绑定 → 上线；alice 发 `<body>hello bob</body>`，bob 收到；bob 回复 `<body>hi alice</body>`，alice 收到。全过程用脚本自动断言，无需人工点击。

> 口径说明：I1 的两个客户端是 `testkit` 脚本化客户端（走完整真实 TCP 字节流），**不是真实 XMPP 客户端**——I1 只允许 loopback 明文 PLAIN，真实客户端会拒绝明文 SASL。真实客户端互通是 I4 的门禁（`TC-X-001..005`）。

**退出门禁（全部满足才算 I1 完成）**：

1. `npl pkg check` / `npl build --lib` / `npl test` 全绿；
2. `npl run messages doctor` 全 `[OK]`；
3. `scripts/two-user-demo.sh` 退出码 0，打印可核对的字节级收发记录；
4. `SCN-I1-01` 主场景与 `SCN-I1-02`…`SCN-I1-06` 负例组全部通过（5 个负例场景与 `TC-E2E-010..015` 的一一映射见 `docs/tests/04-e2e-scenarios.md`）；
5. **空闲接收方断言通过**：bob 绑定后不再发送任何字节，仍能在 `500ms` 内收到 alice 的消息（`TC-CONN-053`）——证明投递由 `T-CONN-014` 的 waker 唤醒，而不是读循环顺带写出；
6. 日志中**不出现**消息正文与口令（`TC-E2E-014`，由 I1 的 `T-TELE-011` 日志脱敏基线保证）；
7. `docs/protocol-matrix.md` 中 I1 涉及的 **5 项**标为 `done` 并写入用例路径（矩阵按 I1 可验收粒度拆行，拆行本身是 `T-DOC-001` 的一部分）：
   - RFC 6120 流 / stanza / 错误（`T-XMPP-001..005`，`TC-XMPP-001..035`）
   - 资源绑定 / stream features（`T-XMPP-006`、`T-XMPP-008`，`TC-XMPP-036..039`、`TC-XMPP-047..052`）
   - RFC 7622 JID（**I1 子集**：ASCII 大小写归一；PRECIS/IDNA 全量在 I2，`TC-XMPP-018..023`）
   - RFC 6121 **本地消息路由**（`T-MSG-001`，`TC-MSG-001..010`；roster/presence 拆为独立行、I3 交付）
   - SASL PLAIN（标注"I1 loopback 明文偏离，I2 由 `T-CONN-009` 移除"，`TC-XMPP-040..046`）
8. `sh scripts/doc-consistency.sh` 退出 0（`T-DOC-006`，I1 起即为门禁的一部分）。

### 5.2 明确不做（Out of scope）

TLS/STARTTLS、SCRAM、JID PRECIS/IDNA、roster/presence/订阅、离线消息、MAM、Carbons、SM、disco、所有 XEP（除 bind 必需的 SASL PLAIN）、s2s、ActivityPub、WebSocket、上传、PG 驱动、多节点、限流/审计/反滥用。

> **在范围内但易被误认为"以后再说"的两项**：
> 1. **出站唤醒原语**（`T-CONN-014`，poll-set + waker 最小集）——没有它，"bob 空闲时收到 alice 的消息"在架构上不成立；定时器与 would-block 留给 I2 的 `T-CONN-005`。
> 2. **日志脱敏基线**（`T-TELE-011`）——门禁第 6 条要求日志不含正文与口令，因此 I1 必须有最小日志接入点（复用现有 `telemetry/log.sld`），不能推到 I2。

### 5.3 I1 全部任务（42 个，按依赖拓扑序）

> 本表由 `docs/tasks/` 的 `迭代` 列 + `依赖` 列**拓扑排序生成**（`scripts/doc-consistency.sh` 校验无环、无前向依赖）。
> 关键路径为 `T-SCHEMA-001 → T-STOR-001..003 → T-AUTH-001/002 → T-XMPP-001..008 → T-SESS-001/002 → T-CONN-001/014/002/003 → T-MSG-001 → T-ROOT-002/003 → T-TEST-001/003 → T-E2E-001`；
> `T-CI-*`、`T-SEC-001`、`T-TELE-012`、`T-TEST-016`、`T-DOC-006` 与关键路径并行，只要求在 I1 门禁前完成。

| 序 | 任务 | 标题 | I1 内依赖 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | `T-CI-001` | 门禁脚本 | — | TC-CI-001..003, TC-CI-014 |
| 2 | `T-CI-002` | 全包测试清单 | `T-CI-001` | TC-CI-021 |
| 3 | `T-CI-003` | pkg 纪律检查 | `T-CI-001` | TC-CI-004 |
| 4 | `T-CONN-001` | 传输抽象 | — | TC-CONN-001..003 |
| 5 | `T-DOC-006` | 文档一致性检查 | `T-CI-001` | TC-DOC-006 |
| 6 | `T-ROOT-001` | 配置扩展 | — | TC-ROOT-001..006 |
| 7 | `T-ROOT-004` | context 扩展 | — | TC-ROOT-007, TC-ROOT-016 |
| 8 | `T-ROOT-006` | CLI admin 子命令 | — | TC-ROOT-011..013 |
| 9 | `T-SCHEMA-001` | 0005 凭据 | — | TC-SCHEMA-001 |
| 10 | `T-SESS-001` | 会话注册表 | — | TC-E2E-005, TC-SESS-001..006 |
| 11 | `T-SESS-002` | 有界出站队列 | `T-SESS-001` | TC-SESS-007..010 |
| 12 | `T-STOR-001` | 迁移生成幂等 | — | TC-STOR-001..003, TC-STOR-013..015 |
| 13 | `T-STOR-002` | 通用仓储助手 | `T-STOR-001` | TC-STOR-004..012, TC-STOR-035, TC-STOR-037..040 |
| 14 | `T-STOR-003` | 账户仓储 | `T-STOR-002`, `T-SCHEMA-001` | TC-STOR-030..031 |
| 15 | `T-TELE-012` | P0 遥测基线回归固化 | — | TC-TELE-001..003, TC-TELE-010..016, TC-TELE-019..020 |
| 16 | `T-TEST-016` | P0 testkit 基线回归固化 | — | TC-TEST-001..003, TC-TEST-005, TC-TEST-012..013, TC-TEST-015, TC-TEST-018 |
| 17 | `T-XMPP-001` | 增量 XML 流解析器 | — | TC-E2E-009, TC-E2E-013, TC-XMPP-001..012 |
| 18 | `T-XMPP-002` | 序列化 | `T-XMPP-001` | TC-XMPP-013..017 |
| 19 | `T-XMPP-003` | JID 子集 | `T-XMPP-001` | TC-XMPP-018..023 |
| 20 | `T-XMPP-004` | stanza | `T-XMPP-001` | TC-XMPP-024..029 |
| 21 | `T-XMPP-005` | 错误子集 | `T-XMPP-002` | TC-XMPP-030..035 |
| 22 | `T-XMPP-006` | stream features | `T-XMPP-002` | TC-XMPP-036..039 |
| 23 | `T-XMPP-008` | 资源绑定 | `T-XMPP-003` | TC-E2E-004, TC-XMPP-047..052 |
| 24 | `T-AUTH-001` | 账户与口令验证 | `T-STOR-003`, `T-SCHEMA-001` | TC-AUTH-001..005, TC-E2E-011 |
| 25 | `T-AUTH-002` | admin 命令 | `T-ROOT-006`, `T-AUTH-001` | TC-AUTH-006..008, TC-TEST-021 |
| 26 | `T-CONN-014` | 出站唤醒原语 | `T-CONN-001`, `T-SESS-002` | TC-CONN-052..054 |
| 27 | `T-MSG-001` | 本地在线路由 | `T-XMPP-004`, `T-SESS-002` | TC-E2E-006..008, TC-E2E-012, TC-MSG-001..010 |
| 28 | `T-SEC-001` | XML 攻击向量 | `T-XMPP-001` | TC-S-001..008 |
| 29 | `T-TEST-002` | 协议夹具 | `T-XMPP-001` | TC-TEST-004, TC-TEST-007..008, TC-TEST-017, TC-TEST-020 |
| 30 | `T-XMPP-007` | SASL PLAIN | `T-AUTH-001` | TC-E2E-003, TC-XMPP-040..046 |
| 31 | `T-CONN-002` | c2s 监听器与 I/O 泵 | `T-ROOT-001`, `T-CONN-001`, `T-CONN-014`, `T-XMPP-001`, `T-SESS-002` | TC-CONN-004..012, TC-E2E-002 |
| 32 | `T-CONN-003` | 会话状态机 | `T-XMPP-006`, `T-XMPP-007`, `T-XMPP-008` | TC-CONN-013..020, TC-E2E-010, TC-E2E-015 |
| 33 | `T-ROOT-002` | serve 组装 | `T-CONN-002` | TC-ROOT-010, TC-ROOT-014..015, TC-TEST-021 |
| 34 | `T-ROOT-003` | hooks 接线 | `T-ROOT-002`, `T-MSG-001` | TC-ROOT-008..009 |
| 35 | `T-ROOT-005` | 优雅停机 | `T-ROOT-002` | TC-ROOT-017 |
| 36 | `T-TELE-001` | c2s 指标 | `T-ROOT-002` | TC-E2E-014, TC-TELE-026 |
| 37 | `T-TELE-011` | 日志脱敏基线 | `T-TELE-001` | TC-E2E-014, TC-S-008 |
| 38 | `T-TEST-001` | 脚本化 XMPP 客户端 | `T-CONN-002` | TC-TEST-006, TC-TEST-016 |
| 39 | `T-TEST-003` | E2E harness | `T-TEST-001` | TC-TEST-022 |
| 40 | `T-E2E-001` | 两人互发消息演示 | `T-TEST-003` | TC-E2E-001..015 |
| 41 | `T-CI-004` | 演示脚本纳入 | `T-E2E-001` | TC-CI-022 |
| 42 | `T-DOC-001` | I1 账本更新 | `T-E2E-001` | TC-DOC-001 |

> 说明：
> 1. 表中「I1 内依赖」只列同属 I1 的前置；**不存在跨迭代前向依赖**：不会出现 `T-CONN-002` 依赖 I2 的 `T-CONN-004`，实际方向是 I2 的 `T-CONN-004` 依赖 I1 的 `T-CONN-002`。
> 2. `T-CONN-014`（出站唤醒原语）必须先于 `T-CONN-002` 完成，否则 `io-pump` 会阻塞在 `transport-read!` 上，空闲接收方收不到消息。
> 3. `T-STOR-001..003` 是 `T-AUTH-001` 的硬前置（账户仓储），`T-TEST-003`（E2E harness）是 `T-E2E-001` 的硬前置——早期版本的本表遗漏了这四项，已修正。
> 4. 每个任务的交付物、完整依赖与用例以 `docs/tasks/01-foundation.md`、`docs/tasks/02-xmpp.md`、`docs/tasks/04-release.md` 为准。

### 5.4 字节级会话流（`SCN-I1-01` 摘录）

以 `domain=localhost`、端口 `52220`、`allow-plaintext=#t` 为例（`C1`=alice，`C2`=bob；`\0` 表示 NUL）：

```
C1→S  <?xml version='1.0'?><stream:stream to='localhost' version='1.0'
       xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>
S→C1  <?xml version='1.0'?><stream:stream id='<uuid-v7>' from='localhost' version='1.0'
       xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>
S→C1  <stream:features><mechanisms xmlns='urn:ietf:params:xml:ns:xmpp-sasl'>
         <mechanism>PLAIN</mechanism></mechanisms></stream:features>
C1→S  <auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>AGFsaWNlAHMzY3JldA==</auth>
                                            // base64("\0alice\0s3cret")
S→C1  <success xmlns='urn:ietf:params:xml:ns:xmpp-sasl'/>
C1→S  （新流头，同上）
S→C1  （新流头 + id）+ <stream:features><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></stream:features>
C1→S  <iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>
S→C1  <iq type='result' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'>
         <jid>alice@localhost/<uuid-v7></jid></bind></iq>
C2→S  （bob 同样流程，得到 bob@localhost/<uuid-v7>）
C1→S  <message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>
S→C2  <message from='alice@localhost/<uuid-v7>' to='bob@localhost/<uuid-v7>'
        type='chat' id='m1'><body>hello bob</body></message>
C2→S  <message to='alice@localhost' type='chat' id='m2'><body>hi alice</body></message>
S→C1  <message from='bob@localhost/<uuid-v7>' to='alice@localhost/<uuid-v7>'
        type='chat' id='m2'><body>hi alice</body></message>
C1→S  </stream:stream>
S→C1  </stream:stream> 然后排空队列、关闭 socket
```

**断言**：`id` 原样回传；`from` 由服务端强制为发送者的 full JID；`to` 被重写为接收者的 full JID；`<body>` 文本逐字节一致；UTF-8 中文正文同样一致（`TC-E2E-006`）；**bob 在收到 `m1` 之前不发送任何字节**（`TC-CONN-053`，投递由 `T-CONN-014` 的 waker 唤醒）。

### 5.5 演示脚本

```sh
sh scripts/two-user-demo.sh
# 内部：
#   DB="${TMPDIR:-/tmp}/messages-demo-$$.db"; rm -f "$DB"
#   MESSAGES_DOMAIN=localhost MESSAGES_XMPP_HOST=127.0.0.1 \
#   MESSAGES_XMPP_PORT=52220 MESSAGES_ALLOW_PLAINTEXT=1 \
#     MESSAGES_DB_DSN="$DB" npl run messages serve &
#   npl run messages admin add-user alice --password s3cret
#   npl run messages admin add-user bob   --password hunter2
#   启动 tests/e2e/two-users.scm 两个客户端，逐条断言 SCN-I1-01..06
#   输出：transcript 文件 + "two-user demo passed"；trap 杀进程并删除 $DB
```

> **DSN 必须是临时文件，不能用 `:memory:`**：`admin add-user` 是独立进程，`:memory:` 库不跨进程共享，账号会写进 `serve` 进程看不到的库里，认证必然失败（`TC-TEST-021` 断言 serve 运行中并发执行 admin CLI 的可见性与无 `SQLITE_BUSY`）。
> 口令经 `--password` 传入会出现在进程 argv（`ps` 可见）；I1 接受这一风险但**日志与数据库不得出现明文**（`TC-AUTH-006`、`TC-E2E-014`），I2 起改为 `--password-stdin`/环境变量（`T-AUTH-002` 的后续加固）。

`SCN-I1-02`…`SCN-I1-06`（负例）：错误口令、发往不存在本地 JID、未认证先发 stanza、DTD/超深/超大 stanza、流关闭与重连后旧会话不残留。场景与用例的一一映射见 `docs/tests/04-e2e-scenarios.md`。

### 5.6 分层与依赖合规

I1 新增/改动包：`pkgs/xmpp`(L1)、`pkgs/auth`(L2)、`pkgs/session`/`pkgs/connection`/`pkgs/messaging`(L3)、根 `messages/*`(L4)；`connection` 只依赖 `xmpp`+`session`，`messaging` 只依赖 `session`+`storage`，跨模块协作走 `hooks`（符合 `AGENTS.md` §4 与 `PLAN.md` §4.2）。

### 5.7 显式偏离登记

**A. I1 对 RFC/约定的偏离（只允许存在到 I2 结束）**

| 项 | RFC/约定 | I1 行为 | 移除任务 | 移除迭代 | 断言偏离已消失的用例 |
| --- | --- | --- | --- | --- | --- |
| 明文 SASL | RFC 6120 §5 / RFC 7590 要求先 STARTTLS | 仅当 `xmpp-host=127.0.0.1` 且 `allow-plaintext=#t` 时允许 PLAIN；其它绑定直接拒绝启动 | `T-CONN-009` | I2 | `TC-CONN-040`、`TC-E2E-019`、`TC-S-009`、`TC-XMPP-072` |
| 口令验证子 | 规范要求 SCRAM 验证子 | 用 Argon2id 哈希 + PLAIN | `T-AUTH-010` | I2 | `TC-AUTH-027..030`、`TC-XMPP-074..078` |
| 全量 JID PRECIS | RFC 7622 | 仅 ASCII 大小写归一与基本字符校验 | `T-XMPP-009` | I2 | `TC-XMPP-053..062` |
| 离线投递 | RFC 6121 | 收方离线返回 `recipient-unavailable` | `T-MSG-004` | I2 | `TC-MSG-020..026`、`TC-E2E-023..024` |
| 未支持 stanza | RFC 6120 §8.2 要求对未知/未实现 stanza 回错误 | I1 只有 message 路由；bound 之后收到 `<presence>`/`<iq>`/未知顶层元素必须回 `service-unavailable`/`feature-not-implemented` 且不断链（**I1 即必须实现**，不能留到 I3） | — | I1 内 | `TC-CONN-055` |

**B. 本执行总纲对 `PLAN.md` 门禁的偏离（需在 PLAN 侧确认或回写）**

| 项 | `PLAN.md` 原文门禁 | 本总纲的安排 | 风险与处置 |
| --- | --- | --- | --- |
| P0 双后端 | "双数据库跑通同一套迁移/事务/作业测试" | PG 驱动（`T-PG-001..012`）推到 **I4**；I1–I3 只跑 SQLite，`pkgs/dbi-postgresql` 目前是桩 | I1–I3 的迁移只经 SQLite 验证；I4 用 `TC-STOR-041..060`/`TC-PG-001..022` 一次性补齐双后端。若 PG 延期，I5–I10 的"双后端"要求全部阻塞 → 建议把 PG 改为与 I5/I6 并行的独立赛道并设决策点 |
| P0 阻塞卸载压测 | "压测确认阻塞调用不卡住虚拟线程 carrier" | `T-CONN-007`（helper 池）在 I2、`T-PERF-002`（千级并发）在 I4 | I1/I2 无门禁覆盖 carrier 阻塞风险 → 建议在 I2 门禁加一条"Argon2id/DBI 调用不阻塞 carrier"的最小断言（`TC-CONN-038` 提前到 I2 门禁） |
| P1 客户端互通 | "与 Prosody/ejabberd 客户端互通；Slixmpp/Conversations 可登录…" | 推到 **I4**（`TC-X-001..005`） | I1–I3 只用脚本化客户端自测，"能登录真实客户端"这一风险到 I4 才暴露 → 建议 I2 末做一次 slixmpp 冒烟（不作为门禁） |

---

## 6. 后续演化路径（I2–I10 逐版给全）

> 每版格式统一：**进入条件 / 目标与范围 / 关键任务族 / 用例族 / 退出门禁 / 明确不做 / 升级路径与兼容性 / 风险与回滚**。
> 任务全集在 `docs/tasks/`，用例全集在 `docs/tests/`；本节给的是把两者按版本串起来的路径。

### I2 / v0.2.0「安全与离线」

- **进入条件**：I1 退出门禁全绿。
- **目标**：把 I1 的明文演示升级为"可安全登录 + 断线不丢消息"的单机服务。
- **关键任务族**：`T-CONN-004` STARTTLS + `(npl tls)` 异步会话、`T-CONN-005` poll-set 事件循环补齐（在 I1 `T-CONN-014` 最小集之上加定时器/would-block）、`T-CONN-009` 移除明文偏离、`T-ENC-*` 主密钥/TLS 策略/通道绑定、`T-AUTH-010..` SCRAM-SHA-256(-PLUS)/SHA-1(-PLUS)/验证子/失败节流、`T-XMPP-009` PRECIS/IDNA 全量、`T-XMPP-010` 错误条件全表、`T-MSG-004/005` 离线消息与 MAM 基础、`T-XEP-020` RSM（**从 I3 提前**，MAM 分页依赖它）、`T-XEP-021` MAM 编解码、`T-XEP-001/002/005/006/007` ping/disco/time/version/IBR、`T-XEP-003` CSI 与 `T-XEP-004` Last Activity（**I2 只交付编解码与状态/查询**，压制与权限判定在 I3 由 `T-PRES-003`/`T-PRES-009` 接入）、`T-STOR-004..012` 池/重试/blob/JSON/离线/归档/凭据/事务/审计仓储、`T-JOBS-001..007` worker/租约/死信/handler/限速/停机/outbox、`T-JOBS-016` 队列基线回归、`T-TELE-002..005` 日志/审计/关联 ID/health、`T-TEST-004..007` golden/fake-tls/fake-dns/clock、`T-DNS-001..004` wire/缓存/超时/resolv.conf。
- **用例族**：`TC-CONN-021..040`、`TC-XMPP-053..079`（含 RFC 5802/7677 向量）、`TC-AUTH-009..033`、`TC-ENC-001..015`、`TC-MSG-011..016`/`TC-MSG-020..035`、`TC-STOR-016..040`/`TC-STOR-079..081`/`TC-STOR-089`、`TC-JOBS-001..020`/`TC-JOBS-031..032`/`TC-JOBS-037`、`TC-XEP-001..009`/`TC-XEP-029..038`、`TC-E2E-017`/`TC-E2E-019..029`（`SCN-I2-01` TLS 登录收发、`SCN-I2-02` 离线→上线补投、`SCN-I2-03` 杀进程后重启补投）。
- **退出门禁**：`scripts/tls-offline-demo.sh`；`openssl s_client -starttls xmpp` 握手成功；明文 SASL 被拒（`TC-CONN-040`、`TC-E2E-019`、`TC-S-009`）；断线消息在重连后按序送达；`doctor` 增加证书/迁移版本检查并通过；**Argon2id/DBI/DNS 调用不阻塞 carrier（`TC-CONN-038`，补 PLAN P0 门禁）**。
- **明确不做**：roster/presence、s2s、AP、MUC、PG 真驱动。
- **升级路径**：迁移 `0006_scram_credentials.sql`、`0007_offline_messages.sql`、`0008_archive_messages.sql`、`0009_sm_states.sql`（I2 建表、I3 由 `T-SESS-004` 启用）；旧 `account_credentials` 保留并在首次 SCRAM 登录时惰性生成验证子；配置文件新增项全带默认值，I1 配置可直接启动（届时因强制 TLS 需提供证书，脚本自动生成本地自签证书）。
- **风险与回滚**：异步 TLS 引擎与 poll-set 组装是最大风险（`PLAN.md` §11.1）；先做单连接 spike（`T-CONN-008`）再上并发；失败时回滚到 v0.1.0 二进制 + 备份 DB（新增表不破坏旧列）。

### I3 / v0.3.0「完整 IM」

- **进入条件**：I2 全绿。
- **目标**：真实 IM 客户端日常功能完整：好友、在线状态、多端同步、回执、归档。
- **关键任务族**：`T-PRES-*` roster/版本/订阅状态机/presence 广播/聚合/blocking/caps/vcard/avatar/last-activity、`T-MSG-*` Carbons/SM/回执/聊天状态/更正/标记/稳定 ID/撤回/表情/回复/EME/CSI/push 预留、`T-XEP-*` 对应子库、`T-SESS-*` SM 恢复态与优先级、`T-SCHEMA-*` roster 系列表、`T-CONN-*` stanza 限额与背压。
- **用例族**：`TC-PRES-*`、`TC-MSG-040..`、`TC-XEP-*`、`TC-E2E-030..`（`SCN-I3-01` 加好友互订阅、`SCN-I3-02` 双资源 Carbons、`SCN-I3-03` SM 断线恢复、`SCN-I3-04` MAM 分页）。
- **退出门禁**：`scripts/im-demo.sh` 用两个脚本客户端走完加好友→presence→消息→回执→更正→MAM 查询；`SCN-I3-01..06` 全过；I1/I2 全部回归脚本仍过。
- **明确不做**：XEP-0479 正式合规套件、s2s、AP、MUC/PubSub。
- **升级路径**：新增迁移 `0010_roster_items.sql` … `0017_message_reactions.sql`（roster、订阅、屏蔽、vCard、头像、caps、表情回应；`sm_states` 与 `archive_messages` 已在 I2 建表，I3 只启用）；disco#info 从 I2 起单调增加 feature；旧客户端不认识新 feature 不影响登录。
- **风险与回滚**：订阅状态机与 Carbons 防环易出隐性 bug；用状态机表驱动用例穷举 `none/to/from/both` × `subscribe/unsubscribe/subscribed/unsubscribed`。

### I4 / v0.4.0「互通与双后端」

- **进入条件**：I3 全绿。
- **目标**：证明实现不是自娱自乐：与 Prosody/ejabberd/slixmpp/Conversations 真实互通；SQLite/PG 双后端 CI；千级并发内存/GC 基准。
- **关键任务族**：`T-PG-*` libpq 全 API + SQLSTATE 映射、`T-CI-*` CI 配置与双后端矩阵/夹具容器化、`T-CONN-*` 连接数与慢客户端清理、`T-PERF-*` 千级并发基准、`T-DOC-*` 协议矩阵与 XEP-0479 基线登记、`T-XEP-*` 补齐合规套件要求的缺口。
- **用例族**：`TC-X-*`（互通脚本）、`TC-PG-*`、`TC-PERF-*`、双后端跑同一套 `TC-STOR-*`/`TC-MSG-*`。
- **退出门禁**：`scripts/interop-c2s.sh` + CI 双后端全绿；XEP-0479 核心 + IM 配置达标项写入 `protocol-matrix.md`；`docs/benchmarks/i4.md` 记录 1000 并发内存/延迟。
- **明确不做**：s2s（I5）、AP（I6）。
- **升级路径**：无新增业务表；CI 从"只跑 SQLite"切到"矩阵"；驱动注册在 `app.sld` 保持不变。
- **风险与回滚**：libpq 构建依赖在 CI/部署固定（`PLAN.md` §11.2）；若 PG 驱动受阻，v0.4.0 可标记"PG 实验性"但**不得**删除双后端矩阵任务。

### I5 / v0.5.0「XMPP S2S 联邦」

- **进入条件**：I4 全绿（或与 I6 并行时共享 I4 的 TLS/双后端能力）。
- **目标**：两个域的用户互发消息；与 Prosody/ejabberd 双向 s2s。
- **关键任务族**：`T-DNS-*` SRV 真实解析与缓存策略、`T-S2S-*` resolver/connect/pool/dialback/EXTERNAL/identity/bidi/域队列/退避、`T-CONN-*` s2s 监听器 5269/5270、`T-SEC-*` 恶意入站流、`T-MSG-*` 跨域路由分支、`T-SCHEMA-*` 域策略表。
- **用例族**：`TC-S2S-*`、`TC-DNS-*`、`TC-X-020..`、`TC-S-030..`、`SCN-I5-01`（双域互发）、`SCN-I5-02`（SRV 优先级/权重）、`SCN-I5-03`（Dialback）。
- **退出门禁**：`scripts/interop-s2s.sh`（Prosody + ejabberd 双向）通过；证书身份校验失败拒绝（`TC-S2S-009`、`TC-ENC-019..020`）；无 SRV 回退 5269。
- **明确不做**：AP、MUC、桥接。
- **升级路径**：复用 I2 的 TLS 会话与 I4 的双后端；新增域级队列表；`from` 不信任入站流头（`PLAN.md` §8）。

### I6 / v0.6.0「ActivityPub 身份与端点」

- **进入条件**：I4 全绿；I5 可并行但非 I6 前置。
- **目标**：`@alice@domain` 可被 Fediverse 发现，并能接收/验证远端活动。
- **关键任务族**：`T-AP-*` as2/signature/webfinger/nodeinfo/collections/jsonld、`T-FED-*` actor/webfinger 端点/inbox/outbox/signature-verify/remote-cache、`T-WEB-*` HTTPS 服务/静态/HTML 净化/multipart、`T-AUTH-*` Actor 密钥、`T-SCHEMA-*` AP 系列表、`T-SEC-*` SSRF/验签流水线。
- **用例族**：`TC-AP-*`、`TC-FED-*`、`TC-S-040..`、`SCN-I6-01`（WebFinger 发现）、`SCN-I6-02`（签名 Follow 入站）、`SCN-I6-03`（重放/篡改拒绝）。
- **退出门禁**：`scripts/ap-actor-demo.sh`；Mastodon 能 WebFinger 到 `@alice@domain` 并取到 Actor；验签向量与 SSRF 用例通过。
- **明确不做**：发帖桥接与时间线（I7）。
- **升级路径**：HTTP 服务从 I1 的 4 个端点扩展为带 TLS 的路由表，旧端点保持 200；新增表全部走双后端矩阵。

### I7 / v0.7.0「微博桥接与联邦投递」

- **进入条件**：I6 全绿（I5 若并行完成则一并回归）。
- **目标**：XMPP 发帖出现在 Mastodon 时间线，远端回复回到 XMPP；AP Follow ↔ roster 订阅映射生效。
- **关键任务族**：`T-BLOG-*` posts/timeline/interactions/xep0277/可见性、`T-BRDG-*` translate/ID 映射/防回环/失败补偿、`T-XEP-*` XEP-0277 Atom 往返、`T-FED-*` delivery/moderation/media、`T-JOBS-*` outbox worker 投递语义、`T-SCHEMA-*` 微博/联邦表。
- **用例族**：`TC-BLOG-*`、`TC-BRDG-*`、`TC-FED-040..`、`TC-X-030..`（Mastodon 互操作全套）、`SCN-I7-01..06`。
- **退出门禁**：`scripts/bridge-demo.sh` + Mastodon 互通脚本；公开帖/仅关注者帖可见性正确；重放/SSRF/超大请求拒绝；投递失败可重试并从死信恢复。
- **明确不做**：MUC/PubSub完整（I8 承接 XEP-0277 的 PEP 发布路径）、WS/Bot。
- **升级路径**：`bridge.sld` 从规则表升级为真正翻译器，与 `federation`/`microblog` 由根接线（避免环，`PLAN.md` §4.2）；`posts` 表与 AP 对象 ID 映射表为新增数据。

### I8 / v0.8.0「群聊与发布订阅」

- **进入条件**：I7 全绿（I9 可并行）。
- **目标**：MUC、PEP/PubSub、XEP-0277 的 PEP 投影、高级消息 XEP 全量。
- **关键任务族**：`T-PSUB-*`、`T-MUC-*`、`T-MSG-*` 剩余 XEP、`T-XEP-*` 对应子库、`T-SCHEMA-*` pubsub/muc 表。
- **用例族**：`TC-PSUB-*`、`TC-MUC-*`、`TC-X-040..`、`SCN-I8-01..05`。
- **退出门禁**：`scripts/muc-pubsub-demo.sh` + 主流客户端互通；访问模型 5 种、角色/归属矩阵、MUC-MAM、审核删除用例通过。
- **明确不做**：WS/上传/Bot（I9）。
- **升级路径**：复用 I3 的 presence 扇出与 I7 的 Atom 模型；节点/房间均为新增表。

### I9 / v0.9.0「上传 / WebSocket / Bot / 推送」

- **进入条件**：I8 或 I7 全绿（与 I8 并行开发，合并需两者互测）。
- **目标**：浏览器客户端、文件上传、组件 bot、推送、现代认证。
- **关键任务族**：`T-WEB-*` websocket/multipart/upload/sanitize、`T-XEP-*` RFC 7395/XEP-0363/XEP-0357/SASL2/Bind2/FAST、`T-BOT-*` events/actions/component、`T-STOR-*` blob 落地、`T-CONN-*` WS 会话与 TCP 状态一致。
- **用例族**：`TC-WEB-*`、`TC-BOT-*`、`TC-E2E-050..`、`SCN-I9-01..05`。
- **退出门禁**：`scripts/ws-upload-demo.sh`；浏览器客户端经 WS 登录收发；槽位一次性/过期/配额生效；示例 bot 按权限动作。
- **明确不做**：多节点、备份体系、反滥用完备化。
- **升级路径**：WS 复用 I1 `T-CONN-001` 传输抽象；上传复用 I2 blob；SASL2 复用 I2 认证框架。

### I10 / v1.0.0「生产加固与规模化」

- **进入条件**：I1–I9 全部退出门禁与回归全绿。
- **目标**：可对外运营：多节点、可观测、备份恢复、零停机升级、反滥用/审核、长稳与安全审计、部署文档。
- **关键任务族**：`T-OPS-*`（systemd/compose/nginx/备份/升级手册/运维 runbook）、`T-DOC-*`（`ops.md`、协议矩阵定稿、已知限制、ADR 补记）、`T-SEC-*`（全量攻击面审计、限流、审计日志）、`T-PERF-*`（压测/soak/故障注入）、`T-CI-*`（发布门禁、nightly）、`T-SESS-*`/`T-JOBS-*`（PG NOTIFY 多节点路由、SM 跨节点）、`T-STOR-*`（可选对象存储 blob）。
- **用例族**：`TC-L-*`、`TC-S-*`、`TC-OPS-*`、`SCN-I10-01..04`。
- **退出门禁**：`scripts/production-check.sh`；负载/故障注入达标；备份可恢复、升级/回滚演练通过；`protocol-matrix.md` 全表状态与用例路径齐备；已知限制公开。
- **明确不做**：无（收口版本）；遗留缺口必须写入"已知限制"而非静默丢弃。
- **升级路径**：从 v0.9.x 到 v1.0.0 为前向兼容迁移；升级前 `doctor` + 备份；升级后跑 I1–I9 全部演示脚本作为回归；回滚=恢复备份 + v0.9.x 二进制。

### 6.11 演化路径的"完成"判定

任一迭代宣称完成，必须同时满足：`docs/TRACEABILITY.md` 中该迭代的任务全部勾选、绑定用例全绿、退出门禁脚本实跑通过、前一迭代所有门禁仍通过、协议/迁移/文档登记同步。只完成部分任务的迭代只能标记为 `wip`，不得发布版本号。

---

## 7. 验收、回归与执行规则

### 7.1 全局门禁（每次提交 / 每个任务）

```
npl pkg check && npl build --lib && npl test
改过 package.meta → npl pkg resolve 并提交 package.lock
改过 migrations/  → npli scripts/gen-migrations.scm + 更新 docs/schema-migrations.md
改过 docs/        → sh scripts/doc-consistency.sh（双向绑定/迭代序/依赖无环/计数/账本/协议矩阵/版本 pin）
服务类任务        → 真实进程 + 真实请求（脚本），不得只用单测声称完成
数据库类任务      → SQLite 与（I4 起）PostgreSQL 双后端同套用例
```

### 7.2 门禁分层（PR / nightly / 发布）

到 I10 时全量用例已达 1350 条、含 7 天 soak 与 Docker 互通，**不可能在一次同步门禁里跑完**。因此门禁分三层，各自的用例范围固定：

| 层 | 触发 | 范围 | 预算 |
| --- | --- | --- | --- |
| **PR 门禁** | 每次提交 / PR | `scripts/check.sh`（pkg check + build + `npl test` 全部 `TC-U`/`TC-I`）+ `doc-consistency.sh` + **I1–I3 的 `TC-E`** 与对应演示脚本（`two-user-demo.sh`、`tls-offline-demo.sh`、`im-demo.sh`） | ≤ 15 分钟 |
| **nightly** | 每日定时（`T-CI-016`） | PR 门禁全部 + **I4–I10 的 `TC-E`** + 全部历史演示脚本 + `TC-X-*`（Docker 互通）+ `TC-S-*`（安全作业）+ `TC-PERF-001..007`（基准回归）+ fuzz + 迁移演练 | ≤ 2 小时 |
| **发布门禁** | 发版本号前（`T-CI-015`） | nightly 全部 + 本迭代退出脚本 + `TC-OPS-*` + 升级/回滚演练 + **soak 与 chaos 的最近一次报告归档**（`TC-L-008..020`/`TC-PERF-008..020` 不在门禁内同步执行，只要求报告在有效期内） | ≤ 4 小时 + 报告校验 |

> 7 天 soak（`TC-L-008..010`）与故障注入（`TC-L-011..014`）**不作为同步门禁步骤**：nightly 起持续跑，发布门禁只校验"最近一次报告存在、未过期（soak ≤ 14 天、chaos ≤ 7 天）且结论为通过"。

### 7.3 迭代发布门禁

上一迭代全部 `TC-U/TC-I/TC-E`（按上表分层执行）+ 本迭代全部用例 + 本迭代退出脚本 + 历史全部演示脚本，四项全绿才发版本号；其中"全部用例"按 §7.2 的分层范围解释，soak/chaos 以报告校验替代同步执行。

### 7.4 回归规则

1. `scripts/two-user-demo.sh` 是**永久回归脚本**：I2 起改为 TLS 版本参数化（`--tls`），I4 起支持 `--driver postgresql`（`T-E2E-004`），但"alice 与 bob 互发消息"这一断言永不变。
2. 每版新增 feature 不得改变已有 XML/JSON 输出的确定性属性顺序（golden 夹具对比）。
3. 每版新增迁移必须幂等且不影响旧表列语义；`doctor` 版本检查逐版更新期望值（迭代末版本表见 `docs/tests/README.md` 覆盖率规则 8）。
4. 每版新增配置项必须带默认值，旧配置可启动。

### 7.5 "下一个任务"选取算法（给 Agent / 开发者）

1. 从 `docs/tasks/` 中筛出 `未勾选` 且属于**当前迭代**的任务；
2. 其 `依赖` 列全部已勾选（依赖图无环、无前向依赖由 `doc-consistency.sh` 保证，因此"依赖已满足"是良定义的）；
3. 优先选 `XMPP`/`CONN`/`MSG` 等位于关键路径、且能立刻增加一条 E2E 断言的任务；
4. 一次只取一个任务；实现后按 §2.4 DoD 逐条核对，再回到第 1 步；
5. 若任务需新建表，先执行 `AGENTS.md` §7.3 的迁移流程；
6. 若发现工具链 API 与 `AGENTS.md` §2 不符，以 `~/.npl/dist/current/share/npl/lib/` 源码为准并更新 `AGENTS.md`；
7. 改完文档后跑 `sh scripts/doc-consistency.sh`：任务的「用例」列与 `TRACEABILITY.md` §4 账本**由脚本生成**，不要手写后失配。

### 7.6 状态账本

`IMPLEMENTATION.md` 的 `TESTED/BUILT/STUB/TODO`、`protocol-matrix.md` 的 `planned/wip/done`、`TRACEABILITY.md` 的勾选列，三处必须在同一任务内同步，否则 DoD 不成立。

---

## 8. 与 `PLAN.md` 阶段 / `AGENTS.md` 状态的映射

| 本迭代 | 对应 PLAN 阶段 | AGENTS.md §6 状态变化 |
| --- | --- | --- |
| I1 | P1 的最小切片（P0 已落地部分直接复用） | P1 🔨 进行中 |
| I2–I4 | P1 剩余 + P0 遗留补齐 | P1 ✅（I4 结束） |
| I5 | P2 | P2 ✅ |
| I6–I7 | P3 | P3 ✅ |
| I8 | P4 | P4 ✅ |
| I9 | P5 | P5 ✅ |
| I10 | P6 | P6 ✅ |

> `PLAN.md` §10 的周估保持不变；本文把它切成可逐条勾选的版本化增量，不改变架构结论，**但对 PLAN 的三条门禁做了放松**（P0 双后端、P0 阻塞卸载压测、P1 客户端互通），已逐条登记在 §5.7 B 并给出风险与处置；其余只细化执行顺序并**前移首版可演示时间**。
