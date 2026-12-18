# npl-messages 规划：生产级 XMPP + ActivityPub 服务

> 状态：规划修订稿 v5.1（P0 底座实现中）
> 目标：在 NPL（R7RS-small Scheme，工具链 0.1.1）上实现生产级 XMPP 服务器，并提供 ActivityPub 联邦发布能力，使同一账号 `alice@domain` 既是 XMPP JID 也是 Fediverse 的 `@alice@domain`。
> 平台能力以已安装工具链为准，见 `AGENTS.md` §2 与 `docs/adr/0001`。
> **执行拆分与版本演化**：本文为架构权威；穷尽的任务拆分、用例与 I1–I10 迭代路径见 `docs/EXECUTION-PLAN.md`、`docs/tasks/`、`docs/tests/`、`docs/TRACEABILITY.md`；执行标准与选取算法见 `docs/AGENT-RULES.md`。首版 v0.1.0（I1）以"两个用户互发消息"为退出门禁。

---

## 1. 结论摘要

1. **平台能力已合入上游**：服务端 TLS 与异步内存 BIO TLS 引擎、poll-set/waker 等待原语、密码学原语、精确十进制/货币、Unicode/IDNA/PRECIS、二进制/UUID、持久数据结构、JSON JCS/Pointer、DBI 结构化错误均已存在于 NPL 0.1.1。本仓库直接使用这些库（见 `docs/adr/0001`）。
2. **数据库方面**：`(npl dbi)` 是驱动无关接口，自带 `sqlite3` 驱动；PostgreSQL 需要独立的 native 包（`pkgs/dbi-postgresql`，libpq）。业务 SQL 用“单套可移植 SQL + 方言垫片”，同一套仓储与迁移在 SQLite / PostgreSQL 上都跑，CI 双后端矩阵。
3. **组织方式**：根包是组装层（config、context、hooks、lifecycle、bridge、CLI），`pkgs/*` 每个目录是一个 schema-3 子包，包含协议库（`xmpp`、`activity-pub`）、基础设施（`storage`、`jobs`、`web`、`auth`、`encryption`、`telemetry`、`testkit`）与领域服务（`session`、`connection`、`s2s`、`messaging`、`presence`、`pubsub`、`muc`、`microblog`、`federation`、`bot`）。
4. **身份模型**：同一账号双栈寻址——本地 `alice` 映射为 XMPP JID `alice@domain` 与 ActivityPub Actor `https://domain/users/alice`（WebFinger `acct:alice@domain`）；远端 AP Actor 映射为 `bob@remote.example` 形式的 JID，便于 XMPP 客户端统一寻址。
5. **分阶段交付**：P0 存储底座与根骨架 → P1 单机 XMPP IM（可与 Prosody/ejabberd 互通） → P2 S2S → P3 ActivityPub 与微博桥接 → P4 MUC/PubSub/高级 IM → P5 WebSocket/上传/组件 Bot/推送 → P6 规模化加固。单人完整做完预计约 **6–9 个月**，每阶段都有可验收产物。

---

## 2. NPL 现状调研

### 2.1 可直接复用（已合入上游，已核实）

| 能力 | 库 | 说明 |
| --- | --- | --- |
| 并发 | `(npl thread)`、`(npl thread virtual)`、`(npl atomic)` | OS 线程 + M:N 虚拟线程；阻塞 FFI 用 `virtual-thread-block!` 卸载 |
| 网络 | `(npl net)` | 非阻塞 TCP/UDP、`poll-set`/`waker`、io-poller；可同时等待 socket 与用户唤醒 |
| TLS | `(npl tls)` | Mbed TLS 3.6；服务端配置、异步内存 BIO 会话引擎、SNI/ALPN、通道绑定导出 |
| 密码学 | `(npl crypto)` | SHA/HMAC/PBKDF2/HKDF/Argon2id/AEAD/RSA/ECDSA/Ed25519/随机数/常量时间比较 |
| 精确数值 | `(npl decimal)`、`(npl money)` | 精确十进制与舍入、ISO 4217、整数 minor、无损失分摊 |
| 编码/ID | `(npl binary)`、`(npl uuid)` | base64/hex/endian codec、UUID v4/v7 |
| Unicode | `(npl unicode)`、`(npl idna)`、`(npl precis)` | NFC 等规范化、IDNA2008、PRECIS profiles（JID/域名正确性） |
| 持久结构 | `(npl data map)`、`(npl data hash-map/hash-set/pvector/typed-vector)` | SRFI 146 有序映射 + HAMT/pvector/typed vector |
| HTTP | `(npl http)` | HTTP/1.1 客户端（HTTPS/代理/重定向）与虚拟线程服务端 |
| 数据格式 | `(npl json)`、`(npl xml)`、`(npl sxml)`、`(npl uri)`、`(npl regexp)` | JSON 含 JCS/JSON Pointer/exact number；XML 为文档级解析器 |
| 数据库 | `(npl dbi)` + `(npl dbi sqlite3)` | 连接/预处理/绑定/step/事务、结构化 SQLSTATE 错误；仅 sqlite3 驱动 |
| 其它 | `(npl fs)`、`(npl time)`、`(npl log)`、`(npl random)`、`(npl hashtable)`、`(npl match)`、`(npl format)`、`(npl test)` | 足够支撑应用层 |
| 打包 | schema-3 `package.meta` | `libraries` / `tools` / `tests` / `dependencies`；根目录有 `CMakeLists.txt` 时自动构建 native 共享库 |

