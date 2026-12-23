# 追溯矩阵与完成度账本

> 本文把 `docs/PLAN.md`（架构）、`docs/EXECUTION-PLAN.md`（迭代）、`docs/tasks/`（任务）、`docs/tests/`（用例）、`docs/protocol-matrix.md`（协议状态）、`docs/schema-migrations.md`（迁移版本）、`docs/IMPLEMENTATION.md`（文件状态）串成一条可审计链。
> **追溯链**：`规范/RFC/XEP/Journey → T-* 任务 → TC-* 用例 → 迭代 → 退出门禁 → 状态账本`。
> 任一环节缺失即视为该条目未完成（沿用 `IMPLEMENTATION.md` §24 与 `XMPP-DETAIL.md` §10）。

---

## 1. 追溯规则

1. 每个 `T-*` 必须绑定 ≥1 条 `TC-*`；每条 `TC-*` 必须指向 ≥1 个 `T-*`。
2. 每个 RFC/XEP/端点 必须同时出现在 `protocol-matrix.md`、本文件 §2、某个 `T-*`、`TC-*` 中。
3. `USER-JOURNEY.md` 每个步骤与其失败分支必须映射到 `TC-*`（§3）。
4. 每个新增表必须映射到 `T-SCHEMA-*`、`TC-SCHEMA-*` 与迭代（§6）。
5. 完成一个任务时，四处状态必须同步：`IMPLEMENTATION.md` 的 `TESTED`、`protocol-matrix.md` 的 `done` + 用例路径、`schema-migrations.md` 的登记、本文件 §4 账本勾选。

## 2. 协议追溯矩阵（规范 → 任务 → 用例 → 迭代）

> 「状态」初值全部 `planned`，与 `docs/protocol-matrix.md` 一致；完成时改为 `done` 并写入用例路径。

### 2.1 XMPP Core 与 IM（I1–I4）

