# AGENTS.md — npl-messages 协作约定

> 本文件是给在本仓库工作的 AI Agent / 开发者看的入口约定。
> 权威规划见 `docs/PLAN.md`（v5.1）。
> 文档权威链：`docs/PLAN.md` 架构结论 → `docs/EXECUTION-PLAN.md` I1–I10 迭代定义 → `docs/AGENT-RULES.md` 执行规则/门禁/选取算法（唯一权威）→ `docs/tasks/` 任务与 `docs/tests/` 用例；完成度登记在 `docs/IMPLEMENTATION.md`、`docs/protocol-matrix.md`、`docs/TRACEABILITY.md`。
> 任何与本文件冲突的地方，以 `docs/PLAN.md` 为准，并回头更新本文件。

---

## 1. 项目一句话

在 NPL（R7RS-small Scheme，工具链 0.1.1）上实现生产级 XMPP 服务器 + ActivityPub 联邦；同一账号既是 XMPP JID `alice@domain`，也是 Fediverse 的 `@alice@domain`。

---

## 2. 工具链与环境（已核实，2026-12-18）

- `npl` / `nplc` 版本：**0.1.1**，位于 `~/.npl/dist/current/bin/`。
- 文档：https://npl.kimmy.fun （`native-packages.html`、`guide/getting-started.html`、`toolchain.html` 必读）。
- 标准库源码：`~/.npl/dist/current/share/npl/lib/`。
- **上游平台能力已经合入工具链，不要在本仓库重复造**：

  | 能力 | 直接使用的库 | 关键 API（已确认存在） |
  | --- | --- | --- |
  | 密码学 | `(npl crypto)` | `crypto-digest`、`crypto-hmac`、`crypto-pbkdf2-hmac`、`crypto-hkdf`、`crypto-argon2id`、`crypto-aead-encrypt`、`crypto-aead-decrypt`、`crypto-random-bytes`、`crypto-constant-time=?`、`crypto-key-generate`、`crypto-sign`、`crypto-verify`、`crypto-certificate-info`（**注意全部带 `crypto-` 前缀**；另有 `crypto-available?`/`crypto-argon2id-available?`） |
  | 精确十进制/货币 | `(npl decimal)` `(npl money)` | `string->decimal`、`decimal-quantize/divide`、`make-money`、`money-parse/->string/allocate`、`currency-by-code`、`register-currency!` |
  | 二进制/UUID | `(npl binary)` `(npl uuid)` | base64/hex、endian codec、`bytevector-constant-time=?`、`uuid-v4/v7` |
  | Unicode/IDNA/PRECIS | `(npl unicode)` `(npl idna)` `(npl precis)` | `string-normalize`、`domain->ascii`、`precis-prepare` |
  | 持久结构 | `(npl data map)` `(npl data hash-map/hash-set/pvector/typed-vector)` | SRFI 146 有序 map + HAMT/pvector/typed vector |
  | 服务端 TLS + 异步引擎 | `(npl tls)` | `make-tls-server-config`、`tls-server-config-reload!`、`make-tls-session`、`tls-session-feed!/handshake!/read!/write!/drain!`、`tls-session-output-pending`、`tls-session-channel-binding`、`tls-session-sni/alpn` |
  | 等待原语 | `(npl net)` | `make-poll-set`、`poll-set-add!`、`poll-set-add-waker!`、`poll-set-wait!`、`make-waker`、`waker-set!`（poll-set 为**单所有者、非线程安全**，跨线程只能 `waker-set!`） |
  | 虚拟线程 | `(npl thread virtual)` | `make-virtual-thread`、`virtual-thread-start!/join!/yield!/block!/sleep!`、`current-virtual-thread` |
  | HTTP 服务端 | `(npl http)` | `http-server-start`（host/port/handler/max-connections/idle-timeout）、`http-server-stop`、`http-serve`；**无服务端 TLS**（`current-http-tls-config` 只作用于客户端），HTTPS 需 `(npl tls)` 自建或反代终止 |
  | DBI + 结构化错误 | `(npl dbi)` + `(npl dbi sqlite3)` | `dbi-open/exec/query-alist/with-transaction`、`dbi-error-sqlstate/constraint/transient?`、`dbi-driver-set-error-info!` |
  | JSON 增强 | `(npl json)` | `json-number-type`、`json-canonicalize`/`json->canonical-string`（JCS）、`json-pointer-get/parse`、`json-raw-number-*` |
  | 测试 | `(npl test)` | SRFI 64 兼容：`test-begin/test-equal/test-error/...` |