### 2.2 仍需本仓库处理的缺口

| 缺口 | 影响 | 方案 |
| --- | --- | --- |
| **PostgreSQL 驱动** | 生产环境需要 PG | 新建 `pkgs/dbi-postgresql`（native libpq），实现 `(npl dbi)` 契约；标准库已有结构化错误 API |
| **XML 是文档级解析器** | XMPP 是永不结束的 XML 流，RFC 6120 §11.1 禁 DTD/注释/PI | `pkgs/xmpp` 自带增量流式 tokenizer（流头、顶层 stanza、命名空间作用域、大小/深度限制、UTF-8 校验） |
| **无 DNS SRV/TXT** | s2s 需要 `_xmpp-server._tcp` / `_xmpps-server._tcp`；AP 需要域名解析与 SSRF 校验 | `pkgs/dns`：SRV/TXT/A/AAAA、TTL 缓存、超时重试、可配置解析器 |
| **`(npl http)` 无服务端 TLS/WS 升级/流式体/出站 IP 固定** | AP 的 HTTPS、XMPP-over-WebSocket、大文件上传、SSRF 防护 | `pkgs/web` 补路由/中间件、连接升级句柄、分块上传、安全出站抓取器；服务端 TLS 可直接用 `(npl tls)`，也支持反向代理终止 |
| **无流式 HTTP 响应（SSE）** | 外部事件流只能整包等待 | `pkgs/web` 出站客户端补流式读（SSE 解析、chunked 增量回调/队列） |

### 2.3 现有仓库骨架

- 根 `package.meta`：`name npl-messages`，`libraries` 声明 `messages/*` 组装层，`tools (messages "src/main.scm")`，`tests` 与 `path` 依赖（`pkgs/storage`、`pkgs/jobs`）。
- `AGENTS.md`：协作约定（工具链事实、编码纪律、阶段状态）。
- `docs/adr/0001..0003`：平台库使用、SQL 方言与 SQLite 默认、连接 I/O 模型。
- `docs/protocol-matrix.md`：协议支持矩阵。
- `pkgs/storage`：方言垫片、内嵌迁移与 DB 生命周期（SQLite 可跑）。
- `pkgs/jobs`：持久化任务队列（入队、认领、完成、退避重试）。
- `pkgs/testkit`：fake clock、内存测试 DB、夹具路径。
- `pkgs/telemetry`：指标注册表（Prometheus 文本）、健康检查、结构化日志。
- `pkgs/dns`：DNS 线格式编解码、UDP 查询、TTL 缓存。
- `pkgs/web`：路由、中间件、SSRF 安全抓取、SSE 解析。
- `pkgs/dbi-postgresql`：libpq 可用性桩；安装 libpq 后接入 PQ* API。
- `pkgs/xmpp`、`pkgs/activity-pub` 仍是占位，逐步填充。

### 2.4 精确数值约定

`(npl decimal)` / `(npl money)` 提供精确十进制与货币元数据；应用内部对需要精确语义的值使用精确整数、有理数或 decimal，避免 inexact 浮点。XMPP/AP 的 ID、编码与时间戳分别使用 `(npl uuid)`、`(npl binary)` 与 `(npl time)`。

---

## 3. 产品范围与身份模型

### 3.1 双栈身份

- 一个实例服务一个主域名（配置 `domain`，表结构预留 `domain` 列以便将来多租户）。
- 本地账号 `alice`：
  - XMPP：`alice@domain`（JID，RFC 7622 PRECIS 规范化）
  - ActivityPub：Actor `https://domain/users/alice`，WebFinger `acct:alice@domain`
  - 远端 AP Actor `https://remote.example/users/bob` 映射为地址 `bob@remote.example`，这样 XMPP 客户端可以用统一的 JID 形式寻址远端 Fediverse 用户。
- 账号种类：`human`（默认）、`bot`（平台/运维机器人）。
- 对外暴露的协议：
  - **XMPP c2s**（5222 STARTTLS；可选 5223 直连 TLS；后续 WebSocket `/xmpp-websocket`）——主客户端协议。
  - **XMPP s2s**（5269 STARTTLS + SASL EXTERNAL/Dialback；可选 5270 直连 TLS）——与其它 XMPP 域联邦。
  - **ActivityPub S2S**（HTTPS：WebFinger、Actor、Inbox/Outbox、集合、对象、媒体、NodeInfo）——与 Fediverse 联邦。
  - **ActivityPub C2S**：客户端通过 XMPP/Web 发帖，由服务端代为生成 AP 活动；后续按需增加 OAuth2 C2S 或 Mastodon 兼容 API 子集。

### 3.2 微博 / “moments” 的统一数据模型

`pkgs/microblog` 持有统一模型（帖子、可见性、时间线、回复、点赞、转发、话题标签、提及、媒体），XMPP 与 AP 只是两套协议投影：