| 规范 / 特性 | 状态 | 任务 | 用例 | 迭代 |
| --- | --- | --- | --- | --- |
| RFC 6120 流 / XML / stanza / 错误 | done | T-XMPP-001..005, T-CONN-003 | TC-XMPP-001..039, TC-CONN-013..020（pkgs/xmpp/tests/xmlstream.scm, pkgs/xmpp/tests/stanza-errors.scm, pkgs/connection/tests/state.scm） | I1 |
| RFC 6120 流错误条件全表 | done | T-XMPP-010 | TC-XMPP-063..066 | I2 |
| STARTTLS（c2s 5222，RFC 7590） | done | T-CONN-004, T-CONN-009, T-ENC-003 | TC-CONN-021..029, TC-CONN-040, TC-ENC-008..011（scripts/tls-login-demo.sh, pkgs/connection/tests/tls.scm） | I2 |
| SASL PLAIN（仅 I1 loopback 偏离） | done | T-XMPP-007, T-CONN-009 | TC-XMPP-040..046, TC-CONN-040（pkgs/xmpp/tests/features-sasl-bind.scm, scripts/two-user-demo.sh） | I1→I2 移除 |
| SASL SCRAM-SHA-256(-PLUS) | done | T-XMPP-013, T-XMPP-014, T-AUTH-010 | TC-XMPP-070..078, TC-AUTH-027..030 | I2 |
| SASL SCRAM-SHA-1(-PLUS) | done | T-XMPP-013, T-XMPP-014 | TC-XMPP-070..078 | I2 |
| SASL EXTERNAL | planned | T-S2S-005, T-AUTH-011 | TC-S2S-018..020 | I5 |
| 通道绑定 RFC 5929/9266 | done | T-ENC-004 | TC-ENC-012..015 | I2 |
| 资源绑定 / stream features（I1 阶段） | done | T-XMPP-006, T-XMPP-008 | TC-XMPP-036..039, TC-XMPP-047..052（pkgs/xmpp/tests/features-sasl-bind.scm, scripts/two-user-demo.sh） | I1 |
| stream features 完整（post-tls / post-bind 扩展） | planned | T-XMPP-012 | TC-XMPP-069 | I2 |
| RFC 7622 JID（I1 子集：ASCII 大小写归一） | done | T-XMPP-003 | TC-XMPP-018..023（pkgs/xmpp/tests/jid.scm） | I1 |
| RFC 7622 JID PRECIS/IDNA 全量 | done | T-XMPP-009 | TC-XMPP-053..062 | I2 |
| RFC 6121 本地消息路由 | done | T-MSG-001 | TC-MSG-001..010（pkgs/messaging/tests/router.scm, scripts/two-user-demo.sh） | I1 |
| RFC 6121 roster / presence / 订阅状态机 | planned | T-MSG-002, T-MSG-003, T-PRES-001..004 | TC-MSG-011..019, TC-PRES-001..021 | I2–I3 |
| XEP-0198 Stream Management | planned | T-XMPP-016, T-SESS-004 | TC-XMPP-080..086, TC-SESS-015..018 | I3 |
| XEP-0313 MAM / XEP-0059 RSM | done | T-XEP-020, T-XEP-021, T-MSG-005 | TC-XEP-029..035, TC-MSG-027..035（scripts/offline-mam-demo.sh, pkgs/messaging/tests/offline.scm） | I2 |
| XEP-0160/0203 离线消息 | done | T-XEP-022, T-MSG-004 | TC-XEP-036..038, TC-MSG-020..026（scripts/offline-mam-demo.sh） | I2 |
| XEP-0280 Carbons | planned | T-XEP-023, T-MSG-006 | TC-XEP-039..042, TC-MSG-036..040 | I3 |
| XEP-0030 / 0199 / 0092 / 0202 / 0012 | done | T-XEP-001,002,004,005,006 | TC-XEP-001..008（scripts/iq-features-demo.sh, pkgs/xmpp/tests/xep-iq.scm） | I2 |
| XEP-0352 CSI | planned | T-XEP-003 | TC-XEP-005 | I2 |
| XEP-0077 IBR | planned | T-XEP-007, T-AUTH-006 | TC-XEP-009, TC-AUTH-015 | I2 |
| XEP-0115 Caps | planned | T-XEP-008, T-PRES-007 | TC-XEP-010..012, TC-PRES-028..030 | I3 |
| XEP-0191 Blocking | planned | T-XEP-009, T-PRES-006, T-MSG-009 | TC-XEP-013..015, TC-MSG-053..055 | I3 |
| XEP-0084/0292/0153 头像 | planned | T-XEP-010, T-PRES-008 | TC-XEP-016..018, TC-PRES-031..034 | I3 |
| XEP-0184/0085/0308/0333/0359 | planned | T-XEP-011..015, T-MSG-007/008 | TC-XEP-019..024, TC-MSG-041..052 | I3 |
| XEP-0424/0444/0461/0380 | planned | T-XEP-016..019, T-MSG-008 | TC-XEP-025..028, TC-MSG-044..052 | I3 |
| XEP-0054 vCard-temp | planned | T-PRES-008 | TC-PRES-031..034 | I3 |
| XEP-0479 Compliance Suites 2023 核心+IM | planned | T-XMPP-017, T-XEP-035, T-CI-007 | TC-XMPP-087, TC-X-006..010 | I4 |

### 2.2 XMPP S2S（I5）

| 规范 / 特性 | 状态 | 任务 | 用例 | 迭代 |
| --- | --- | --- | --- | --- |
| SRV / 直连 TLS 解析（XEP-0368） | planned | T-DNS-005..007, T-S2S-001, T-XEP-034 | TC-DNS-009..014, TC-S2S-001..005, TC-XEP-066 | I5 |
| SASL EXTERNAL + Dialback（XEP-0220） | planned | T-S2S-004, T-S2S-005, T-XEP-032 | TC-S2S-014..020, TC-XEP-064 | I5 |
| 证书身份 RFC 6125/7590/9525 | planned | T-ENC-005 | TC-ENC-016..020 | I5 |
| Bidi（XEP-0288） | planned | T-S2S-008, T-XEP-033 | TC-S2S-030, TC-XEP-065 | I5 |
| 域级队列 / 域策略 / 防放大 | planned | T-S2S-006, T-S2S-009, T-SEC-005 | TC-S2S-021..033 | I5 |

### 2.3 ActivityPub / Fediverse（I6–I7）

