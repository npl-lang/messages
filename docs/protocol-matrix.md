# 协议支持矩阵（状态跟踪）

> 状态取值：`planned`（在计划中）、`wip`（实现中）、`done`（已实现并有测试）。
> 本文件与 `docs/TRACEABILITY.md` §2 **逐行一致**（同名、同任务、同用例、同目标迭代），由 `scripts/doc-consistency.sh` 校验；完成时把「状态」改为 `done` 并在「用例」列补上具体测试文件路径。
> 「目标迭代」是该条目**首次必须可验收**的版本；`I1→I2 移除` 表示 I1 临时偏离、I2 移除。
> 条目 → `T-*` 任务 → `TC-*` 用例 → 目标迭代的完整矩阵见 `docs/TRACEABILITY.md` §2；任务队列见 `docs/tasks/`，用例见 `docs/tests/`。

## XMPP Core 与 IM（I1–I4）

| 规范 / 特性 | 状态 | 目标迭代 | 任务 | 用例 | 备注 |
| --- | --- | --- | --- | --- | --- |
| RFC 6120 流 / XML / stanza / 错误 | done | I1 | T-XMPP-001..005, T-CONN-003 | TC-XMPP-001..039, TC-CONN-013..020（pkgs/xmpp/tests/xmlstream.scm, pkgs/xmpp/tests/stanza-errors.scm, pkgs/connection/tests/state.scm） | 增量 tokenizer；禁 DTD/注释/PI；64 KiB/深度 32/属性 64/UTF-8 校验 |
| RFC 6120 流错误条件全表 | done | I2 | T-XMPP-010 | TC-XMPP-063..066 | pkgs/xmpp/tests/errors-full.scm（22 条 stanza + 25 条流条件；规格写 24 条，按 RFC 6120 §4.9.3 实为 25 条） |
| STARTTLS（c2s 5222，RFC 7590） | done | I2 | T-CONN-004, T-CONN-009, T-ENC-003 | TC-CONN-021..029, TC-CONN-040, TC-ENC-008..011（scripts/tls-login-demo.sh, pkgs/connection/tests/tls.scm） | `(npl tls)` 异步会话 + poll-set/waker；成功后 `reset-parser!` |
| SASL PLAIN（仅 I1 loopback 偏离） | done | I1→I2 移除 | T-XMPP-007, T-CONN-009 | TC-XMPP-040..046, TC-CONN-040（pkgs/xmpp/tests/features-sasl-bind.scm, scripts/two-user-demo.sh） | **I1 偏离**：仅 `xmpp-host=127.0.0.1` 且 `allow-plaintext=#t`；I2 由 `T-CONN-009` 移除 |
| SASL SCRAM-SHA-256(-PLUS) | done | I2 | T-XMPP-013, T-XMPP-014, T-AUTH-010 | TC-XMPP-070..078, TC-AUTH-027..030 | pkgs/auth/tests/scram-store.scm, pkgs/xmpp/tests/scram.scm, pkgs/xmpp/tests/sasl-mechanisms.scm, scripts/tls-login-demo.sh（RFC 5802/7677 向量、机制广播、SCRAM-SHA-256 与 SHA-256-PLUS 真实 TLS 登录与 v= 校验） |
| SASL SCRAM-SHA-1(-PLUS) | done | I2 | T-XMPP-013, T-XMPP-014 | TC-XMPP-070..078 | — |
| SASL EXTERNAL | planned | I5 | T-S2S-005, T-AUTH-011 | TC-S2S-018..020 | — |
| 通道绑定 RFC 5929/9266 | done | I2 | T-ENC-004 | TC-ENC-012..015 | pkgs/encryption/tests/channel-binding.scm：`tls-server-end-point`/`exporter`（真实 TLS 会话）与 SCRAM-PLUS `c=` 一致 |
| 资源绑定 / stream features（I1 阶段） | done | I1 | T-XMPP-006, T-XMPP-008 | TC-XMPP-036..039, TC-XMPP-047..052（pkgs/xmpp/tests/features-sasl-bind.scm, scripts/two-user-demo.sh） | pre-tls/post-sasl/post-bind 三阶段；UUID v7 资源、reject/override 策略 |
| stream features 完整（post-tls / post-bind 扩展） | planned | I2 | T-XMPP-012 | TC-XMPP-069 | TLS 后不再广播 STARTTLS；post-bind 含 SM/Carbons/disco |
| RFC 7622 JID（I1 子集：ASCII 大小写归一） | done | I1 | T-XMPP-003 | TC-XMPP-018..023（pkgs/xmpp/tests/jid.scm） | I1 只做 ASCII 归一与基本字符校验；PRECIS/IDNA 全量见下一行 |
| RFC 7622 JID PRECIS/IDNA 全量 | done | I2 | T-XMPP-009 | TC-XMPP-053..062 | pkgs/xmpp/tests/jid-precis.scm：`(npl precis)` UsernameCaseMapped/OpaqueString + `(npl idna)` UTS#46 非过渡 |
| RFC 6121 本地消息路由 | done | I1 | T-MSG-001 | TC-MSG-001..010（pkgs/messaging/tests/router.scm, scripts/two-user-demo.sh） | bare/full 在线投递、from 强制改写、to 重写、离线返回 recipient-unavailable |
| RFC 6121 roster / presence / 订阅状态机 | planned | I2–I3 | T-MSG-002, T-MSG-003, T-PRES-001..004 | TC-MSG-011..019, TC-PRES-001..021 | 多资源优先级与 IQ/presence 分支在 I2；roster 与订阅状态机在 I3 |
| XEP-0198 Stream Management | planned | I3 | T-XMPP-016, T-SESS-004 | TC-XMPP-080..086, TC-SESS-015..018 | — |
| XEP-0313 MAM / XEP-0059 RSM | done | I2 | T-XEP-020, T-XEP-021, T-MSG-005 | TC-XEP-029..035, TC-MSG-027..035（scripts/offline-mam-demo.sh, pkgs/messaging/tests/offline.scm） | RSM 已从 I3 提前到 I2（MAM 分页依赖它）；归档仓储 `T-STOR-009`/`TC-STOR-080` 已 TESTED（服务端 UUID v7 `stanza_id`、peer/窗口/RSM 查询，重复插入抛 `<dbi-error>`）；`rsm.sld` 与 `mam-query`/`mam-result-page` 编解码层仍待收口 |
| XEP-0160/0203 离线消息 | done | I2 | T-XEP-022, T-MSG-004 | TC-XEP-036..038, TC-MSG-020..026（scripts/offline-mam-demo.sh） | — |
| XEP-0280 Carbons | planned | I3 | T-XEP-023, T-MSG-006 | TC-XEP-039..042, TC-MSG-036..040 | — |
| XEP-0030 / 0199 / 0092 / 0202 / 0012 | done | I2 | T-XEP-001,002,004,005,006 | TC-XEP-001..008（scripts/iq-features-demo.sh, pkgs/xmpp/tests/xep-iq.scm） | 其中 XEP-0012 Last Activity 在 I2 只交付查询，权限判定在 I3 |
| XEP-0352 CSI | planned | I2 | T-XEP-003 | TC-XEP-005 | I2 只交付编解码与状态；压制非关键 presence 在 I3 由 `T-PRES-003` 接入 |
| XEP-0077 IBR | planned | I2 | T-XEP-007, T-AUTH-006 | TC-XEP-009, TC-AUTH-015 | — |
| XEP-0115 Caps | planned | I3 | T-XEP-008, T-PRES-007 | TC-XEP-010..012, TC-PRES-028..030 | — |
| XEP-0191 Blocking | planned | I3 | T-XEP-009, T-PRES-006, T-MSG-009 | TC-XEP-013..015, TC-MSG-053..055 | — |
| XEP-0084/0292/0153 头像 | planned | I3 | T-XEP-010, T-PRES-008 | TC-XEP-016..018, TC-PRES-031..034 | — |
| XEP-0184/0085/0308/0333/0359 | planned | I3 | T-XEP-011..015, T-MSG-007/008 | TC-XEP-019..024, TC-MSG-041..052 | — |
| XEP-0424/0444/0461/0380 | planned | I3 | T-XEP-016..019, T-MSG-008 | TC-XEP-025..028, TC-MSG-044..052 | — |
| XEP-0054 vCard-temp | planned | I3 | T-PRES-008 | TC-PRES-031..034 | — |
| XEP-0479 Compliance Suites 2023 核心+IM | planned | I4 | T-XMPP-017, T-XEP-035, T-CI-007 | TC-XMPP-087, TC-X-006..010 | P1–P4 公开达标目标；I4 自检 + 互通套件 |