| 语义 | XMPP 侧 | ActivityPub 侧 |
| --- | --- | --- |
| 发帖 | PEP/PubSub 节点 `urn:xmpp:microblog:0`（XEP-0277 Atom 条目） | 本地 Actor 的 `Create(Note)` → outbox → 投递 followers/共享 inbox |
| 帖子模型 | Atom `<entry>`（`id`、`title`、`published`、`updated`、`content`、`link`） | `Note`（`id`、`attributedTo`、`content`、`published`、`to`、`cc`、`inReplyTo`、`tag`、`attachment`） |
| 可见性 | 节点访问模型 / 自定义策略（公开、仅关注者） | `to`/`cc` 含 `as:Public` 或仅 followers 集合 |
| 回复/评论 | 对条目的回复（XEP-0461 或 microblog comments 节点） | `Create(Note{inReplyTo})` |
| 点赞 | XEP-0444 Message Reactions（或专用 PEP 节点） | `Like(Note)` |
| 转发 | 引用/转发事件 | `Announce(Note)` |
| 撤回/编辑 | XEP-0424 / XEP-0308 | `Delete(Tombstone)` / `Update(Note)` |
| 关注 | roster 订阅（`to`/`both`） | `Follow` → `Accept`；followers/following 集合 |
| 时间线 | PubSub 事件流 + MAM 拉取 | home/local/federated 时间线表 |
| 媒体 | XEP-0363 HTTP 上传槽位 | `Document`/`Image` 附件，本地 `/media/{id}` |

关注图策略（已确认，见 §11.1）：`follows` 表作为 AP 联邦的规范数据；本地用户对运行本软件的远端域用户执行 Follow 时，桥接器同时在双方 XMPP 侧建立 roster 订阅（Accept 对应 `subscription=both`）。对纯 XMPP 远端用户仅维护 roster，纯 AP 远端用户不发起 s2s。

---

## 4. 仓库与包组织

### 4.1 目录结构

```
.
├── AGENTS.md                      # 协作约定（入口）
├── package.meta / package.lock    # 根包：组装层 libraries + tool (messages) + path 依赖
├── docs/
│   ├── PLAN.md                    # 本文件
│   ├── adr/                       # 架构决策记录
│   ├── protocol-matrix.md         # RFC/XEP/FEP/AP 支持矩阵与状态
│   ├── schema-migrations.md       # 数据库 Schema 版本迁移的中央登记表
│   └── ops.md                     # 部署、备份、监控、升级
├── src/main.scm                   # CLI 入口 (messages serve|migrate|admin|worker|doctor)
├── lib/messages/                  # 根包库：只做组装，不放协议细节
│   ├── config.sld                 # 配置读取/校验（S-expr + 环境变量覆盖）
│   ├── context.sld                # service-ctx：domain、storage、clock、hooks、logger
│   ├── hooks.sld                  # 进程内事件总线（同步 hook + after-commit）
│   ├── lifecycle.sld              # 组件 supervisor、启动顺序、优雅停机
│   ├── bridge.sld                 # microblog/roster ↔ federation/messaging 的桥接规则
│   ├── app.sld                    # 组装：监听器、HTTP、worker、定时任务
│   └── cli.sld
├── pkgs/
│   ├── dns/                       # SRV/TXT/A/AAAA + 解析策略
│   ├── dbi-postgresql/            # [native] libpq 驱动，实现 (npl dbi) 契约
│   ├── xmpp/                      # 纯 NPL：XML 流、stanza、JID、SASL、RFC 6120/6121、XEP 编解码
│   ├── activity-pub/              # 纯 NPL：AS2/AP 模型、JSON-LD、HTTP 签名、WebFinger、NodeInfo
│   ├── web/                       # 路由/中间件/上传/限流/安全出站 fetch（SSRF 防护）/静态资源
│   ├── storage/                   # 仓储、SQL 方言、迁移、连接池、事务重试、blob 存储
│   │   └── migrations/            # Schema 迁移 SQL 源文件（唯一事实来源）
│   ├── jobs/                      # 持久化任务队列/outbox worker（租约、退避、死信）
│   ├── auth/                      # 账户、SCRAM 验证子、Argon2id、token、Actor 密钥
│   ├── encryption/                # 静态加密、TLS 策略、通道绑定、OMEMO 服务侧
│   ├── session/                   # 在线会话注册表、资源绑定、SM 恢复态、本地路由表
│   ├── connection/                # c2s/s2s/WS 监听器、STARTTLS/直连 TLS、连接与 stanza 限额
│   ├── s2s/                       # 出站域连接池、SRV、SASL EXTERNAL/Dialback、重试队列
│   ├── messaging/                 # 消息路由、离线消息、MAM、Carbons、回执/更正/撤回/回复/表情
│   ├── presence/                  # roster、订阅、presence、屏蔽、disco/caps
│   ├── pubsub/                    # XEP-0060 + PEP（XEP-0163）
│   ├── muc/                       # XEP-0045 群聊、角色/成员、历史、MAM
│   ├── microblog/                 # 微博/moments 统一模型：帖子、时间线、可见性、互动
│   ├── federation/                # AP S2S：inbox/outbox、投递、远端缓存、集合、审核
│   ├── bot/                       # 轻量机器人/组件：事件订阅、动作 API、XEP-0114 网关
│   ├── telemetry/                 # 结构化日志、Prometheus 指标、健康检查、审计
│   └── testkit/                   # 内存 DBI 驱动、fake clock、协议夹具、签名向量
├── tests/                         # 根级集成/E2E 测试
├── deploy/                        # systemd、docker-compose、nginx/caddy 示例
└── scripts/
    └── gen-migrations.scm         # 由 SQL 源文件生成内嵌迁移数据
```

