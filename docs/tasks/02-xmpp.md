# 任务库 · XMPP 与领域服务（XMPP / XEP / AUTH / ENC / SESS / CONN / MSG / PRES / S2S）

> 图例与全局 DoD 见 `docs/tasks/README.md`；用例见 `docs/tests/02-xmpp.md` 与 `docs/tests/04-e2e-scenarios.md`。
> 规范细节权威：`docs/XMPP-DETAIL.md`（下称 `XD`），文件清单权威：`docs/IMPLEMENTATION.md` §9/§11–§17（下称 `IMPL`）。

## XMPP — `pkgs/xmpp/` 协议核心

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-XMPP-001 | I1 | 增量 XML 流解析器 | `lib/xmpp/xmlstream.sld`：`make-stream-parser`/`feed!`/`next-stanza`/`reset-parser!`; 流头校验 `to`/`version='1.0'`/命名空间；禁 DTD、注释、PI；stanza 64 KiB、深度 32、属性 64 上限；UTF-8 校验；XD §1.1 | — | TC-E2E-009, TC-E2E-013, TC-XMPP-001..012 |
| T-XMPP-002 | I1 | 序列化 | `lib/xmpp/serializer.sld`：`serialize-stanza`、转义 `&<>"'`、确定属性顺序、`stream-header`/`stream-close`（IMPL §9.1） | T-XMPP-001 | TC-XMPP-013..017 |
| T-XMPP-003 | I1 | JID 子集 | `lib/xmpp/jid.sld`：`string->jid`/`jid->string`/`jid-bare`/`jid-full`/`jid-domain`/`jid-localpart`/`jid-resource`/`jid=?`；ASCII 大小写归一（I2 由 T-XMPP-009 接 PRECIS/IDNA） | T-XMPP-001 | TC-XMPP-018..023 |
| T-XMPP-004 | I1 | stanza | `lib/xmpp/stanza.sld`：`make-message/make-iq/make-presence`、`stanza-type/id/from/to/lang`、`validate-stanza` | T-XMPP-001 | TC-XMPP-024..029 |
| T-XMPP-005 | I1 | 错误子集 | `lib/xmpp/errors.sld`：`bad-request`/`conflict`/`not-authorized`/`service-unavailable`/`item-not-found`/`recipient-unavailable` + `stream-error` | T-XMPP-002 | TC-XMPP-030..035 |
| T-XMPP-006 | I1 | stream features | `lib/xmpp/stream-features.sld`：`features-for ctx phase`，`pre-tls`/`post-sasl`/`post-bind` 阶段（IMPL §9.8） | T-XMPP-002 | TC-XMPP-036..039 |
| T-XMPP-007 | I1 | SASL PLAIN | `lib/xmpp/sasl.sld`：`advertise-sasl`/`sasl-select`/`sasl-step`；PLAIN base64(`\0user\0pass`) 编解码；仅 loopback 明文模式 | T-AUTH-001 | TC-E2E-003, TC-XMPP-040..046 |
| T-XMPP-008 | I1 | 资源绑定 | `lib/xmpp/bind.sld`：`bind-request`/`bind-result`/`bind-error`/`choose-resource`（UUID v7 生成、`reject`/`override` 策略） | T-XMPP-003 | TC-E2E-004, TC-XMPP-047..052 |
| T-XMPP-009 | I2 | JID PRECIS/IDNA 全量 | 接 `(npl precis)`/`(npl idna)`：localpart `UsernameCaseMapped`、resource `OpaqueString`、domain IDNA2008 UTS#46 非过渡；XD §2 全向量 | T-XMPP-003 | TC-XMPP-053..062 |
| T-XMPP-010 | I2 | 错误条件全表 | `errors.sld` 补齐 RFC 6120 §8.3 的 22 条 stanza 条件 + 24 条流错误条件 + `condition->http-like code`；未知→`undefined-condition` | T-XMPP-005 | TC-XMPP-063..066 |
| T-XMPP-011 | I2 | 序列化扩展 | 命名空间作用域、属性去重、`xml:lang`、空元素形式与 golden 往返 | T-XMPP-002 | TC-XMPP-067..068 |
| T-XMPP-012 | I2 | features 完整 | TLS 后不再广播 STARTTLS、post-sasl 只 bind、post-bind 含 SM/Carbons/disco | T-XMPP-006 | TC-XMPP-069 |
| T-XMPP-013 | I2 | SASL 机制全量 | `sasl.sld` 优先级 `SCRAM-SHA-256-PLUS > SCRAM-SHA-1-PLUS > SCRAM-SHA-256 > SCRAM-SHA-1 > EXTERNAL > PLAIN`；`plain-allowed?` 仅 TLS+配置开启 | T-AUTH-010, T-ENC-004 | TC-XMPP-070..073 |
| T-XMPP-014 | I2 | SCRAM 实现 | `lib/xmpp/scram.sld`：`scram-client-first`/`server-first`/`client-final`/`server-final`/`verify-stored-key`/`scram-username-escape/unescape`；RFC 5802/7677 向量 | T-AUTH-011 | TC-E2E-021, TC-XMPP-074..078 |
| T-XMPP-015 | I2 | stanza 分发框架 | 顶层 stanza 按 kind/NS 分发到注册 handler，`iq type` 白名单 | T-XMPP-004 | TC-XMPP-079 |
| T-XMPP-016 | I3 | Stream Management | `lib/xmpp/sm.sld`：`sm-enable`/`sm-enabled`/`sm-handle`/`sm-ack`/`sm-request`/`sm-resume`/`sm-failed`；状态 `accepted→running→resume→resumed / failed` | T-SESS-004 | TC-E2E-035, TC-XMPP-080..086 |
| T-XMPP-017 | I4 | 合规基线自检 | `tests/compliance-0479.scm`：XEP-0479 核心 + IM 配置 feature 清单断言（xd §9 关联） | T-XEP-036 | TC-X-010, TC-XMPP-087 |
| T-XMPP-018 | I5 | s2s 命名空间 | `xmlstream.sld` 支持 `jabber:server`、db 流头、`from`/`to` 域校验，不信任入站 `from` | T-XMPP-001 | TC-XMPP-088..090 |
| T-XMPP-019 | I4 | 解析器压力 | 1000 条随机合法/畸形流回放，内存与耗时上界断言 | T-TEST-011 | TC-XMPP-091 |