- **标准库仍缺**：PostgreSQL 驱动（`dbi/native` 只有 sqlite3）。`pkgs/dbi-postgresql` 仍是待实现的 native 包（I4 接入 PQ* API）；其余 `pkgs/crypto`、`pkgs/tls-server` 不再需要本地实现，占位可删除或改为薄封装。
- 单测用 `(npl test)`，通过 `package.meta` 的 `(tests ...)` 声明，用 `npl test --all` 覆盖所有子包。
- **工具链事实补充（2026-12-23 实测）**：`(npl tls)` 异步会话的握手状态**不是跨虚拟线程并发安全**的，多条连接并发握手必须由调用方串行化（c2s 的 `with-tls-handshake!`）；串行化后 slixmpp 双客户端 3/3 稳定登录。
- **门禁事实**：`npl test --all` 断言失败时仍返回退出码 0，只打印 `FAIL ...`；门禁必须扫描输出而非只看退出码（`scripts/check.sh` 已实现）。

---

## 3. 常用命令

```sh
npl pkg resolve          # 改完 package.meta 必须运行，更新 package.lock
npl pkg check            # 校验 lock 与 meta 一致（CI 用 npl --locked ...）
npl build --lib          # 构建 native 包并预编译所有声明的 libraries
npl build messages       # 编译 messages 工具
npl test --all           # 跑所有子包 (tests ...) 声明的测试；注意失败仍返回 0，须扫描 FAIL 输出
npl run messages doctor  # CLI 自检（配置/数据库/迁移版本）
npl run messages shutdown  # 优雅停机指令（loopback 控制端口，默认 http-port+1）

sh scripts/with-server.sh --tls ... <cmd>  # 统一服务起停 helper（就绪轮询 + shutdown 指令 + 兜底清理）
sh scripts/check.sh      # 依赖校验 + 构建 + 全量测试输出扫描 + doc-consistency
sh scripts/pr-gate.sh    # PR 门禁（含 4 个可见 demo 与停机用例）
sh scripts/demo-all.sh   # 一键跑 4 个可见 demo
sh scripts/doc-consistency.sh  # 九项文档/账本一致性断言
```

---

## 4. 仓库组织与依赖纪律

- 根包只做组装：`lib/messages/{config,context,hooks,lifecycle,bridge,app,cli}.sld`，工具入口 `src/main.scm`。
- 每个 `pkgs/<name>` 是独立 schema-3 包，库命名空间 = 包名，例如 `(xmpp stanza)`、`(storage dialect)`。
- 依赖**只向下**，禁止环：
  - L0：`dns`、`dbi-postgresql`（其余平台能力直接用上游 `(npl *)`，不再建 `crypto`/`tls-server` 本地包）
  - L1：`xmpp`、`activity-pub`
  - L2：`storage`、`jobs`、`web`、`auth`、`encryption`、`telemetry`、`testkit`
  - L3：`session`、`connection`、`s2s`、`messaging`、`presence`、`pubsub`、`muc`、`microblog`、`federation`、`bot`
  - L4：根 `messages/*`（装配层）
- 跨模块协作走**显式传入的 ctx + 注册的 hook**；兄弟服务之间不直接 `import`。`federation` 与 `microblog` 互不依赖，由根 `bridge` 接线（避免环）。
- 改完任何 `package.meta` 后运行 `npl pkg resolve` 并提交 `package.lock`。

---

## 5. 编码约定

- 语言基础是 **R7RS-small，但 NPL 支持即可用**：除标准构造外，可直接使用 `(npl match)`、`(npl record)`、`(npl format)`、`(npl keyword)`、`(npl control)`、`case-lambda`、`define-library` 等 NPL 提供的构造；不要人为自我限制到 R7RS 最小子集，也不要引入 NPL 不支持的构造。
- 精确数值一律用 `(npl decimal)` / 精确整数或有理数；**禁止用 inexact 浮点做需要精确语义的决策**。
- 时间戳统一为 **UTC epoch 毫秒整数**；主键用 `(npl uuid)` 的 v7 文本；布尔落库为整数 `0/1`。
- SQL 用可移植子集：占位符改写（`?` / `$n`）、JSON 存 `TEXT`、`ON CONFLICT` upsert、`RETURNING`；方言差异只集中在 `(storage dialect)`。SQLite 默认 WAL + 单写者；PostgreSQL 用 `SKIP LOCKED`。
- 所有外部副作用走 after-commit hook + `jobs`，避免事务回滚后外部可见。
- 每个 XMPP 连接由一个所有者虚拟线程独占 TLS 会话与解析器；其它模块只向有界出站队列投递消息。
- 默认不记录消息正文与口令类数据；token 只存哈希。