### 4.2 包内布局约定

每个 `pkgs/<name>` 是一个独立 schema-3 包：

```
pkgs/<name>/
├── package.meta          # (libraries ((<name> <sub...>) "lib/<name>/<sub>.sld") ...) (tests "tests/....scm") (dependencies ...)
├── package.lock
├── CMakeLists.txt        # 仅 native 包：产出共享库到 NPL_NATIVE_OUTPUT_DIR
├── lib/<name>/*.sld      # 多个库按子域拆分
├── src/                  # native 包的 C 源码（或纯 NPL 包的私有实现 scm）
├── tests/                # 对应库的单元/夹具测试
└── examples/             # 可选：最小用法
```

约定：

- **库命名空间 = 包名**：`pkgs/xmpp` 提供 `(xmpp xmlstream)`、`(xmpp stanza)`、`(xmpp jid)`、`(xmpp sasl)`、`(xmpp bind)`、`(xmpp sm)`、`(xmpp rfc6121)` 等；`pkgs/activity-pub` 提供 `(activity-pub as2)`、`(activity-pub signature)`、`(activity-pub webfinger)`、`(activity-pub nodeinfo)` 等。
- **一个协议一个包，不按 XEP 拆包**：XEP 作为 `xmpp` 内的子库；只有需要独立部署/独立 native 依赖的才单独成包。
- **根 `package.meta`** 声明组装层库、工具、测试，并把 `pkgs/*` 列为 `(path "pkgs/<name>")` 依赖；子包之间同样用 `(path "../storage")` 形式声明，改完清单后运行 `npl pkg resolve`。
- **依赖只向下**，不允许环：
  - L0 原生平台：`dns`、`dbi-postgresql`（其余平台能力直接用上游 `(npl *)`）
  - L1 协议与格式：`xmpp`、`activity-pub`
  - L2 基础设施：`storage`、`jobs`、`web`、`auth`、`encryption`、`telemetry`、`testkit`
  - L3 领域服务：`session`、`connection`、`s2s`、`messaging`、`presence`、`pubsub`、`muc`、`microblog`、`federation`、`bot`
  - L4 根组装：`messages/*`（含 `bridge`）
- 跨模块协作通过**显式传入的 ctx + 注册的 hook**，服务模块不直接 `import` 兄弟服务；`federation` 与 `microblog` 由根 `bridge` 接线（避免环）。
- 迁移 SQL 源文件位于 `pkgs/storage/migrations/`，由 `scripts/gen-migrations.scm` 生成内嵌数据，保证 `nplc` 单文件可执行程序不依赖运行时资源路径；版本登记表见 `docs/schema-migrations.md`。

### 4.3 根 `package.meta` 目标形态（示意）

```scheme
(package
  (schema-version 3)
  (name npl-messages)
  (version "0.1.0")
  (libraries
    ((messages config)    "lib/messages/config.sld")
    ((messages context)   "lib/messages/context.sld")
    ((messages hooks)     "lib/messages/hooks.sld")
    ((messages lifecycle) "lib/messages/lifecycle.sld")
    ((messages bridge)    "lib/messages/bridge.sld")
    ((messages app)       "lib/messages/app.sld")
    ((messages cli)       "lib/messages/cli.sld"))
  (tools (messages "src/main.scm"))
  (tests "tests/config.scm" "tests/hooks.scm" "tests/smoke.scm")
  (dependencies
    (path "pkgs/storage")
    (path "pkgs/jobs")))
```

---

## 5. 模块清单