## XEP — `pkgs/xmpp/lib/xmpp/xep/*.sld`（统一导出 `encode-<xep>`/`decode-<xep>`/`feature-ns`/`disco-features`）

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-XEP-001 | I2 | XEP-0199 Ping | `ping.sld`：`encode-ping`/`decode-ping`/`handle-ping`，`type=set`→`bad-request` | T-XMPP-015 | TC-XEP-001 |
| T-XEP-002 | I2 | XEP-0030 Disco | `disco.sld`：`encode-disco-info`/`disco-info-for`/`disco-items-page`，必需 feature、节点不存在 `item-not-found` | T-XMPP-015 | TC-XEP-002..004 |
| T-XEP-003 | I2 | XEP-0352 CSI | `csi.sld`：`csi-active`/`csi-inactive` 编解码与状态记录；**I2 只交付状态与编解码**，"inactive 压制非关键 presence" 的接入在 I3 由 `T-PRES-003` 完成（断言见 TC-PRES-018） | T-XMPP-015 | TC-XEP-005 |
| T-XEP-004 | I2 | XEP-0012 Last Activity | `last-activity.sld`：`last-activity-for`，在线（查 session registry）返回 0、离线返回秒数；**I2 只交付查询与编解码**，roster 权限判定（`forbidden`）在 I3 由 `T-PRES-009` 接入 | T-SESS-001, T-XMPP-015 | TC-XEP-006 |
| T-XEP-005 | I2 | XEP-0202 Entity Time | `time.sld`：`entity-time-response`，`<tzo>+00:00</tzo>`、UTC 毫秒精度 | T-XMPP-015 | TC-XEP-007 |
| T-XEP-006 | I2 | XEP-0092 Version | `version.sld`：`version-response` 产品名/版本/os | T-XMPP-015 | TC-XEP-008 |
| T-XEP-007 | I2 | XEP-0077 IBR | `ibbr.sld`：`register-form`/`handle-register`，默认关闭→`service-unavailable` | T-AUTH-006 | TC-XEP-009 |
| T-XEP-008 | I3 | XEP-0115 Caps | `caps.sld`：`caps-ver` = base64(SHA-1(排序 feature 拼接))、`caps-parse`/`caps-cache-get/put` | T-STOR-018 | TC-XEP-010..012 |
| T-XEP-009 | I3 | XEP-0191 Blocking | `blocking.sld`：`block-add/remove`/`block-list`/`is-blocked?`、屏蔽推送 | T-STOR-015 | TC-E2E-037, TC-XEP-013..015 |
| T-XEP-010 | I3 | XEP-0084/0292/0153 头像 | `avatar.sld`：`avatar-metadata`/`avatar-data-get`/`avatar-hash`，与 vCard hash 一致 | T-STOR-017 | TC-XEP-016..018 |
| T-XEP-011 | I3 | XEP-0184 回执 | `receipts.sld`：`receipt-request`/`receipt-response`，`no-copy` 不复制回执 | T-MSG-006 | TC-XEP-019 |
| T-XEP-012 | I3 | XEP-0085 聊天状态 | `chatstate.sld`：`chatstate-parse`/`validate` 五状态、会话隔离 | T-XMPP-015 | TC-XEP-020 |
| T-XEP-013 | I3 | XEP-0308 更正 | `correction.sld`：`correction-validate`/`apply-correction`，跨用户拒绝、归档保留原文 | T-MSG-005 | TC-XEP-021 |
| T-XEP-014 | I3 | XEP-0333 标记 | `markers.sld`：`marker-parse`/`marker-validate` 四状态、幂等 | T-XMPP-015 | TC-XEP-022 |
| T-XEP-015 | I3 | XEP-0359 稳定 ID | `ids.sld`：`origin-id`/`stanza-id`/`sid-for`，MAM 结果携带 stanza-id | T-MSG-005 | TC-XEP-023..024 |
| T-XEP-016 | I3 | XEP-0424 撤回 | `retraction.sld`：`retract-message`/`apply-retraction`，仅本人、超时拒绝、tombstone 可配 | T-MSG-005 | TC-XEP-025 |
| T-XEP-017 | I3 | XEP-0444 表情 | `reactions.sld`：`reactions-parse`/`reactions-toggle`，每用户一次、emoji 白名单 | T-STOR-019 | TC-XEP-026 |
| T-XEP-018 | I3 | XEP-0461 回复 | `reply.sld`：`reply-to`/`validate-reply`，指向有效消息、不循环 | T-MSG-005 | TC-XEP-027 |
| T-XEP-019 | I3 | XEP-0380 EME | `encryption-marker.sld`：`encryption-marker?`/`strip-for-search`，密文不索引 | T-MSG-005 | TC-XEP-028 |
| T-XEP-020 | I2 | XEP-0059 RSM | `rsm.sld`：`rsm-parse`/`rsm-apply`/`rsm-result` 的 max/before/after/index；**I2 提前**（MAM 分页依赖它），原 I3 顺延部分并入 `T-XEP-021` | T-STOR-009 | TC-XEP-029..031 |
| T-XEP-021 | I2 | XEP-0313 MAM 基础 | `mam.sld`：`mam-query`/`mam-result-page`/`mam-finish`/`queryid` 回显/权限/空结果 | T-XEP-020 | TC-XEP-032..035 |
| T-XEP-022 | I2 | XEP-0160/0203 离线 | `offline.sld`：延迟戳 `jabber:x:delay`、保留期、上线按序投递 | T-MSG-004 | TC-XEP-036..038 |
| T-XEP-023 | I3 | XEP-0280 Carbons | `carbons.sld`：`carbons-enable/disable`/`wrap-sent/received`/`should-copy?`（`no-copy`/私聊/防环） | T-XMPP-015 | TC-E2E-034, TC-XEP-039..042 |
| T-XEP-024 | I9 | XEP-0363 上传 | `upload.sld`：`issue-slot`/`validate-upload`、大小/类型/一次性/过期/配额 | T-WEB-018 | TC-XEP-043..045 |
| T-XEP-025 | I7 | XEP-0277 微博 | `xep0277.sld`：`atom-entry->post`/`post->atom-entry`/`publish-to-pep`、规范 Atom 条目往返 | T-BLOG-001 | TC-XEP-046..048 |
| T-XEP-026 | I9 | SASL2 / Bind2 / FAST | `sasl2.sld`/`bind2.sld`：`sasl2-mechanisms`/`cb-type-capability`/`bind2-request`/`fast-handshake` | T-XMPP-013 | TC-X-060, TC-XEP-049..052 |
| T-XEP-027 | I8 | XEP-0060/0163 编解码 | `pubsub.sld`/`pep.sld`：节点/条目/通知 XML 编解码与 feature 声明 | T-PSUB-001 | TC-X-048, TC-XEP-053..055 |
| T-XEP-028 | I8 | XEP-0045 编解码 | `muc.sld`：presence join、roles、history、invite、status code 编解码 | T-MUC-001 | TC-X-049, TC-XEP-056..058 |
| T-XEP-029 | I8 | XEP-0223/0402 | `private.sld`/`bookmarks.sld`：私有数据与书签 PEP 同步 | T-PSUB-005 | TC-XEP-059 |
| T-XEP-030 | I9 | XEP-0357 Push | `push.sld`：`push-enable/disable`/`push-forward`、离线才推、节点失效清理 | T-WEB-018 | TC-E2E-088, TC-WEB-041, TC-XEP-060 |
| T-XEP-031 | I9 | RFC 7395 WS 帧 | `websocket.sld`：`ws-upgrade`/`ws-frame->bytes`/`ws-stream-bridge` | T-WEB-017 | TC-XEP-061..063 |
| T-XEP-032 | I5 | XEP-0220 Dialback 编解码 | `dialback.sld`：`db-key`/`db-verify`/`db-result` 元素编解码 | T-S2S-004 | TC-XEP-064 |
| T-XEP-033 | I5 | XEP-0288 Bidi 编解码 | `bidi.sld`：`bidi-request/accept` | T-S2S-008 | TC-XEP-065 |
| T-XEP-034 | I5 | XEP-0368 直连 TLS 声明 | `direct-tls.sld`：端口/SRV/feature 声明 | T-S2S-002 | TC-XEP-066 |
| T-XEP-035 | I4 | XEP-0479 合规清单 | `compliance.sld`：核心与 IM 配置 feature 集合、自检输出 | T-XEP-002 | TC-XEP-067 |
| T-XEP-036 | I4 | XEP-0388/0440/0386/0484 声明 | 现代认证相关 feature 声明与能力协商（实现随 I9） | T-XEP-035 | TC-XEP-068 |
| T-XEP-037 | I8 | XEP-0249/0421/0425 | `muc-invite.sld`/`muc-anon.sld`/`muc-moderation.sld` 编解码 | T-XEP-028 | TC-XEP-069 |