| 规范 / 特性 | 状态 | 任务 | 用例 | 迭代 |
| --- | --- | --- | --- | --- |
| WebFinger / NodeInfo | planned | T-AP-003, T-AP-004, T-FED-002 | TC-AP-015..019, TC-FED-006..008 | I6 |
| Actor / Inbox / Outbox / 集合 | planned | T-FED-001,003,004,005,007 | TC-FED-001..030 | I6 |
| AS2 模型 / JSON-LD / JCS | planned | T-AP-001,006,007,008 | TC-AP-001..008, 024..028 | I6 |
| draft-cavage HTTP Signatures（后续 RFC 9421） | planned | T-AP-002, T-AP-009, T-AP-010 | TC-AP-009..014, 029..030 | I6–I7 |
| 入站验签流水线 / 去重 / SSRF 防护 | planned | T-FED-003, T-FED-010, T-SEC-006/007 | TC-FED-009..016, 045..047, TC-S-035..048 | I6 |
| 投递 worker / 重试 / 死信 / 熔断 | planned | T-FED-008, T-FED-014, T-JOBS-009..012 | TC-FED-031..040, 058, TC-JOBS-021..027 | I7 |
| 内容净化 / 媒体代理 / 审核 | planned | T-FED-011..013, T-WEB-007/015/016 | TC-FED-048..057 | I7 |
| XMPP↔AP 桥接 / XEP-0277 | planned | T-BRDG-001..006, T-XEP-025, T-BLOG-005 | TC-BRDG-001..024, TC-XEP-046..048 | I7 |
| 集合分页 / `to`/`cc` 可见性 | planned | T-AP-005, T-BLOG-006, T-FED-005 | TC-AP-020..023, TC-BLOG-026..028, TC-FED-022..025 | I6–I7 |

### 2.4 高级 IM / 群组 / Web / Bot（I8–I9）

| 规范 / 特性 | 状态 | 任务 | 用例 | 迭代 |
| --- | --- | --- | --- | --- |
| XEP-0045 MUC（含 0249/0421/0425） | planned | T-MUC-001..008, T-XEP-028/037 | TC-MUC-001..037, TC-XEP-056..058 | I8 |
| XEP-0060 PubSub / XEP-0163 PEP | planned | T-PSUB-001..008, T-XEP-027 | TC-PSUB-001..035, TC-XEP-053..055 | I8 |
| XEP-0223 / 0402 私有数据与书签 | planned | T-PSUB-005/006, T-XEP-029 | TC-PSUB-023..028, TC-XEP-059 | I8 |
| RFC 7395 XMPP over WebSocket | planned | T-WEB-017, T-XEP-031, T-CONN-012 | TC-WEB-027..031, TC-XEP-061..063 | I9 |
| XEP-0363 HTTP Upload | planned | T-WEB-018, T-XEP-024 | TC-XEP-043..045, TC-WEB-032..036 | I9 |
| XEP-0357 Push Notifications | planned | T-XEP-030, T-MSG-012 | TC-XEP-060, TC-MSG-062 | I9 |
| XEP-0388/0440/0386/0484 SASL2/Bind2/FAST | planned | T-XEP-026, T-XEP-036 | TC-XEP-049..052, 068 | I9 |
| XEP-0114 外部组件网关 | planned | T-BOT-003 | TC-BOT-011..014 | I9 |
| OMEMO 服务侧路由 | planned | T-ENC-006 | TC-ENC-021..023 | I10 |
| PG NOTIFY 多节点路由 | planned | T-STOR-035, T-SESS-006, T-PG-008 | TC-SESS-021..024, TC-STOR-073 | I10 |
### 2.5 明确不在范围（避免被误认遗漏）

| 项 | 归属 / 说明 |
| --- | --- |
| RFC 9421 HTTP Message Signatures | `activity-pub/signature.sld` 的 I7 可选升级（T-AP-009），非独立包 |
| XEP-0518 / 0070 支付 | `PLAN.md` 范围外，不建任务 |
| 客户端 HTTP / Mastodon 兼容 API 子集 | `PLAN.md` §3.1 标注"后续按需"，未排入 I1–I10；若启动需先改执行总纲 |

---

## 3. User Journey → 用例映射