| 包 | 类型 | 职责要点 | 关键依赖 | 阶段 |
| --- | --- | --- | --- | --- |
| `dns` | native/纯 NPL | SRV/TXT/A/AAAA、TTL 缓存、超时重试、可配置解析器 | `(npl net)` | P0 |
| `dbi-postgresql` | native | 实现 `(npl dbi)` 驱动契约；libpq 连接/预处理/事务、`LISTEN/NOTIFY`、健康检查 | libpq、`(npl dbi)` | P0 |
| `storage` | 纯 NPL | 仓储与领域记录映射；SQL 方言垫片；迁移执行器与版本表；连接池；事务重试；blob 抽象 | `(npl dbi)`、sqlite3、`dbi-postgresql` | P0 |
| `jobs` | 纯 NPL | 持久化作业/outbox：入队、租约认领、退避+抖动、最大尝试、死信、按队列并发与限速；PG 用 `SKIP LOCKED`，SQLite 单写者轮询 | `storage` | P0 |
| `telemetry` | 纯 NPL | 结构化日志、关联 ID、指标注册表与 `/metrics`、`/healthz` `/readyz`、审计日志 | `web` 可选 | P0 |
| `testkit` | 纯 NPL | 内存 DBI 驱动（sqlite `:memory:`）、fake clock、测试数据库创建/清理、协议夹具、签名向量 | `storage` | P0 |
| `web` | 纯 NPL | 路由、中间件、请求体解析、multipart/流式上传、静态与媒体响应、连接升级句柄；安全出站抓取器（SSRF 防护）；流式响应客户端 | `(npl http)`/`(npl net)`、`(npl tls)`、`dns` | P0 |
| `xmpp` | 纯 NPL | 增量 XML 流解析/序列化；stanza；JID/PRECIS；SASL；bind；stream features/errors；XEP 编解码 | `(npl crypto)`、`(npl precis)`、`(npl idna)`、`(npl binary)`、`(npl uuid)` | P0–P1 |
| `activity-pub` | 纯 NPL | AS2/AP 数据结构与校验；JSON-LD 上下文压缩；HTTP 签名与 Digest；WebFinger；NodeInfo；分页助手 | `(npl json)`、`(npl uri)`、`(npl crypto)` | P0 |
| `auth` | 纯 NPL | 账户创建/禁用/改密；Argon2id 与 SCRAM 验证子；认证失败节流；token 哈希存储；OAuth2/PKCE；Actor 密钥 | `storage`、`(npl crypto)`、`encryption` | P0–P1 |
| `encryption` | 纯 NPL | 主密钥加载、AEAD 信封加密与轮换、TLS 策略、通道绑定封装、OMEMO 服务侧路由 | `(npl crypto)`、`(npl tls)` | P0–P1 |
| `session` | 纯 NPL | 在线会话/资源注册表、资源冲突策略、SM 可恢复状态、本地路由 | `storage`、`(npl atomic)` | P1 |
| `connection` | 纯 NPL | c2s/s2s/WS 监听器与连接生命周期；STARTTLS/直连 TLS/WS 升级；I/O 泵与有界出站队列、背压 | `(npl tls)`、`xmpp`、`session` | P1 |
| `messaging` | 纯 NPL | RFC 6121 消息路由；离线消息；MAM 与 RSM；Carbons；回执/状态/更正/撤回/回复/表情 | `storage`、`session`、`presence` | P1–P4 |
| `presence` | 纯 NPL | roster、订阅状态机、presence 广播、屏蔽、Last Activity、Disco、Caps、vCard | `storage`、`session` | P1–P4 |
| `s2s` | 纯 NPL | SRV 解析与连接池、STARTTLS/直连 TLS、SASL EXTERNAL 与 Dialback、证书身份校验、域级队列与退避 | `dns`、`(npl tls)`、`xmpp`、`session` | P2 |
| `pubsub` | 纯 NPL | XEP-0060 与 PEP（XEP-0163） | `storage`、`session`、`presence` | P3–P4 |
| `muc` | 纯 NPL | XEP-0045 房间、角色/归属、历史、邀请、MUC-MAM、匿名占位符、消息审核 | `storage`、`session`、`messaging` | P4 |
| `microblog` | 纯 NPL | 帖子/评论/点赞/转发、可见性、时间线、话题标签、提及、媒体附件、删除/编辑 | `storage`、`pubsub`、`messaging` | P1–P3 |
| `federation` | 纯 NPL | AP S2S 端点、验签流水线、投递 worker、远端缓存、集合分页、媒体代理、SSRF/域策略 | `web`、`activity-pub`、`jobs`、`storage`、`auth` | P3 |
| `bot` | 纯 NPL | 轻量机器人/组件：事件订阅、受限动作 API、速率限制与权限；XEP-0114 组件网关 | `messaging`、`microblog`、`federation`、`session` | P5 |
| 根 `bridge` | 纯 NPL | 见 §3.2 映射；XMPP↔AP 事件翻译、ID 映射表、失败补偿、防回环 | 全部 L3 | P3 |

---

## 6. 关键架构设计

### 6.1 并发与 I/O 模型

- **每个 XMPP 连接一个所有者虚拟线程**，独占该连接的异步 TLS 会话（`(npl tls)` 的 `tls-session-*`）与 XML 解析器状态：
  1. 事件循环用 `(npl net)` 的 `poll-set` / `waker` 等待“socket 可读 或 出站队列非空 或 定时器到期”。
  2. 可读：读字节 → `tls-session-feed!` → 驱动握手/stanza 解析 → 生成响应，放入出站队列。
  3. 出站有数据：`tls-session-write!`/`tls-session-drain!` → 写 socket（`would-block` 则等待可写）。
  4. 其它模块只向有界出站队列投递消息；队列满按背压策略处理。
- **阻塞工作卸载**：DBI、DNS、Argon2id、签名/验签、媒体处理经 `virtual-thread-block!` 进入 helper 池（默认上限 64）；SHA-256/HMAC 等微秒级操作内联。
- **共享状态纪律**：会话状态归会话线程所有；路由/在线表分片互斥保护；数据库连接同一时刻只被一个线程持有。
- **进程内事件**：`hooks` 提供同步与 after-commit 两类订阅；跨模块副作用统一走 after-commit + `jobs`。

### 6.2 请求、投递与一致性