## AUTH — `pkgs/auth/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-AUTH-001 | I1 | 账户与口令验证 | `lib/auth/account.sld`：`create-account`/`account-by-username`/`verify-password`；Argon2id 哈希落 `account_credentials`；`lib/auth/argon2.sld` RFC 向量 | T-STOR-003, T-SCHEMA-001 | TC-AUTH-001..005, TC-E2E-011 |
| T-AUTH-002 | I1 | admin 命令 | `messages admin add-user/disable-user/change-password`；口令只在进程内、日志不落明文 | T-ROOT-006, T-AUTH-001 | TC-AUTH-006..008, TC-TEST-021 |
| T-AUTH-003 | I2 | 禁用/改密 | `disable-account`/`change-password` 与会话踢出、SCRAM 验证子失效 | T-AUTH-001, T-SESS-001 | TC-AUTH-009..010 |
| T-AUTH-004 | I2 | 认证节流 | `auth-throttle-check`：按账号+IP 失败次数窗口；未知用户耗时与错误口令相近 | T-AUTH-001 | TC-AUTH-011..013 |
| T-AUTH-005 | I2 | 账号种类与角色 | `lib/auth/roles.sld`：`grant-role`/`has-role?`；`human`/`bot` kind | T-AUTH-001 | TC-AUTH-014 |
| T-AUTH-006 | I2 | 带内注册 | `lib/auth/inband.sld`：`register-form`/`handle-register`，默认关闭 | T-AUTH-001 | TC-AUTH-015 |
| T-AUTH-007 | I2 | token 哈希 | `lib/auth/token.sld`：`issue-token`/`verify-token-hash`/`revoke-token`，只存哈希 | T-AUTH-001 | TC-AUTH-016..018 |
| T-AUTH-008 | I6 | Actor 密钥 | `lib/auth/actor-keys.sld`：生成 RSA/Ed25519 密钥对、私钥信封加密、`publicKey` 轮换 | T-ENC-002, T-SCHEMA-017 | TC-AUTH-019..021 |
| T-AUTH-009 | I9 | OAuth2 / PKCE | `lib/auth/oauth.sld`：`authorize`/`token-exchange`/`pkce-verify` | T-STOR-034 | TC-AUTH-022..026 |
| T-AUTH-010 | I2 | SCRAM 验证子 | `lib/auth/scram-store.sld`：`scram-verifier-store/load`/`derive-keys`；首次 SCRAM 登录惰性生成 | T-AUTH-001, T-SCHEMA-002 | TC-AUTH-027..030 |
| T-AUTH-011 | I2 | 认证框架统一 | `lib/auth/verify.sld`：机制→验证子分派、authzid 规范化、失败码统一 | T-AUTH-010, T-XMPP-013 | TC-AUTH-031..033 |
| T-AUTH-012 | I10 | 密钥轮换 | Actor 密钥与主密钥轮换流程、旧密钥验签兼容窗口 | T-AUTH-008, T-ENC-003 | TC-AUTH-034 |
| T-AUTH-013 | I10 | 口令策略 | 最小长度/禁用常见口令/改密历史 | T-AUTH-001 | TC-AUTH-035 |