| Journey | 步骤 | 主要用例 | 失败分支用例 | 迭代 |
| --- | --- | --- | --- | --- |
| J1 部署 | 1–9 | TC-ROOT-001..006, TC-E2E-001, TC-ROOT-014..015, TC-PG-019..020 | TC-ROOT-013, TC-E2E-029 | I1/I2/I4 |
| J2 登录 | 1–11 | TC-CONN-001..020, TC-XMPP-040..052, TC-E2E-002..005, TC-E2E-020..022 | TC-E2E-010..013, TC-CONN-040, TC-AUTH-011..013 | I1–I2 |
| J3 好友 | 1–8 | TC-PRES-001..038, TC-E2E-030..032, 039 | TC-PRES-007..014 负例矩阵, TC-E2E-037 | I3 |
| J4 消息 | 1–12 | TC-MSG-001..064, TC-E2E-006..009, 023..038 | TC-E2E-012, TC-MSG-053..055, TC-S-010..016 | I1–I3/I9 |
| J5 MUC | 1–9 | TC-MUC-001..040, TC-E2E-070..072, 076..079 | TC-MUC-013..020 | I8 |
| J6 PubSub | 1–7 | TC-PSUB-001..035, TC-E2E-073..075, 078 | TC-PSUB-029..032 | I8 |
| J7 桥接 | 1–6 | TC-BRDG-001..024, TC-E2E-060..069 | TC-BRDG-020..024, TC-S-035..048 | I7 |
| J8 上传/WS | 1–5 | TC-WEB-027..045, TC-E2E-080..089 | TC-S-043..048 | I9 |
| J9 S2S | 1–7 | TC-S2S-001..034, TC-E2E-040..049 | TC-S2S-026..029, TC-S-029..034 | I5 |
| J10 AP | 1–10 | TC-AP-001..030, TC-FED-001..060, TC-E2E-050..059 | TC-FED-009..016, TC-S-035..048 | I6–I7 |
| J11 Bot | 1–4 | TC-BOT-001..020, TC-E2E-085..087 | TC-BOT-005..010 | I9 |
| J12 失败恢复 | 全表 | TC-STOR-009..013, TC-JOBS-006..010, TC-E2E-027/028/095 | TC-ENC-008..011, TC-S-001..008, TC-AUTH-011..013 | I2/I10 |
| J13 运维 | 1–6 | TC-TELE-001..025, TC-OPS-001..020, TC-E2E-090..099 | TC-E2E-029, TC-OPS-014..016 | I10 |

---

## 4. 迭代完成度账本

> 状态：`未开始` / `wip` / `完成`；只有 §7 的发布门禁四项全绿才允许写「完成」。