- **出站投递（AP 与 s2s 共用）**：业务事务内写业务表 + outbox 行，提交后由 `jobs` worker 认领；退避重试、429 尊重 `Retry-After`、404/410 标记失效、永久 4xx 记死信。同一目标顺序，不同目标并行。
- **入站去重**：`ap_activities` 以活动 `id` 唯一键去重；验签通过前不产生副作用；事务内落库，副作用入队。
- **XMPP 离线/归档**：消息在路由事务中写 MAM 归档与离线表；XEP-0198 + MAM 保证“至少一次”。
- **集群演进**：单节点起步；横向扩展用 PG `LISTEN/NOTIFY` 做节点间路由，SM 状态与在线表带节点标识。

### 6.3 存储与 SQLite / PostgreSQL

- `pkgs/storage` 提供单一 SQL 实现 + 方言记录（`sqlite` / `postgresql`）：占位符改写、`ON CONFLICT` upsert、JSON 以 `TEXT` 存储、时间戳为 UTC epoch 毫秒整数、主键为 UUID v7 文本、布尔为 `0/1`。
- 差异集中在 `storage/dialect`：`FOR UPDATE SKIP LOCKED`（PG；SQLite 单写者串行轮询）、全文检索、`RETURNING`、批量分块。
- **SQLite（默认）**：WAL、`foreign_keys=ON`、`busy_timeout`、`synchronous=NORMAL`、单写者纪律。
- **PostgreSQL**：连接池、prepared statement 缓存、`LISTEN/NOTIFY`、健康检查、SQLSTATE 分类。
- **Blob**：媒体/上传文件存本地目录（按内容哈希分桶），数据库存元数据。
- **Schema 版本迁移**：统一由 `docs/schema-migrations.md` 登记；SQL 源文件在 `pkgs/storage/migrations/`，经 `scripts/gen-migrations.scm` 生成内嵌数据；`messages migrate` 执行，`messages doctor` 校验版本。

### 6.4 主要数据表（分组示意）

- **身份与密钥**：`accounts`、`account_credentials`、`scram_credentials`、`actor_keys`、`actors`、`account_roles`、`tokens`、`oauth_clients/codes/tokens`。
- **XMPP IM**：`roster_items`、`roster_versions`、`presence_subscriptions`、`blocks`、`offline_messages`、`archive_messages`、`sm_states`、`private_xml`/`bookmarks`。
- **PubSub / PEP**：`pubsub_nodes`、`pubsub_affiliations`、`pubsub_subscriptions`、`pubsub_items`、`pubsub_node_config`。
- **MUC**：`muc_rooms`、`muc_affiliations`、`muc_room_config`、`muc_history`、`muc_invites`。
- **微博 / moments**：`posts`、`post_media`、`post_tags`、`post_mentions`、`likes`、`announces`、`timelines`、`remote_objects`。
- **联邦**：`follows`、`remote_actors`、`ap_activities`、`ap_deliveries`、`domain_blocks`、`domain_policies`、`media_fetch_cache`。
- **基础设施**：`jobs`、`uploads`、`audit_log`、`settings`、`schema_migrations`、`invites`。

---

## 7. 协议实现矩阵

### 7.1 XMPP

**核心与时序（P1）**
- RFC 6120 XMPP Core：TCP、XML 流、STARTTLS、SASL、资源绑定、stanza 语义与错误、s2s 框架。
- RFC 6121 IM & Presence：roster、订阅、presence 广播、消息路由规则。
- RFC 7622 JID 地址格式（PRECIS）。
- RFC 7590 TLS 使用策略（c2s 强制 TLS；s2s 强制 TLS + 证书校验；RFC 6125/9525）。
- RFC 5802/7677 SCRAM-SHA-1/256 与 `-PLUS`；RFC 4422 EXTERNAL；RFC 4616 PLAIN（仅 TLS 下可选）；RFC 5929/9266 通道绑定。
- XEP-0199、0030、0198、0160/0203、0280、0313、0059、0352、0054、0012、0202、0092、0077。

**S2S（P2）**
- RFC 7590 + XEP-0368、XEP-0220 Server Dialback、XEP-0288 Bidi。

**高级 IM / 群组 / 发布（P4）**
- XEP-0045、0249、0421、0425、0313（房间）、0060、0163、0223、0402、0115、0191、0357。
- XEP-0084、0292、0153。
- 消息增强：XEP-0184、0085、0308、0333、0359、0424、0444、0461、0380。
- XEP-0363 HTTP File Upload；RFC 7395 XMPP over WebSocket；XEP-0277 Microblogging。
- 现代连接优化：XEP-0388、0440、0386、0484；XEP-0479 Compliance Suites 2023 为目标基线。

### 7.2 ActivityPub / Fediverse

**端点**
- `GET /.well-known/webfinger`、`GET /.well-known/nodeinfo` 与 `/nodeinfo/2.1`。
- `GET /users/{name}`（内容协商）、`POST /users/{name}/inbox`、`POST /inbox`、`GET /users/{name}/outbox`、`/followers`、`/following`、`/collections/featured`。
- 对象：`/users/{name}/statuses/{id}`、`/objects/{id}`；媒体：`/media/{id}`、`/upload`。
- 可选管理/客户端 HTTP API（后续）。

