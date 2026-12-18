# AGENTS.md — npl-messages 协作约定

> 本文件是给在本仓库工作的 AI Agent / 开发者看的入口约定。
> 权威规划见 `docs/PLAN.md`（v5.0）。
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

- **标准库仍缺**：PostgreSQL 驱动（`dbi/native` 只有 sqlite3）。`pkgs/dbi-postgresql` 仍是待实现的 native 包；其余 `pkgs/crypto`、`pkgs/tls-server` 不再需要本地实现，占位可删除或改为薄封装。
- 单测用 `(npl test)`，通过 `package.meta` 的 `(tests ...)` 声明，用 `npl test` 运行。

---

## 3. 常用命令

```sh
npl pkg resolve          # 改完 package.meta 必须运行，更新 package.lock
npl pkg check            # 校验 lock 与 meta 一致（CI 用 npl --locked ...）
npl build --lib          # 构建 native 包并预编译所有声明的 libraries
npl build messages       # 编译 messages 工具
npl run messages doctor  # 运行 CLI
npl test                 # 运行所有 (tests ...) 声明的测试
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
| P0 底座 | 🔨 进行中：根骨架 + `storage` + `jobs` + `testkit` + `telemetry` + `dns` + `web` 已落地；`dbi-postgresql` 为 libpq 可用性桩（需安装 libpq 后接入 PQ* API） |
| P1 单机 XMPP IM | ⬜ 未开始 |
| P2 S2S | ⬜ |
| P3 AP + 微博桥接 | ⬜ |
| P4 群聊/PubSub/完整 moments | ⬜ |
| P5 WebSocket/上传/Bot/推送 | ⬜ |
| P6 生产加固与规模化 | ⬜ |

> Schema 版本迁移的中央登记表是 `docs/schema-migrations.md`；SQL 源文件在 `pkgs/storage/migrations/`。

---

## 7. Agent 工作守则

1. 动手前先读 `docs/PLAN.md` 对应阶段、`docs/EXECUTION-PLAN.md` 当前迭代定义与 `docs/adr/` 中与任务相关的决策；按 `docs/AGENT-RULES.md` §6 的选取算法从 `docs/tasks/` 取**一个**任务，实现其 `docs/tests/` 绑定的全部用例；协议状态记入 `docs/protocol-matrix.md`，完成度记入 `docs/TRACEABILITY.md`。
2. 一次只推进一个清晰的小增量，必须带测试；改完运行 `npl pkg resolve`（若改清单）和 `npl test`，编译通过才算完成；执行规则与迭代退出门禁见 `docs/AGENT-RULES.md`。
3. 新增数据库表时：先在 `pkgs/storage/migrations/` 增加 SQL 源文件并运行 `scripts/gen-migrations.scm`，再更新 `docs/schema-migrations.md`，最后 `npl test` 验证。
4. 遵循 §5 的精确数值/时间/ID/SQL 纪律；保持双后端（SQLite/PG）可移植。
5. 发现工具链 API 与本文件描述不符时，以 `~/.npl/dist/current/share/npl/lib/` 实际源码为准，并更新本文件。
