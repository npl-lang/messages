# 任务库 · 社交与联邦（AP / BLOG / FED / BRDG / PSUB / MUC / BOT）

> 图例与全局 DoD 见 `docs/tasks/README.md`；用例见 `docs/tests/03-social.md` 与 `docs/tests/04-e2e-scenarios.md`。
> 权威输入：`docs/PLAN.md` §3.2/§7.2、`docs/IMPLEMENTATION.md` §10/§18–§22、`docs/USER-JOURNEY.md` J5/J6/J7/J10/J11。

## AP — `pkgs/activity-pub/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-AP-001 | I6 | AS2 模型 | `lib/activity-pub/as2.sld`：`make-actor`/`make-note`/`activity?`/`validate-object`/`as2->json`/`json->as2`；`Person`/`Service`/`Note`/`Create`/`Follow`/`Accept`/`Reject`/`Undo`/`Update`/`Delete`/`Like`/`Announce`/`Block`/`Flag`/`Move` | — | TC-AP-001..008 |
| T-AP-002 | I6 | HTTP 签名 | `lib/activity-pub/signature.sld`：`sign-request`/`verify-request`/`build-digest`/`headers-string`，draft-cavage `(request-target) host date digest` + `Digest: SHA-256=...` | T-ENC-001 | TC-AP-009..014, TC-X-039 |
| T-AP-003 | I6 | WebFinger | `lib/activity-pub/webfinger.sld`：`webfinger-response`/`parse-resource`，RFC 7033 JRD `acct:` → `self` 链接 | T-AP-001 | TC-AP-015..017 |
| T-AP-004 | I6 | NodeInfo | `lib/activity-pub/nodeinfo.sld`：`nodeinfo-21`/`well-known-nodeinfo` | — | TC-AP-018..019, TC-E2E-052 |
| T-AP-005 | I6 | 集合 | `lib/activity-pub/collections.sld`：`ordered-collection`/`collection-page` 的 `first/next/last/prev/totalItems` | T-AP-001 | TC-AP-020..023 |
| T-AP-006 | I6 | JSON-LD | `lib/activity-pub/jsonld.sld`：`compact-context`/`expand-context`，AS2 + 安全上下文 | T-AP-001 | TC-AP-024..026 |
| T-AP-007 | I6 | JCS 规范化 | 用 `(npl json)` 的 `json-canonicalize`/`json->canonical-string` 做签名与去重前规范化 | T-AP-001 | TC-AP-027 |
| T-AP-008 | I6 | 对象 ID 与 URI | AP object/activity id 生成规则（本地 `https://domain/...`），与 `(npl uuid)` v7、UTC ms 对齐 | T-AP-001 | TC-AP-028 |
| T-AP-009 | I7 | RFC 9421 签名 | 可选升级：RFC 9421 与 Ed25519 签名支持，draft-cavage 过渡期双签 | T-AP-002 | TC-AP-029 |
| T-AP-010 | I6 | 签名向量夹具 | `tests/signature.scm` 与 `tests/fixtures/ap-*.json` 测试密钥与已知答案 | T-AP-002 | TC-AP-030 |