## XMPP S2S（I5）

| 规范 / 特性 | 状态 | 目标迭代 | 任务 | 用例 | 备注 |
| --- | --- | --- | --- | --- | --- |
| SRV / 直连 TLS 解析（XEP-0368） | planned | I5 | T-DNS-005..007, T-S2S-001, T-XEP-034 | TC-DNS-009..014, TC-S2S-001..005, TC-XEP-066 | `pkgs/dns` 线格式 + UDP；无 SRV 回退 5269；5270 直连 TLS |
| SASL EXTERNAL + Dialback（XEP-0220） | planned | I5 | T-S2S-004, T-S2S-005, T-XEP-032 | TC-S2S-014..020, TC-XEP-064 | — |
| 证书身份 RFC 6125/7590/9525 | planned | I5 | T-ENC-005 | TC-ENC-016..020 | SAN 优先 / CN 回退 / 通配符仅最左 label；I2 只覆盖 c2s 加载与握手策略 |
| Bidi（XEP-0288） | planned | I5 | T-S2S-008, T-XEP-033 | TC-S2S-030, TC-XEP-065 | — |
| 域级队列 / 域策略 / 防放大 | planned | I5 | T-S2S-006, T-S2S-009, T-SEC-005 | TC-S2S-021..033 | — |

## ActivityPub / Fediverse（I6–I7）