**活动与对象**
- Actor 类型 `Person`（或 `Service`）；`@context` 含 AS2 与安全上下文。
- 入站：`Follow`、`Accept`、`Reject`、`Undo`、`Create`、`Update`、`Delete`、`Like`、`Announce`、`Block`、`Flag`、`Move`。
- 出站：发帖/回复/点赞/转发/关注/取关/删除/编辑 → 对应活动；公开帖投递 followers + 提及对象 + 共享 inbox。
- 可见性：`to`/`cc` 含 `as:Public` 或 followers 集合；`inReplyTo`、`tag`、`attachment`。
- 集合分页：`first`/`next`/`last`/`prev`。

**签名与安全**
- 出站：draft-cavage HTTP Signatures + Digest；后续 RFC 9421 与 Ed25519。
- 入站流水线：限流 → 取键 → 校验 Date/Digest/签名 → 域一致性 → 按 ID 去重 → 事务落库 + 入队。
- 出站抓取：解析 → SSRF 校验 → 绑定 IP → 重定向逐跳校验 → 限制大小/时间。
- 内容处理：白名单 HTML 净化；`content`/`contentMap`；媒体 magic bytes/大小。
- 反滥用：注册策略、速率限制、域黑/白名单、举报与审核、死信告警。

---

## 8. 安全与生产化清单

- **传输**：TLS 1.2 最低、优先 1.3；证书热重载；c2s STARTTLS 强制、s2s 证书身份校验；XMPP 5222/5269 在进程内完成 TLS。
- **认证与口令**：SCRAM-SHA-256(-PLUS) 默认、SCRAM-SHA-1(-PLUS) 兼容；不落明文口令；认证失败按账号+IP 节流；token 只存哈希。
- **密钥管理**：Actor 私钥与敏感凭据用主密钥 AEAD 加密，主密钥来自环境变量或 0600 文件（预留 KMS）；AP 中通过 `publicKey` 过渡期轮换。
- **资源限制**：每连接 stanza 大小/速率/队列深度、XML 深度/属性数、HTTP 请求大小与超时、慢连接清理、上传配额、连接数限制。
- **XMPP 防护**：禁 DTD/实体扩展、JID 规范化防混淆、s2s 出站防放大、不信任 stream `from` 头、隔离组件与用户命名空间。
- **日志与隐私**：默认不记录消息正文与口令类数据；结构化日志带关联 ID；审计日志记录管理动作与安全事件；MAM 保留策略可配置。
- **运维**：`messages doctor`（配置/数据库/证书/迁移状态自检）；优雅停机；备份恢复演练；零停机升级；Prometheus 指标。

---

## 9. 测试与验收策略

| 层次 | 工具与方式 | 覆盖 |
| --- | --- | --- |
| 单元测试 | `npl test` / `(npl test)` / SRFI 64；每个包 `tests/*.scm` | 解析器、JID/PRECIS 向量、SASL 向量、签名向量、SQL 方言、迁移、状态机 |
| 夹具/golden | 协议 XML/JSON 夹具 + 快照对比 | XEP 示例流、AP 活动样例、WebFinger/NodeInfo、分页集合 |
| 集成（无外部依赖） | `testkit`：SQLite 内存/临时文件 + fake clock + 进程内客户端 | c2s 会话全流程、离线/MAM/SM、AP inbox→outbox、重试与去重 |
| 双数据库矩阵 | CI：SQLite + PostgreSQL 服务容器，同一套仓储/迁移/集成测试 | 事务、并发租约、`SKIP LOCKED`、迁移、错误分类与重试 |
| XMPP 互通 | docker 中 Prosody/ejabberd 与 slixmpp 等客户端 | RFC 6120/6121 与常用 XEP 真实互操作 |
| Fediverse 互通 | docker 中 Mastodon 做关注/发帖/回复/点赞/转发/删除；自写对端测试签名边界 | AP 兼容性、HTTP 签名、集合分页、WebFinger |
| 安全测试 | 畸形 XML 模糊、超大 stanza、慢速攻击、SSRF、签名重放/篡改、限流与上传校验、TLS 扫描 | 拒绝服务与常见漏洞面 |
| 负载与稳定性 | 压测客户端：数千并发 c2s、消息扇出、AP 投递排队；长稳与故障注入 | 延迟、内存、背压、恢复与队列语义 |
| 兼容基线 | `docs/protocol-matrix.md` 记录每个 RFC/XEP/FEP 状态与测试用例；XEP-0479 Compliance Suites 2023 核心与 IM 配置 | 可审计的完成度 |

---

## 10. 里程碑与交付顺序

> 工时为单人粗估，含测试与文档。每个阶段以“验收标准”结束。