## ENC — `pkgs/encryption/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-ENC-001 | I2 | 主密钥 | `lib/encryption/master-key.sld`：`load-master-key`（env 或 0600 文件）、`rotate-master-key!` | — | TC-ENC-001..003 |
| T-ENC-002 | I2 | 信封加密 | `lib/encryption/envelope.sld`：`seal`/`unseal` AEAD，篡改拒绝、轮换兼容 | T-ENC-001 | TC-ENC-004..007 |
| T-ENC-003 | I2 | TLS 策略 | `lib/encryption/tls-policy.sld`：`min-version`(TLS1.2)/`cipher-policy`/`reload-certs!` 证书热重载 | T-ROOT-008 | TC-ENC-008..011 |
| T-ENC-004 | I2 | 通道绑定 | `lib/encryption/channel-binding.sld`：`server-end-point`/`exporter` 与 SCRAM-PLUS `c=` 一致 | T-CONN-004 | TC-ENC-012..015 |
| T-ENC-005 | I5 | 证书身份 | `lib/encryption/identity.sld`：`verify-hostname` SAN 优先/CN 回退/通配符仅最左 label/过期 | T-ENC-003 | TC-ENC-016..020, TC-S-018, TC-X-027 |
| T-ENC-006 | I10 | OMEMO 服务侧 | `lib/encryption/omemo.sld`：`store-device-list`/`route-bundle`，服务端不解密 | T-PSUB-005 | TC-ENC-021..023 |
| T-ENC-007 | I10 | 密钥存储审计 | 私钥/主密钥从不明文落盘与日志的回归检查 | T-ENC-001 | TC-ENC-024 |