| 规范 / 特性 | 状态 | 目标迭代 | 任务 | 用例 | 备注 |
| --- | --- | --- | --- | --- | --- |
| WebFinger / NodeInfo | planned | I6 | T-AP-003, T-AP-004, T-FED-002 | TC-AP-015..019, TC-FED-006..008 | — |
| Actor / Inbox / Outbox / 集合 | planned | I6 | T-FED-001,003,004,005,007 | TC-FED-001..030 | — |
| AS2 模型 / JSON-LD / JCS | planned | I6 | T-AP-001,006,007,008 | TC-AP-001..008, 024..028 | — |
| draft-cavage HTTP Signatures（后续 RFC 9421） | planned | I6–I7 | T-AP-002, T-AP-009, T-AP-010 | TC-AP-009..014, 029..030 | I6 draft-cavage；I7 可选升级 RFC 9421 双签 |
| 入站验签流水线 / 去重 / SSRF 防护 | planned | I6 | T-FED-003, T-FED-010, T-SEC-006/007 | TC-FED-009..016, 045..047, TC-S-035..048 | — |
| 投递 worker / 重试 / 死信 / 熔断 | planned | I7 | T-FED-008, T-FED-014, T-JOBS-009..012 | TC-FED-031..040, 058, TC-JOBS-021..027 | — |
| 内容净化 / 媒体代理 / 审核 | planned | I7 | T-FED-011..013, T-WEB-007/015/016 | TC-FED-048..057 | — |
| XMPP↔AP 桥接 / XEP-0277 | planned | I7 | T-BRDG-001..006, T-XEP-025, T-BLOG-005 | TC-BRDG-001..024, TC-XEP-046..048 | — |
| 集合分页 / `to`/`cc` 可见性 | planned | I6–I7 | T-AP-005, T-BLOG-006, T-FED-005 | TC-AP-020..023, TC-BLOG-026..028, TC-FED-022..025 | — |

## 高级 IM / 群组 / Web / Bot（I8–I9）

| 规范 / 特性 | 状态 | 目标迭代 | 任务 | 用例 | 备注 |
| --- | --- | --- | --- | --- | --- |
| XEP-0045 MUC（含 0249/0421/0425） | planned | I8 | T-MUC-001..008, T-XEP-028/037 | TC-MUC-001..037, TC-XEP-056..058 | — |
| XEP-0060 PubSub / XEP-0163 PEP | planned | I8 | T-PSUB-001..008, T-XEP-027 | TC-PSUB-001..035, TC-XEP-053..055 | — |
| XEP-0223 / 0402 私有数据与书签 | planned | I8 | T-PSUB-005/006, T-XEP-029 | TC-PSUB-023..028, TC-XEP-059 | — |
| RFC 7395 XMPP over WebSocket | planned | I9 | T-WEB-017, T-XEP-031, T-CONN-012 | TC-WEB-027..031, TC-XEP-061..063 | — |
| XEP-0363 HTTP Upload | planned | I9 | T-WEB-018, T-XEP-024 | TC-XEP-043..045, TC-WEB-032..036 | — |
| XEP-0357 Push Notifications | planned | I9 | T-XEP-030, T-MSG-012 | TC-XEP-060, TC-MSG-062 | — |
| XEP-0388/0440/0386/0484 SASL2/Bind2/FAST | planned | I9 | T-XEP-026, T-XEP-036 | TC-XEP-049..052, 068 | — |
| XEP-0114 外部组件网关 | planned | I9 | T-BOT-003 | TC-BOT-011..014 | — |
| OMEMO 服务侧路由 | planned | I10 | T-ENC-006 | TC-ENC-021..023 | 服务端只路由 device list 与 bundle，不解密 |
| PG NOTIFY 多节点路由 | planned | I10 | T-STOR-035, T-SESS-006, T-PG-008 | TC-SESS-021..024, TC-STOR-073 | I10；与 `T-SESS-006`/`T-STOR-035`/`T-PG-008` 一起构成多节点路由 |

## 明确不在范围（与 `TRACEABILITY.md` §2.5 一致）

| 项 | 归属 / 说明 |
| --- | --- |
| RFC 9421 HTTP Message Signatures | `activity-pub/signature.sld` 的 I7 可选升级（`T-AP-009`），非独立包 |
| XEP-0518 / 0070 支付 | `PLAN.md` 范围外，不建任务 |
| 客户端 HTTP / Mastodon 兼容 API 子集 | `PLAN.md` §3.1 标注"后续按需"，未排入 I1–I10；若启动需先改执行总纲 |