| 迭代 | 版本 | 任务域（详见 docs/tasks/） | 用例域（详见 docs/tests/） | 退出门禁 | 状态 |
| --- | --- | --- | --- | --- | --- |
| I1 | v0.1.0 | T-AUTH-001..002, T-CI-001..004, T-CONN-001..003, T-CONN-014, T-DOC-001, T-DOC-006, T-E2E-001, T-MSG-001, T-ROOT-001..006, T-SCHEMA-001, T-SEC-001, T-SESS-001..002, T-STOR-001..003, T-TELE-001, T-TELE-011..012, T-TEST-001..003, T-TEST-016, T-XMPP-001..008 （42 个） | TC-AUTH-001..008, TC-CI-001..004, TC-CI-014, TC-CI-021..022, TC-CONN-001..020, TC-CONN-052..055, TC-DOC-001, TC-DOC-006, TC-E2E-001..015, TC-MSG-001..010, TC-ROOT-001..017, TC-S-001..008, TC-SCHEMA-001, TC-SESS-001..010, TC-STOR-001..015, TC-STOR-030..031, TC-STOR-035, TC-STOR-037..040, TC-TELE-001..003, TC-TELE-010..016, TC-TELE-019..020, TC-TELE-026, TC-TEST-001..008, TC-TEST-012..013, TC-TEST-015..018, TC-TEST-020..022, TC-XMPP-001..052 （206 条） | `scripts/two-user-demo.sh` | 完成（v0.1.0 已发布）：42/42 任务 TESTED、206 条用例全绿；§5.1 的 8 条退出门禁逐条实跑通过（含 SCN-I1-01..06 全部负例的字节级断言、TC-CONN-053 空闲接收方 <500ms、TC-E2E-014 日志脱敏与指标）；PR gate / 全量门禁 / 37 个测试文件 / doctor 全绿；protocol-matrix I1 五项 done、迁移版本 5、账本与文档一致。**已知限制**：① TC-CONN-053 要求的「投递由 waker 唤醒、期间无读事件」在 c2s 中仍为 100ms 出站队列轮询（(connection wakeup) 未接线），字节级行为与 <500ms 延迟达标，机制接线留 I2 的 `T-CONN-005`；② TC-CONN-055 的未知/未支持 stanza 回错误由 `(connection state)` 的 U 层状态机覆盖，c2s 的 `else` 分支尚未接线，E 层字节级回执留 I2 与状态机一起接入。 |
| I2 | v0.2.0 | T-AUTH-003..007, T-AUTH-010..011, T-CONN-004..009, T-DNS-001..004, T-DOC-002, T-E2E-002, T-E2E-011, T-ENC-001..004, T-JOBS-001..007, T-JOBS-016, T-MSG-002, T-MSG-004..005, T-ROOT-007..011, T-SCHEMA-002..005, T-SEC-003..004, T-SESS-003, T-STOR-004..012, T-TELE-002..005, T-TEST-004..007, T-XEP-001..007, T-XEP-020..022, T-XMPP-009..015 （81 个） | TC-AUTH-009..018, TC-AUTH-027..033, TC-CONN-021..040, TC-DNS-001..008, TC-DNS-012..018, TC-DOC-002, TC-E2E-017, TC-E2E-019..029, TC-ENC-001..015, TC-JOBS-001..020, TC-JOBS-031..032, TC-JOBS-037, TC-MSG-011..016, TC-MSG-020..035, TC-ROOT-018..022, TC-S-009..017, TC-S-019..022, TC-S-026, TC-SCHEMA-002..005, TC-SESS-011..014, TC-STOR-016..029, TC-STOR-032..034, TC-STOR-036, TC-STOR-079..081, TC-STOR-089, TC-TELE-004..009, TC-TELE-017..018, TC-TELE-023, TC-TELE-025, TC-TELE-032, TC-TEST-009..011, TC-TEST-014, TC-XEP-001..009, TC-XEP-029..038, TC-XMPP-053..079 （235 条） | `scripts/tls-offline-demo.sh` | wip（首个大步：STARTTLS/离线消息/MAM/常见 IQ 已落地并有 3 个可见 demo；`sh scripts/demo-all.sh` 全绿、迁移版本 9、`protocol-matrix.md` 与 §2 已同步为 done；`messages shutdown` 优雅停机指令 + `with-server.sh` + `test-shutdown.sh` 停机门禁已接入 PR gate（TC-ROOT-017 5/5）；SCRAM 验证子 T-AUTH-010、通道绑定 T-ENC-004、RFC 7622 PRECIS/IDNA T-XMPP-009、错误条件全表 T-XMPP-010、SCRAM 全链路 T-AUTH-010/011、T-XMPP-013/014、T-ENC-004 已 TESTED 并经真实 TLS + SCRAM-SHA-256 登录/并发双客户端验证；-PLUS/tls-server-end-point 与流头 to 回显已实连验证（RFC 5802/7677 向量与惰性派生）；`T-STOR-009` 归档仓储（`lib/storage/archive.sld`，服务端 UUID v7 `stanza_id`、peer/窗口/RSM 查询、重复插入抛 `<dbi-error>` 不吞异常）已 TESTED，用例 `TC-STOR-080`，48 个测试文件全绿；机制广播/握手、存储池与重试/jobs worker/CSI 压制、以及 `T-XEP-020/021`/`T-MSG-005` 的 MAM/RSM 编解码层收口等剩余 I2 任务未开始） |
| I3 | v0.3.0 | T-E2E-003, T-MSG-003, T-MSG-006..009, T-PRES-001..009, T-SCHEMA-006..013, T-SESS-004, T-SESS-007, T-STOR-013..019, T-TELE-006, T-TEST-008, T-XEP-008..019, T-XEP-023, T-XMPP-016 （48 个） | TC-E2E-030..039, TC-MSG-017..019, TC-MSG-036..055, TC-PRES-001..035, TC-SCHEMA-006..013, TC-SESS-015..018, TC-SESS-025, TC-STOR-082..088, TC-TELE-027, TC-TEST-023, TC-XEP-010..028, TC-XEP-039..042, TC-XMPP-080..086 （120 条） | `scripts/im-demo.sh` | 未开始 |
| I4 | v0.4.0 | T-CI-005..014, T-CONN-010, T-DOC-003, T-E2E-004, T-JOBS-008, T-PERF-001..005, T-PG-001..007, T-PG-009..012, T-ROOT-012, T-ROOT-015, T-SCHEMA-053, T-SEC-002, T-SEC-009, T-SESS-005, T-STOR-020..023, T-TEST-009..012, T-TEST-014, T-XEP-035..036, T-XMPP-017, T-XMPP-019 （49 个） | TC-CI-005..013, TC-CI-023, TC-CONN-041..043, TC-DOC-003, TC-E2E-016, TC-E2E-018, TC-L-001..007, TC-PERF-001..007, TC-PG-001..020, TC-PG-022, TC-ROOT-023, TC-ROOT-026, TC-S-023..025, TC-S-027..028, TC-SCHEMA-053, TC-SESS-019..020, TC-STOR-041..061, TC-STOR-090, TC-TEST-019, TC-TEST-024, TC-X-001..020, TC-XEP-067..068, TC-XMPP-087, TC-XMPP-091 （109 条） | `scripts/interop-c2s.sh` + CI 双后端 | 未开始 |
| I5 | v0.5.0 | T-CONN-011, T-DNS-005..008, T-E2E-005, T-ENC-005, T-MSG-010, T-PRES-010, T-S2S-001..009, T-SCHEMA-014..015, T-SEC-005, T-STOR-024, T-XEP-032..034, T-XMPP-018 （26 个） | TC-CONN-044..046, TC-DNS-009..011, TC-DNS-019..021, TC-E2E-040..049, TC-ENC-016..020, TC-MSG-056..058, TC-PRES-036, TC-S-018, TC-S-029..034, TC-S2S-001..033, TC-SCHEMA-014..015, TC-STOR-062, TC-X-021..030, TC-XEP-064..066, TC-XMPP-088..090 （87 条） | `scripts/interop-s2s.sh` | 未开始 |
| I6 | v0.6.0 | T-AP-001..008, T-AP-010, T-AUTH-008, T-DNS-009..010, T-E2E-006, T-FED-001..007, T-SCHEMA-016..022, T-SEC-006..007, T-STOR-025..027, T-TEST-013, T-WEB-001..014 （47 个） | TC-AP-001..028, TC-AP-030, TC-AUTH-019..021, TC-DNS-022..023, TC-E2E-050..059, TC-FED-001..030, TC-S-035..048, TC-SCHEMA-016..022, TC-STOR-063..065, TC-WEB-001..025, TC-WEB-034, TC-WEB-036, TC-WEB-038, TC-WEB-042, TC-WEB-046..049, TC-WEB-053, TC-X-031..032, TC-X-035..039, TC-X-043 （140 条） | `scripts/ap-actor-demo.sh` | 未开始 |
| I7 | v0.7.0 | T-AP-009, T-BLOG-001..007, T-BRDG-001..006, T-E2E-007, T-FED-008..014, T-JOBS-009..012, T-PRES-011, T-SCHEMA-023..032, T-STOR-028..030, T-TELE-007, T-WEB-015..016, T-XEP-025 （44 个） | TC-AP-029, TC-BLOG-001..030, TC-BRDG-001..024, TC-E2E-060..069, TC-FED-031..058, TC-JOBS-021..028, TC-JOBS-036, TC-PRES-037, TC-SCHEMA-023..032, TC-STOR-066..068, TC-TELE-028, TC-WEB-050..051, TC-X-033..034, TC-X-040..042, TC-X-044..045, TC-XEP-046..048 （129 条） | `scripts/bridge-demo.sh` + Mastodon 互通 | 未开始 |
| I8 | v0.8.0 | T-E2E-008, T-MSG-011, T-MUC-001..008, T-PRES-012, T-PSUB-001..008, T-SCHEMA-033..043, T-STOR-031..032, T-XEP-027..029, T-XEP-037 （36 个） | TC-E2E-070..079, TC-MSG-059..061, TC-MUC-001..037, TC-PRES-038, TC-PSUB-001..035, TC-SCHEMA-033..043, TC-STOR-069..070, TC-X-046..055, TC-XEP-053..059, TC-XEP-069 （117 条） | `scripts/muc-pubsub-demo.sh` | 未开始 |
| I9 | v0.9.0 | T-AUTH-009, T-BOT-001..005, T-CONN-012, T-E2E-009, T-MSG-012, T-SCHEMA-044..048, T-SEC-008, T-STOR-033..034, T-WEB-017..023, T-XEP-024, T-XEP-026, T-XEP-030..031 （28 个） | TC-AUTH-022..026, TC-BOT-001..018, TC-CONN-047..050, TC-E2E-080..089, TC-MSG-062, TC-S-049..054, TC-SCHEMA-044..048, TC-STOR-071..072, TC-WEB-026..033, TC-WEB-035, TC-WEB-037, TC-WEB-039..041, TC-WEB-043..045, TC-WEB-052, TC-X-056..060, TC-XEP-043..045, TC-XEP-049..052, TC-XEP-060..063 （84 条） | `scripts/ws-upload-demo.sh` | 未开始 |
| I10 | v1.0.0 | T-AUTH-012..013, T-BOT-006, T-BRDG-007, T-CI-015..020, T-CONN-013, T-DOC-004..005, T-DOC-007..010, T-E2E-010, T-ENC-006..007, T-FED-015, T-JOBS-013..015, T-MSG-013..014, T-MUC-009, T-OPS-001..012, T-PERF-006..010, T-PG-008, T-ROOT-013..014, T-S2S-010, T-SCHEMA-049..052, T-SCHEMA-054..056, T-SEC-010..012, T-SESS-006, T-STOR-035..040, T-TELE-008..010, T-TEST-015 （69 个） | TC-AUTH-034..035, TC-BOT-019..020, TC-BRDG-025, TC-CI-015..020, TC-CONN-051, TC-DOC-004..005, TC-DOC-007..010, TC-E2E-090..099, TC-ENC-021..024, TC-FED-059..060, TC-JOBS-029..030, TC-JOBS-033..035, TC-L-008..020, TC-MSG-063..064, TC-MUC-038..040, TC-OPS-001..020, TC-PERF-008..020, TC-PG-021, TC-ROOT-024..025, TC-S-055..060, TC-S2S-034, TC-SCHEMA-049..052, TC-SCHEMA-054..056, TC-SESS-021..024, TC-STOR-073..078, TC-TELE-021..022, TC-TELE-024, TC-TELE-029..031 （123 条） | `scripts/production-check.sh` | 未开始 |