## SESS — `pkgs/session/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-SESS-001 | I1 | 会话注册表 | `lib/session/registry.sld`：`make-registry`/`register-session`/`unregister-session`/`sessions-for-bare`/`route-to-resource` | — | TC-E2E-005, TC-SESS-001..006 |
| T-SESS-002 | I1 | 有界出站队列 | `lib/session/outbound.sld`：`enqueue-outbound`/`queue-full?`/背压策略（ADR-0003） | T-SESS-001 | TC-SESS-007..010 |
| T-SESS-003 | I2 | 优先级与冲突 | `set-presence-priority`/资源冲突策略 `reject`/`override` | T-SESS-001 | TC-E2E-026, TC-SESS-011..014 |
| T-SESS-004 | I3 | SM 恢复态 | `lib/session/sm-state.sld`：`sm-state-get/put`、重放窗口、TTL | T-STOR-016 | TC-SESS-015..018 |
| T-SESS-005 | I4 | 分片锁与路由表 | 按 bare JID 分片的互斥保护、并发注册基准 | T-SESS-001 | TC-SESS-019..020 |
| T-SESS-006 | I10 | 多节点在线表 | 在线表带节点标识，PG NOTIFY 跨节点路由、SM 跨节点恢复 | T-STOR-035 | TC-E2E-096, TC-SESS-021..024 |
| T-SESS-007 | I3 | 会话清理 | 断线/超时/重复登录的资源回收与 presence unavailable | T-SESS-003 | TC-SESS-025 |