## BLOG — `pkgs/microblog/`（统一模型；XMPP/AP 只是两套投影）

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-BLOG-001 | I7 | 帖子 | `lib/microblog/posts.sld`：`create-post`/`edit-post`/`delete-post`/`visibility-filter`（公开/未列出/仅关注者/直接） | T-SCHEMA-023 | TC-BLOG-001..007, TC-E2E-068 |
| T-BLOG-002 | I7 | 时间线 | `lib/microblog/timeline.sld`：`home-timeline`/`local-timeline`/`federated-timeline` + 游标分页 | T-SCHEMA-029 | TC-BLOG-008..012 |
| T-BLOG-003 | I7 | 互动 | `lib/microblog/interactions.sld`：`reply`/`like`/`announce` 与去重 | T-SCHEMA-027, T-SCHEMA-028 | TC-BLOG-013..017 |
| T-BLOG-004 | I7 | 话题/提及/媒体 | `lib/microblog/tags.sld`：`#tag`/`@mention` 抽取、`post_media` 附件与 alt | T-SCHEMA-024..026 | TC-BLOG-018..021 |
| T-BLOG-005 | I7 | XEP-0277 往返 | `lib/microblog/xep0277.sld`：`atom-entry->post`/`post->atom-entry` 往返与 AP `Create(Note)` 投影一致；**I7 只交付模型往返**，`publish-to-pep` 的 PEP 发布路径在 I8 由 `T-PSUB-004` 接入 | T-XEP-025 | TC-BLOG-022..025 |
| T-BLOG-006 | I7 | 可见性到 to/cc | `visibility→to/cc`：`as:Public` 或 followers 集合，`inReplyTo`/`tag`/`attachment` | T-AP-001 | TC-BLOG-026..028 |
| T-BLOG-007 | I7 | 删除/编辑语义 | `Delete(Tombstone)`/`Update(Note)` 与本地归档一致 | T-AP-001 | TC-BLOG-029..030 |

## FED — `pkgs/federation/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-FED-001 | I6 | Actor 端点 | `lib/federation/actor.sld`：`GET /users/{name}` 内容协商、`publicKey`、`inbox`/`outbox`/`followers`/`following`/`featured` 链接 | T-AP-001, T-AUTH-008 | TC-E2E-051, TC-FED-001..005 |
| T-FED-002 | I6 | WebFinger 端点 | `lib/federation/webfinger-endpoint.sld`：`GET /.well-known/webfinger`、`/.well-known/nodeinfo`、`/nodeinfo/2.1` | T-AP-003, T-AP-004 | TC-E2E-050, TC-FED-006..008 |
| T-FED-003 | I6 | 入站验签流水线 | `lib/federation/inbox.sld` + `signature-verify.sld`：限流→取键→Date/Digest/签名→域一致性→按 id 去重→事务落库→入队副作用；验签通过前无副作用 | T-AP-002, T-WEB-002, T-STOR-026 | TC-E2E-053..056, TC-FED-009..016 |
| T-FED-004 | I6 | Outbox 生成 | `lib/federation/outbox.sld`：`Follow`/`Accept`/`Reject`/`Undo`/`Create`/`Update`/`Delete`/`Like`/`Announce` 活动生成与 `to`/`cc` | T-AP-001, T-STOR-027 | TC-FED-017..021, TC-X-032, TC-X-035..036 |
| T-FED-005 | I6 | 集合端点 | `followers`/`following`/`outbox`/`featured` 分页（first/next/last/prev） | T-AP-005 | TC-E2E-057, TC-FED-022..025, TC-X-038 |
| T-FED-006 | I6 | 远端缓存 | `lib/federation/remote-cache.sld`：Actor/对象缓存 TTL、失效回源、`/objects/{id}`、`/users/{name}/statuses/{id}` | T-WEB-003, T-STOR-025 | TC-E2E-058, TC-FED-026..029 |
| T-FED-007 | I6 | 共享 inbox | `POST /inbox` 与 `POST /users/{name}/inbox` 分发、共享 inbox 扇出 | T-FED-003 | TC-FED-030, TC-X-037 |
| T-FED-008 | I7 | 投递 | `lib/federation/delivery.sld`：按域聚合、同一目标顺序、不同目标并行、429 尊重 `Retry-After`、404/410 失效、永久 4xx 死信、5xx 退避 | T-JOBS-009 | TC-E2E-061, TC-E2E-064, TC-FED-031..040, TC-X-042 |
| T-FED-009 | I7 | 出站签名与 Digest | 出站请求签名、`Digest`、Date 头、`.well-known` 取键兼容 | T-AP-002, T-AUTH-008 | TC-FED-041..044, TC-X-040 |
| T-FED-010 | I7 | 去重与幂等 | `ap_activities.id` 唯一键去重、重复投递不重复副作用 | T-STOR-026 | TC-FED-045..047 |
| T-FED-011 | I7 | 内容净化 | `content`/`contentMap` 白名单 HTML 净化、媒体 magic bytes/大小 | T-WEB-007, T-WEB-015 | TC-FED-048..050 |
| T-FED-012 | I7 | 媒体代理 | `/media/{id}`、`/upload`、媒体代理与缓存 | T-WEB-016, T-STOR-006 | TC-FED-051..053, TC-X-041 |
| T-FED-013 | I7 | 审核 | `lib/federation/moderation.sld`：举报、域黑/白名单、审核状态、死信告警 | T-SCHEMA-032, T-STOR-024 | TC-FED-054..057 |
| T-FED-014 | I7 | 熔断 | 目标域连续失败熔断与恢复探测 | T-JOBS-011 | TC-FED-058 |
| T-FED-015 | I10 | 投递审计 | 每次投递的目标/结果/耗时留痕，不记录正文 | T-TELE-003 | TC-FED-059..060, TC-JOBS-029..030 |