| 阶段 | 范围与交付 | 粗估 | 验收标准 |
| --- | --- | --- | --- |
| **P0 平台底座** | 直接用上游平台库；`dns`、`dbi-postgresql`；`storage`（方言、迁移、连接池、blob）、`jobs`、`testkit`、`telemetry` 雏形、`web` 安全抓取器与流式客户端骨架；根配置/ctx/CLI 骨架 | 2–3 周 | 双数据库跑通同一套迁移/事务/作业测试；TLS 服务端与 curl/openssl s_client 握手通过；SCRAM/Argon2id/签名测试向量通过；压测确认阻塞调用不卡住虚拟线程 carrier |
| **P1 单机 XMPP IM（MVP）** | c2s STARTTLS + SASL、bind、流错误、roster/订阅/presence、本地消息路由、离线消息、MAM、Carbons、Stream Management、vCard、ping/disco/version/time、账号管理 CLI、HTTP 健康检查 | 5–7 周 | 与 Prosody/ejabberd 客户端互通；Slixmpp/Conversations 可登录、加好友、收发、重连恢复；SQLite/PG 均通过集成测试 |
| **P2 XMPP S2S 联邦** | SRV 解析与缓存、出站连接池与队列、入站认证、TLS 证书身份校验、SASL EXTERNAL + Dialback、直连 TLS、Bidi、域策略限流 | 3–5 周 | 与 Prosody/ejabberd 双向 s2s 互通；错误码与重试正确；恶意入站流安全测试通过 |
| **P3 ActivityPub + 微博桥接** | `activity-pub`、`federation`（端点、验签流水线、投递 worker、远端缓存、SSRF/媒体/审核基础）、`microblog` 与时间线、`auth` 中 Actor 密钥、XMPP↔AP 桥接、上传与媒体、HTML 净化 | 5–7 周 | 与 Mastodon 互关注、发公开/仅关注者帖、回复/点赞/转发/删除；验签/重放/SSRF/超大请求测试通过；投递失败可重试并可从死信恢复 |
| **P4 群聊、PubSub 与完整 moments** | `pubsub`（XEP-0060 + PEP）、XEP-0277、`muc`、presence 高级、messaging 高级 | 5–7 周 | XEP-0045/0060/0163/0277 与主流客户端互操作；MUC 历史与 MAM 可查；XEP-0191/0444/0461/0308/0424 测试通过 |
| **P5 Web 连接、上传、组件 Bot 与推送** | RFC 7395 WebSocket、XEP-0363 上传、`bot` 与 XEP-0114 组件网关、XEP-0357 推送、最小资料/管理 API、现代认证按需 | 4–6 周 | 浏览器客户端经 WebSocket 登录收发；上传槽位与配额生效；示例 bot 按权限动作；WS 与 TCP 会话状态一致 |
| **P6 生产加固与规模化** | 多节点路由（PG NOTIFY）、对象存储 blob（可选）、可观测性、备份恢复、限流/反滥用/审核、负载与长稳、安全审计与部署文档 | 4–6 周+ | 负载/故障注入达标；备份可恢复；升级/回滚手册演练通过；协议矩阵状态与已知限制公开 |

**首个可演示切片**：P0 → P1，完成时可用真实 XMPP 客户端登录两台服务互发消息；P3 完成时 XMPP 发帖出现在 Mastodon 时间线并被远端回复。

---

## 11. 主要风险与应对

1. **异步 TLS 与连接组装的复杂度**：上游提供引擎与等待原语，但每连接单所有者事件循环、背压、TLS 错误处理仍需组装。应对：P1 先做单连接 spike，再上并发基准。
2. **NPL 生态剩余缺口**：HTTP 升级、DNS、PostgreSQL 构建依赖。应对：缺口收敛为独立包并先写契约测试；native 依赖在 CI 与 `deploy/` 固定。
3. **每连接内存与 GC 压力**：保守式 STW GC + 长连接。应对：stanza 缓冲有界、复用字节缓冲、P1 末做千级并发基准；必要时多进程分片。
4. **ActivityPub 生态碎片化**：应对：以 Mastodon 互操作为第一基准 + 自建测试对端；差异记入 `protocol-matrix.md`。
5. **PostgreSQL 与 SQLite 行为差异**：应对：双后端 CI 从 P0 跑同一套仓储测试；差异只在 `storage/dialect`。
6. **范围膨胀**：应对：严格按阶段验收；新增需求先改计划再动工。

---

## 12. 已确认决策

1. **平台能力路径**：直接使用已合入 NPL 0.1.1 的上游库；本仓库仅保留 `dbi-postgresql` 为 native 驱动（见 `docs/adr/0001`）。
2. **桥接语义**：AP Follow/Accept 对运行本软件的远端域自动映射为 XMPP roster 订阅；纯 AP 远端用户只作为微博联系人，不发起 s2s。
3. **部署起点**：单节点自托管；SQLite 默认，PostgreSQL 生产可选并进入 CI 双矩阵；横向扩展放 P6；XMPP 5222/5269 必须进程内 TLS。
4. **合规基线**：XEP-0479 Client/Server 核心 + IM 配置为 P1–P4 公开达标目标。
5. **Schema 迁移管理**：统一登记表为 `docs/schema-migrations.md`，SQL 源文件为唯一事实来源，生成物在 `pkgs/storage/lib/storage/migration-data.sld`。

---

## 13. 下一步

1. 完成 P0 剩余：`testkit`、`web` 骨架、`dns`、`dbi-postgresql`；扩展 `messages doctor` 的迁移状态检查。
2. 进入 P1：`pkgs/xmpp` 流式 XML/stanza/JID/SASL，再接 `connection`、`session`、`auth`。
3. 每完成一个模块，更新 `docs/protocol-matrix.md`；改 `package.meta` 后运行 `npl pkg resolve` 并保证 `npl test` 通过。