## CONN — `pkgs/connection/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-CONN-001 | I1 | 传输抽象 | `lib/connection/transport.sld`：`transport-read!/write!/close!` 接口 + 明文 TCP 实现；预留 TLS/WS 替换点（I2/I9 复用） | — | TC-CONN-001..003 |
| T-CONN-014 | I1 | 出站唤醒原语 | `lib/connection/wakeup.sld`：`make-wakeup`/`wakeup-attach!`/`wakeup-signal!`/`wakeup-close!`，基于 `(npl net)` 的 `make-poll-set`/`poll-set-add-waker!`/`make-waker`/`waker-set!`；所有者线程用一次 `poll-set-wait!` 同时等待"socket 可读 ∨ 出站队列非空"；**其它线程只允许 `wakeup-signal!`（内部 `waker-set!`）**，不得触碰解析器、TLS 会话与 socket（ADR-0003 单所有者）；I1 不做定时器与 would-block（留给 T-CONN-005） | T-CONN-001, T-SESS-002 | TC-CONN-052..054 |
| T-CONN-002 | I1 | c2s 监听器与 I/O 泵 | `lib/connection/c2s.sld`：`start-listener`/`accept-loop`/`handle-stream`/`io-pump`；每连接一个所有者虚拟线程独占解析器（ADR-0003）；`io-pump` 的等待点必须是 `T-CONN-014` 的 `poll-set-wait!`（socket 可读 ∨ 出站队列非空），**不得阻塞在 `transport-read!` 上**，否则空闲接收方收不到其它连接投递的 stanza | T-ROOT-001, T-CONN-001, T-CONN-014, T-XMPP-001, T-SESS-002 | TC-CONN-004..012, TC-E2E-002 |
| T-CONN-003 | I1 | 会话状态机 | `await-header→await-auth→await-bind→bound`；非认证阶段发 stanza 拒绝；`close-session` 排空队列 | T-XMPP-006, T-XMPP-007, T-XMPP-008 | TC-CONN-013..020, TC-CONN-055, TC-E2E-010, TC-E2E-015 |
| T-CONN-004 | I2 | STARTTLS 与异步 TLS | `do-starttls`：`<proceed/>` 后切 `(npl tls)` 异步会话、`tls-session-feed!/handshake!/read!/write!/drain!`，成功后 `reset-parser!`（IMPL §14） | T-CONN-002, T-ENC-003 | TC-CONN-021..029, TC-E2E-020 |
| T-CONN-005 | I2 | poll-set 事件循环完整 | 在 I1 `T-CONN-014` 最小集之上补齐三类事件：定时器（空闲/心跳）、`would-block` 等待可写（TLS 会话写出路径）、以及"无忙等"的 CPU 空闲断言；`make-poll-set`/`make-waker`/`poll-set-wait!` 的完整语义与关闭路径 | T-CONN-014, T-CONN-004 | TC-CONN-030..033 |
| T-CONN-006 | I2 | 背压与限额 | stanza 大小/速率、出站队列深度、would-block 等待可写、队列满策略 | T-SESS-002 | TC-CONN-034..037, TC-S-026 |
| T-CONN-007 | I2 | 阻塞卸载 | DBI/DNS/Argon2id/验签经 `virtual-thread-block!` 进 helper 池（上限 64） | T-CONN-005 | TC-CONN-038 |
| T-CONN-008 | I2 | 单连接 TLS spike | 先做单连接 spike 验证握手/收发/关闭，再上并发（PLAN §11.1） | T-CONN-004 | TC-CONN-039 |
| T-CONN-009 | I2 | 移除明文偏离 | 删除 `allow-plaintext` 明文分支，STARTTLS `<required/>` 强制，非 loopback 拒绝启动 | T-CONN-004 | TC-CONN-040, TC-E2E-019, TC-E2E-022 |
| T-CONN-010 | I4 | 连接数上限与慢连接 | 最大连接数、慢速攻击清理、空闲超时、`resource-constraint` | T-CONN-005 | TC-CONN-041..043, TC-S-027 |
| T-CONN-011 | I5 | s2s 监听器 | 5269 STARTTLS / 5270 直连 TLS 监听与入站流认证 | T-CONN-004, T-S2S-002 | TC-CONN-044..046, TC-E2E-045, TC-E2E-049, TC-X-028 |
| T-CONN-012 | I9 | WS 会话桥 | `ws-stream-bridge`：WS 与 TCP 共用会话状态，帧→XML 流互转 | T-CONN-001, T-WEB-017 | TC-CONN-047..050, TC-E2E-080..081, TC-WEB-035 |
| T-CONN-013 | I10 | 排空与零停机 | 停机/升级时停止 accept、排空出站、SM 状态落库 | T-ROOT-014 | TC-CONN-051 |