## BRDG — 根 `lib/messages/bridge.sld`（IMPL §1.5 的 `bridge-translate TODO` 落地）

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-BRDG-001 | I7 | 规则表完备 | 11 条 `bridge-rules`（`IMPL §1.5`）逐项有状态与断言 | — | TC-BRDG-001..003 |
| T-BRDG-002 | I7 | 事件翻译 | `bridge-translate`：XMPP↔AP 事件翻译（发帖/回复/点赞/转发/撤回/编辑/媒体） | T-BLOG-001, T-FED-004 | TC-BRDG-004..010, TC-E2E-060, TC-X-033 |
| T-BRDG-003 | I7 | ID 映射 | `id_map` 双向唯一映射、缺失映射不产生重复对象 | T-STOR-030 | TC-BRDG-011..014 |
| T-BRDG-004 | I7 | Follow ↔ roster | 同软件远端 `Follow`/`Accept` → `subscription=both`；纯 AP 远端只作微博联系人；纯 XMPP 远端只维护 roster | T-PRES-002, T-FED-004 | TC-BRDG-015..019, TC-E2E-066..067 |
| T-BRDG-005 | I7 | 防回环 | 本地生成的 AP 活动不再触发本地 XMPP 消息；远端活动不回灌自身 outbox | T-BRDG-002 | TC-BRDG-020..022, TC-E2E-062, TC-X-045 |
| T-BRDG-006 | I7 | 失败补偿 | 翻译/投递失败的补偿动作与幂等重放 | T-JOBS-011 | TC-BRDG-023..024 |
| T-BRDG-007 | I10 | 桥接指标 | 翻译成功/失败/回环拦截计数 | T-TELE-008 | TC-BRDG-025 |

## PSUB — `pkgs/pubsub/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-PSUB-001 | I8 | 节点 | `lib/pubsub/nodes.sld`：`node-create/delete`/`node-config`/`affiliations`；5 种访问模型 | T-SCHEMA-033..037 | TC-E2E-073, TC-PSUB-001..007 |
| T-PSUB-002 | I8 | 订阅 | `lib/pubsub/subscriptions.sld`：`subscribe/unsubscribe`、确认回执、订阅选项 | T-SCHEMA-035 | TC-PSUB-008..011 |
| T-PSUB-003 | I8 | 条目 | `lib/pubsub/items.sld`：`publish`/`items-query`、`notify-fanout`、RSM | T-SCHEMA-036 | TC-E2E-074, TC-PSUB-012..017 |
| T-PSUB-004 | I8 | PEP | `lib/pubsub/pep.sld`：`pep-auto-create`/`pep-presence-filter` | T-PRES-012 | TC-E2E-075, TC-PSUB-018..022, TC-X-050 |
| T-PSUB-005 | I8 | 私有数据 | `lib/pubsub/private.sld`：XEP-0223 按账号隔离 | T-SCHEMA-033 | TC-PSUB-023..025 |
| T-PSUB-006 | I8 | 书签 | `lib/pubsub/bookmarks.sld`：XEP-0402 PEP 同步 | T-SCHEMA-043 | TC-PSUB-026..028 |
| T-PSUB-007 | I8 | 权限矩阵 | 访问模型 × 归属（owner/publisher/member/outcast/none）发布/订阅权限 | T-PSUB-001 | TC-E2E-078, TC-PSUB-029..032, TC-X-055 |
| T-PSUB-008 | I8 | 通知扇出 | 仅订阅者且 presence 可见者收到，去重与顺序 | T-PSUB-003 | TC-PSUB-033..035 |