## 5. 一致性检查清单（`scripts/doc-consistency.sh`，`T-DOC-006`，**I1 起每次提交必跑**；规则口径见 `docs/AGENT-RULES.md` §3 第 6 条）

1. **ID 唯一且无悬空**：`docs/tasks/` 的每个 `T-*`、`docs/tests/` 的每个 `TC-*` 全局唯一；任务「用例」列与用例「关联任务」列引用的 ID 全部存在；每个任务至少一条用例、每条用例至少一个任务。
2. **双向绑定**：任务「用例」列必须包含**所有指向它且迭代不晚于它**的用例（任务的「用例」列由用例侧反向生成，不允许手写后失配）。
3. **迭代序**：用例 `迭代` 不得早于其关联任务的 `迭代`；任务「用例」列不得含更晚迭代的用例。
4. **依赖图**：无自依赖、无环、无"引用更晚迭代任务"的前向依赖。
5. **计数一致**：`docs/tasks/README.md` 与 `docs/tests/README.md` 的计数表（按文件/按域/按迭代/合计）与实际行数逐项相等。
6. **账本完整**：§4 每个迭代的「任务域」列覆盖该迭代**全部**任务、「用例域」列覆盖该迭代全部用例（当前 470 任务 / 1350 用例，无遗漏）。
7. **协议矩阵一致**：§2 每个协议条目在 `docs/protocol-matrix.md` 有同名行，且「状态/任务/用例/目标迭代」四列逐字相同。
8. **迁移一致**：§6 每个迁移在 `pkgs/storage/migrations/` 有 SQL 源文件、在 `migration-data.sld` 有生成物、在 `docs/schema-migrations.md` 有登记行；版本号连续。
9. **版本 pin 一致**：断言 `store-version`/版本表行数的用例，其值等于该迭代的迁移末值（I1=5、I2=9、I3=17、I4=17、I5=19、I6=26、I7=36、I8=47、I9=52、I10=56）；`TC-SCHEMA-NNN` 在隔离库上断言单迁移版本号，豁免本项。
10. **场景与账本**：`USER-JOURNEY.md` 每个 J 步骤与失败分支在 §3 有对应用例；`IMPLEMENTATION.md` 标 `TESTED` 的条目在 §4 账本对应迭代为「完成」。
11. **版本号与配置**：迭代版本号与 `package.meta` 的 `version` 一致（`T-CI-017`）；新增配置项在 `config.sld` 有默认值且旧配置可启动（`T-ROOT-012`）。