## MSG — `pkgs/messaging/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-MSG-001 | I1 | 本地在线路由 | `lib/messaging/router.sld`（I1 子集）：bare/full JID 在线投递、`from` 强制改写为发送者 full JID、`to` 重写、未知本地 JID `recipient-unavailable` | T-XMPP-004, T-SESS-002 | TC-E2E-006..008, TC-E2E-012, TC-MSG-001..010 |
| T-MSG-002 | I2 | 路由规则完备 | RFC 6121 §8：多资源最高优先级、无 `to` 服务端处理、跨域转 s2s 接口、IQ/presence 分支 | T-MSG-001, T-SESS-003 | TC-MSG-011..016 |
| T-MSG-003 | I3 | stanza 分发与权限 | `route-iq`/`route-presence` 的权限检查与错误回执 | T-MSG-002 | TC-MSG-017..019 |
| T-MSG-004 | I2 | 离线消息 | `lib/messaging/offline.sld`：`store-offline`/`fetch-offline`/`mark-delivered`/`expire-offline`，延迟戳、保留期 | T-STOR-008 | TC-E2E-023..024, TC-MSG-020..026 |
| T-MSG-005 | I2 | MAM + RSM | `lib/messaging/mam.sld`：`mam-query`/`mam-result-page`/`mam-finish`，权限、空结果 `complete='true'`、`queryid` 回显 | T-STOR-009, T-XEP-020, T-XEP-021 | TC-E2E-025, TC-MSG-027..035 |
| T-MSG-006 | I3 | Carbons | `lib/messaging/carbons.sld`：`wrap-sent/received`/`should-copy?`，防环 | T-SESS-001, T-XEP-023 | TC-MSG-036..040 |
| T-MSG-007 | I3 | 回执与聊天状态 | `receipts.sld`/`chatstate.sld` 的服务端转发与校验 | T-XEP-011, T-XEP-012 | TC-E2E-033, TC-MSG-041..043 |
| T-MSG-008 | I3 | 归档增强 | `correction`/`markers`/`ids`/`retraction`/`reactions`/`reply`/`eme` 的服务端处理与归档更新 | T-XEP-013..019, T-STOR-009 | TC-E2E-036, TC-MSG-044..052 |
| T-MSG-009 | I3 | 屏蔽过滤 | 投递前 `is-blocked?`，屏蔽后不投递 presence/message，取消后恢复 | T-PRES-006 | TC-MSG-053..055 |
| T-MSG-010 | I5 | 跨域路由 | `to` 为远端域 → 交给 s2s 域队列；入站域级校验 | T-S2S-006 | TC-MSG-056..058 |
| T-MSG-011 | I8 | MUC 扇出 | 房间消息扇出与历史归档 | T-MUC-002 | TC-E2E-077, TC-MSG-059..061, TC-X-052 |
| T-MSG-012 | I9 | 推送转发 | `lib/messaging/push.sld`：`push-forward`，离线才推、在线不推 | T-XEP-030 | TC-MSG-062 |
| T-MSG-013 | I10 | 归档保留策略 | MAM 保留期可配置、到期清理与审计 | T-STOR-009 | TC-MSG-063 |
| T-MSG-014 | I10 | 路由指标 | 投递延迟/失败/背压次数指标 | T-TELE-008 | TC-MSG-064 |