## MUC — `pkgs/muc/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-MUC-001 | I8 | 房间 | `lib/muc/rooms.sld`：`room-create/configure/destroy`、密码房间、disco#items | T-SCHEMA-038..040 | TC-E2E-070, TC-MUC-001..006 |
| T-MUC-002 | I8 | 占位符 | `lib/muc/occupants.sld`：`occupant-join/leave`、占位符 JID、昵称冲突、历史回放 | T-SCHEMA-041 | TC-E2E-071, TC-MUC-007..012 |
| T-MUC-003 | I8 | 角色/归属 | `lib/muc/affiliations.sld`：4 角色 × 5 归属迁移表、kick/ban、visitor 禁言 | T-SCHEMA-039 | TC-E2E-072, TC-MUC-013..020, TC-X-051 |
| T-MUC-004 | I8 | 历史 | `lib/muc/history.sld`：`history-replay` 条数限制、MUC-MAM 权限 | T-MSG-005 | TC-MUC-021..025 |
| T-MUC-005 | I8 | 邀请 | `lib/muc/invite.sld`：XEP-0249 直接/中介邀请、送达 | T-SCHEMA-042 | TC-MUC-026..028 |
| T-MUC-006 | I8 | 匿名占位符 | `lib/muc/anon.sld`：XEP-0421 匿名占位符与真 JID 隔离 | T-MUC-002 | TC-MUC-029..031 |
| T-MUC-007 | I8 | 审核删除 | `lib/muc/moderation.sld`：XEP-0425 仅 moderator 可删、附原因与 tombstone | T-MUC-003 | TC-E2E-076, TC-MUC-032..035 |
| T-MUC-008 | I8 | 状态清理 | 离开/销毁房间后占位符、历史、订阅清理 | T-MUC-002 | TC-E2E-079, TC-MUC-036..037 |
| T-MUC-009 | I10 | 房间配额 | 房间数/成员数上限与 `resource-constraint` | T-MUC-001 | TC-MUC-038..040 |

## BOT — `pkgs/bot/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-BOT-001 | I9 | 事件订阅 | `lib/bot/events.sld`：消息/MUC/PubSub/AP 提及事件订阅与投递 | T-ROOT-003, T-MSG-001 | TC-BOT-001..004, TC-E2E-085 |
| T-BOT-002 | I9 | 受限动作 | `lib/bot/actions.sld`：发消息/发帖/回复/点赞/关注，权限校验与越权拒绝 | T-AUTH-005, T-MSG-001 | TC-BOT-005..010, TC-E2E-086 |
| T-BOT-003 | I9 | 组件网关 | `lib/bot/component.sld`：XEP-0114 握手、命名空间隔离 | T-CONN-002 | TC-BOT-011..014, TC-E2E-087, TC-X-058 |
| T-BOT-004 | I9 | 速率限制 | bot 动作速率与配额，超限拒绝 | T-WEB-002 | TC-BOT-015..017 |
| T-BOT-005 | I9 | 示例 bot | `examples/echo-bot.scm`：收消息→回消息的最小可运行示例 | T-BOT-001, T-BOT-002 | TC-BOT-018 |
| T-BOT-006 | I10 | 审计与隔离 | bot 动作全量审计、组件与用户命名空间隔离回归 | T-TELE-003 | TC-BOT-019..020 |