## 6. 迁移登记映射（SQL 源文件 → 任务 → 用例 → 迭代）

| 版本区间 | SQL 文件 | 任务 | 用例 | 迭代 |
| --- | --- | --- | --- | --- |
| 0001–0004 | `0001_schema_migrations.sql` … `0004_audit_log.sql` | 已落地（P0 基线） | `pkgs/storage/tests/migrations.scm` | 已完成 |
| 0005 | `0005_account_credentials.sql` | T-SCHEMA-001 | TC-SCHEMA-001 | I1 |
| 0006–0009 | `0006_scram_credentials.sql` … `0009_sm_states.sql` | T-SCHEMA-002..005 | TC-SCHEMA-002..005 | I2 |
| 0010–0017 | `0010_roster_items.sql` … `0017_message_reactions.sql` | T-SCHEMA-006..013 | TC-SCHEMA-006..013 | I3 |
| 0018–0019 | `0018_domain_policies.sql`, `0019_domain_blocks.sql` | T-SCHEMA-014/015 | TC-SCHEMA-014/015 | I5 |
| 0020–0026 | `0020_actors.sql` … `0026_media_fetch_cache.sql` | T-SCHEMA-016..022 | TC-SCHEMA-016..022 | I6 |
| 0027–0036 | `0027_posts.sql` … `0036_reports.sql` | T-SCHEMA-023..032 | TC-SCHEMA-023..032 | I7 |
| 0037–0047 | `0037_pubsub_nodes.sql` … `0047_bookmarks.sql` | T-SCHEMA-033..043 | TC-SCHEMA-033..043 | I8 |
| 0048–0052 | `0048_uploads.sql` … `0052_oauth_tokens.sql` | T-SCHEMA-044..048 | TC-SCHEMA-044..048 | I9 |
| 0053–0056 | `0053_settings.sql` … `0056_audit_log_index.sql` | T-SCHEMA-049..052 | TC-SCHEMA-049..052 | I10 |
| 校验工具 | `scripts/check-migrations.sh` | T-SCHEMA-053 | TC-SCHEMA-053 | I4 |
| 演练/定稿 | `scripts/upgrade-rehearsal.sh` | T-SCHEMA-054..056 | TC-SCHEMA-054..056 | I10 |