## PRES — `pkgs/presence/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-PRES-001 | I3 | roster | `lib/presence/roster.sld`：`get-roster`/`set-roster-item`/`roster-version`、IQ 编解码 | T-STOR-013 | TC-PRES-001..006 |
| T-PRES-002 | I3 | 订阅状态机 | `handle-subscription`：`none/to/from/both` × `subscribe/unsubscribe/subscribed/unsubscribed` 全矩阵、版本递增、推送 | T-PRES-001 | TC-E2E-030..031, TC-PRES-007..014 |
| T-PRES-003 | I3 | presence 广播 | `lib/presence/broadcast.sld`：`broadcast-presence`/`aggregate-presence`/`priority-of`、CSI 交互 | T-SESS-003 | TC-E2E-032, TC-PRES-015..020 |
| T-PRES-004 | I3 | presence probe | 探针与 `presence unavailable`、离线最后状态 | T-PRES-003 | TC-PRES-021 |
| T-PRES-005 | I3 | Disco 服务 | `lib/presence/disco.sld`：info/items/feature 集合、节点不存在 `item-not-found` | T-XEP-002 | TC-E2E-039, TC-PRES-022..024 |
| T-PRES-006 | I3 | 屏蔽 | `lib/presence/blocking.sld`：`block-add/remove`/`block-list`/`is-blocked?` + 推送 | T-XEP-009 | TC-PRES-025..027 |
| T-PRES-007 | I3 | Caps | `lib/presence/caps.sld`：`caps-ver`/`caps-cache`，hash 不匹配回退 disco#info | T-XEP-008 | TC-PRES-028..030 |
| T-PRES-008 | I3 | vCard / 头像 | `vcard.sld`/`avatar.sld`：字段白名单、过大拒绝、hash 一致 | T-XEP-010 | TC-PRES-031..034 |
| T-PRES-009 | I3 | Last Activity | `last-activity.sld`：在线 0、离线秒数、权限 | T-XEP-004 | TC-PRES-035 |
| T-PRES-010 | I5 | 跨域 presence | s2s presence 扇出与订阅跨域状态 | T-S2S-006 | TC-PRES-036 |
| T-PRES-011 | I7 | roster ↔ Follow 映射 | AP Follow/Accept 对同软件远端自动建 roster 订阅 | T-BRDG-004 | TC-PRES-037 |
| T-PRES-012 | I8 | PEP presence 过滤 | 只对 presence 可见联系人发 PEP 通知 | T-PSUB-005 | TC-PRES-038 |

## S2S — `pkgs/s2s/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-S2S-001 | I5 | SRV 解析 | `lib/s2s/resolver.sld`：`resolve-srv`/`srv-cache`，优先级/权重、无 SRV 回退 | T-DNS-005 | TC-E2E-040, TC-S2S-001..005, TC-X-023 |
| T-S2S-002 | I5 | 出站连接 | `lib/s2s/connect.sld`：`connect-domain`/`starttls-or-direct`/`connect-direct-tls` | T-CONN-004, T-ENC-005 | TC-S2S-006..010 |
| T-S2S-003 | I5 | 连接池 | `lib/s2s/pool.sld`：`pool-get/put` 复用、上限、失效剔除 | T-S2S-002 | TC-S2S-011..013 |
| T-S2S-004 | I5 | Dialback | `lib/s2s/dialback.sld`：`db-key`/`db-verify`/`db-result`、XEP-0220 流程与超时 | T-CONN-011 | TC-E2E-043, TC-S2S-014..017, TC-X-024 |
| T-S2S-005 | I5 | SASL EXTERNAL | 证书身份与域一致才通过；与 SCRAM 框架共用认证抽象 | T-ENC-005, T-AUTH-011 | TC-E2E-044, TC-S2S-018..020, TC-X-025 |
| T-S2S-006 | I5 | 域级队列 | 按目标域排队、顺序、退避重试、死信、防放大 | T-JOBS-007, T-STOR-024 | TC-E2E-041..042, TC-E2E-048, TC-S2S-021..025, TC-X-029 |
| T-S2S-007 | I5 | 入站认证 | 5269 入站流 `from`/`to` 域校验、拨号验证、不信任流头 | T-CONN-011 | TC-S2S-026..029 |
| T-S2S-008 | I5 | Bidi | `lib/s2s/bidi.sld`：`bidi-request/accept`（XEP-0288） | T-S2S-002 | TC-E2E-046, TC-S2S-030, TC-X-026 |
| T-S2S-009 | I5 | 域策略限流 | `domain_policies`/`domain_blocks` 生效、优先级 | T-STOR-024 | TC-E2E-047, TC-S2S-031..033 |
| T-S2S-010 | I10 | 多节点 s2s 池 | 池状态跨节点共享与故障转移 | T-SESS-006 | TC-S2S-034 |