---

## 6. 阶段状态与下一步

| 阶段 | 状态 |
| --- | --- |
| 平台能力 | ✅ 上游已合入（见 §2）；本仓库不再实现 `crypto` / `tls-server` |
| P0 底座 | ✅ 主体已落地：根骨架 + `storage` + `jobs` + `testkit` + `telemetry` + `dns` + `web`；`dbi-postgresql` 仍为 libpq 可用性桩（I4 接入 PQ* API 与双后端 CI） |
| P1 单机 XMPP IM | 🔨 进行中（I1 完成、I2 `wip`、I3 未开始）：STARTTLS、SCRAM-SHA-256/SHA-1(-PLUS 通道绑定)、RFC 6120 流顺序与流头 `to` 回显、离线消息、MAM 基础、常见 IQ、优雅停机、真实 slixmpp 登录均已 TESTED；roster/presence/订阅、SM/Carbons 待 I3 |
| P2 S2S | ⬜（I5） |
| P3 AP + 微博桥接 | ⬜（I6–I7） |
| P4 群聊/PubSub/完整 moments | ⬜（I8） |
| P5 WebSocket/上传/Bot/推送 | ⬜（I9） |
| P6 生产加固与规模化 | ⬜（I10） |

> **迭代账本**：I1 / `v0.1.0` 已发布（tag `v0.1.0`）；I2 / `v0.2.0` 为 `wip`，任务/用例清单与完成度见 `docs/TRACEABILITY.md` §4；实测与已知限制见 `docs/IMPLEMENTATION.md` §26–§28 与 `docs/protocol-matrix.md`。
> **Schema 版本迁移**的中央登记表是 `docs/schema-migrations.md`（当前版本 9）；SQL 源文件在 `pkgs/storage/migrations/`，生成物为 `pkgs/storage/lib/storage/migration-data.sld`。
> **下一步**：按 `docs/AGENT-RULES.md` §6 选取算法取 I2 的下一个任务（优先 `T-CONN-005` poll-set/waker 事件循环、`T-CONN-007` 阻塞卸载，再收口 `T-XEP-020`/`T-XEP-021`/`T-MSG-005` 的 MAM/RSM 归档欠账）；I2 退出门禁后进入 I3 `T-PRES-001` 的 roster 最小切片。
> **范围边界（已定）**：Agent 编排特性（`commit_cursor`、防抖 Inbox、Shared Board 乐观锁、MCP/HTTP 网关）**不纳入 I1–I10**，核心 Server 保持 XEP-0479 + ActivityPub 双栈定位；若需要，做成外围独立网关经 C2S/WS 或 I9 `T-BOT-003`（XEP-0114 组件协议）对接。

---

## 7. Agent 工作守则

1. 动手前先读 `docs/PLAN.md` 对应阶段、`docs/EXECUTION-PLAN.md` 当前迭代定义与 `docs/adr/` 中与任务相关的决策；按 `docs/AGENT-RULES.md` §6 的选取算法从 `docs/tasks/` 取**一个**任务，实现其 `docs/tests/` 绑定的全部用例；协议状态记入 `docs/protocol-matrix.md`，完成度记入 `docs/TRACEABILITY.md`。
2. 一次只推进一个清晰的小增量，必须带测试；改完运行 `npl pkg resolve`（若改清单）和 `npl test`，编译通过才算完成；执行规则与迭代退出门禁见 `docs/AGENT-RULES.md`。
3. 新增数据库表时：先在 `pkgs/storage/migrations/` 增加 SQL 源文件并运行 `scripts/gen-migrations.scm`，再更新 `docs/schema-migrations.md`，最后 `npl test` 验证。
4. 遵循 §5 的精确数值/时间/ID/SQL 纪律；保持双后端（SQLite/PG）可移植。
5. 发现工具链 API 与本文件描述不符时，以 `~/.npl/dist/current/share/npl/lib/` 实际源码为准，并更新本文件。
6. 起停 `messages serve` 必须通过 `scripts/with-server.sh` 或脚本里的 `messages shutdown` 指令，结束时确认端口释放、无 `npl-driver` 残留；禁止 `npl run messages serve ... | head` 之类 ad-hoc 组合，也禁止用 `kill $PID` 作为唯一停机手段（见 `docs/AGENT-RULES.md` §8.10）。
7. 并行多个 Agent 时只分配依赖已满足且互不重叠的任务，不要让两个 Agent 同时改 `docs/IMPLEMENTATION.md`、`docs/protocol-matrix.md`、`docs/TRACEABILITY.md` 三处共享账本（见 `docs/AGENT-RULES.md` §7）。