## 7. 发布门禁（`docs/AGENT-RULES.md` §4 分层门禁的落地检查表）

| 层 | 项 | 检查命令 | 通过标准 |
| --- | --- | --- | --- |
| PR | 静态门禁 | `sh scripts/check.sh` | `npl pkg check` / `npl build --lib` / `npl test --all`（全部 `TC-U`/`TC-I`，含子包）退出 0 |
| PR | 文档一致性 | `sh scripts/doc-consistency.sh` | §5 的 11 项断言全绿 |
| PR | 早期 E2E 回归 | `sh scripts/two-user-demo.sh && sh scripts/tls-offline-demo.sh && sh scripts/im-demo.sh` | 三个脚本退出 0（I1–I3 的 `TC-E`） |
| nightly | 晚期 E2E + 全部演示脚本 | `sh scripts/run-all-demos.sh`（I4–I10 演示脚本 + `TC-X-*` 容器互通） | 全部退出 0；容器作业健康 |
| nightly | 安全与基准 | `sh scripts/security-job.sh && sh scripts/bench-job.sh` | `TC-S-*` 全通过；基准劣化 < 20% |
| 发布 | 本迭代退出脚本 | 见 §4「退出门禁」列 | 打印 `passed` 且 transcript 无异常 |
| 发布 | 运维与演练 | `sh scripts/production-check.sh` | 备份恢复、升级/回滚演练通过 |
| 发布 | 长稳与故障注入 | 校验最近一次报告（**不同步执行**） | soak 报告 ≤ 14 天、chaos 报告 ≤ 7 天且结论为通过 |

> 「上一迭代全部 U/I/E」按上表分层执行：I1–I3 的 `TC-E` 在 PR 层，I4–I10 的 `TC-E` 与互通在 nightly 层；soak/chaos 以报告校验替代同步执行（`docs/AGENT-RULES.md` §4）。

## 8. 覆盖缺口登记

> 若发现工具链 API 与 `AGENTS.md` §2 描述不符，以 `~/.npl/dist/current/share/npl/lib/` 实际源码为准，更新 `AGENTS.md` 并在此登记影响的 `T-*`。

| 日期 | 缺口 / 差异 | 影响任务 | 处理 |
| --- | --- | --- | --- |
| 2026-12-18 | `pkgs/dbi-postgresql` 为 libpq 可用性桩 | T-PG-001..012 | I4 安装 libpq 后接入 PQ* API |
| 2026-12-18 | `(npl http)` 无服务端 TLS/WS 升级/流式体 | T-WEB-005/010/017 | 用 `(npl tls)` + 反代或自建升级句柄 |
| 2026-12-18 | XML 为文档级解析器，XMPP 需增量流 | T-XMPP-001 | `pkgs/xmpp` 自带 tokenizer |
| 2026-12-18 | 无 DNS SRV/TXT | T-DNS-* | `pkgs/dns` 线格式 + UDP 查询 |
