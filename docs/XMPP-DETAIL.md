# XMPP 完整规格清单（穷尽版）

> 本文是 `docs/PLAN.md` §7.1 与 XMPP 相关桥接部分的逐项展开。
> 每条包含：规范编号、命名空间、行为、XML 样例、数据落库、函数、测试用例与期望值。
> 状态：`TODO`=未实现；`BUILT`=已编译未端到端验证；`TESTED`=单测通过。
> 完成判定见本文 §12。任何条目缺少用例或期望值即为不合格。
> 每条规范的编号化任务见 `docs/tasks/02-xmpp.md`，对应 `TC-XMPP-*` / `TC-XEP-*` 用例见 `docs/tests/02-xmpp.md`，迭代归属见 `docs/EXECUTION-PLAN.md` §5/§6。

---

## 0. 术语与通用约定

- stanza 三种：`<message/>`、`<iq/>`、`<presence/>`，均属 `jabber:client`（c2s）/ `jabber:server`（s2s）。
- 流命名空间：`http://etherx.jabber.org/streams`。
-  stanza ID 用 `(npl uuid)` v7 文本；时间戳 UTC epoch 毫秒整数；布尔落库 `0/1`。
- 所有 XML 输出必须转义 `& < > " '`，属性顺序确定，便于 golden 对比。
- 解析器禁止：DTD、DOCTYPE、ENTITY、注释、PI； stanza 上限默认 64 KiB（可配），深度上限 32，属性上限 64。
- 错误 stanza 类型取值：`cancel`、`continue`、`modify`、`auth`。

---

## 1. RFC 6120 XMPP Core

### 1.1 流生命周期
文件：`pkgs/xmpp/lib/xmpp/xmlstream.sld`、`pkgs/connection/lib/connection/c2s.sld`

函数：
- `make-stream-parser limits` → parser。limits：`max-stanza-bytes`、`max-depth`、`max-attrs`、`max-namespace-depth`。
- `feed! parser bv` → 新 stanza 列表。
- `next-stanza parser` → SXML 结构。
- `stream-open attrs` → 校验 `to`/`from`/`version='1.0'`；错误码 `host-unknown`、`invalid-from`、`bad-format`。
- `stream-close` → 发送 `</stream:stream>`，排空队列后关闭。
- `reset-parser! parser` → STARTTLS 成功后重置，保留流 ID。

XML 样例：
```xml
<?xml version='1.0'?>
<stream:stream to='example.org' version='1.0' xmlns='jabber:client'
               xmlns:stream='http://etherx.jabber.org/streams'>
```

用例：
| 用例 | 输入 | 期望 |
| --- | --- | --- |
| `stream-open-valid` | 上例 | 返回本地 domain 与 stream id |
| `stream-open-no-version` | 缺 `version` | 流错误 `bad-format` |
| `stream-open-wrong-to` | `to=other.org` | 流错误 `host-unknown` |
| `stream-open-bad-ns` | `xmlns='wrong'` | 流错误 `invalid-namespace` |
| `feed-split` | 逐字节喂入合法 stanza | 与整块喂入结果相等 |
| `feed-dtd` | `<!DOCTYPE x>` | 抛 `dtd-forbidden` |
| `feed-comment` | `<!-- x -->` | 抛 `comment-forbidden` |
| `feed-deep` | 深度 33 | 抛 `depth-limit` |
| `feed-oversize` | 65 KiB stanza | 抛 `stanza-too-large` |
| `feed-bad-utf8` | `0xFF` | 抛 `invalid-utf8` |

### 1.2 STARTTLS
文件：`pkgs/connection/lib/connection/c2s.sld`

函数：
- `advertise-starttls features` → `<starttls xmlns='urn:ietf:params:xml:ns:xmpp-tls'/>`（含 `<required/>`）。
- `handle-starttls session` → 回 `<proceed/>`，切换 `(npl tls)` 异步会话，成功后 `reset-parser!`。
- `starttls-failure condition` → `<failure><bad-certificate/></failure>`。

XML 样例：
```xml
<starttls xmlns='urn:ietf:params:xml:ns:xmpp-tls'/>
<proceed xmlns='urn:ietf:params:xml:ns:xmpp-tls'/>
```

用例：`starttls-required-advertised`、`starttls-proceed-then-handshake`、`starttls-handshake-fail-close`、`starttls-after-bind-rejected`（流错误 `bad-request`）、证书过期拒绝、SNI 选择证书。

### 1.3 SASL
文件：`pkgs/xmpp/lib/xmpp/sasl.sld`、`scram.sld`

机制优先级：`SCRAM-SHA-256-PLUS > SCRAM-SHA-1-PLUS > SCRAM-SHA-256 > SCRAM-SHA-1 > EXTERNAL > PLAIN`。

函数：
- `advertise-sasl ctx` → `<mechanisms>` 列表。
- `sasl-select offered` → 选择机制。
- `sasl-step session data` → 返回 `(values continue? response)`。
- `scram-client-first user nonce gs2` / `scram-server-first stored nonce salt iters gs2` / `scram-client-final ...` / `scram-server-final ...`。
- `scram-username-escape` / `scram-username-unescape`（`=2C`、`=3D`）。
- `channel-binding tls-session` → `tls-server-end-point` 或 `tls-exporter`。
- `verify-stored-key stored auth-message proof`。
- `plain-allowed? ctx` → 仅 TLS 且配置开启。

XML 样例：
```xml
<auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='SCRAM-SHA-256'>biwsbj11c2VyLHI9bm9uY2U=</auth>
<challenge xmlns='urn:ietf:params:xml:ns:xmpp-sasl'>cj1ub25jZVNlcnZlcixzPVNhbHQsaT00MDk2</challenge>
<response xmlns='urn:ietf:params:xml:ns:xmpp-sasl'>Yz1iaXdzLHI9bm9uY2U=...</response>
<success xmlns='urn:ietf:params:xml:ns:xmpp-sasl'/>
```

用例：
- RFC 5802 向量：user=`user`、pass=`pencil`、nonce=`fyko+d2lbbFgONRv9qkxdawL`、salt=`QSXCR+Q6sek8bf92`、i=4096 → ServerKey/ClientProof 与规范一致。
- `-PLUS` 的 `c=base64("n,,ssl-server-end-point=<base64(cert hash)>")`。
- 未知用户名返回 `invalid-authzid`，耗时与口令错误相近。
- 重放 nonce / 错误 proof 拒绝。
- PLAIN 在非 TLS 连接上返回 `encryption-required` / 不广播。
- EXTERNAL 仅用于 s2s 证书身份。

### 1.4 资源绑定
文件：`pkgs/xmpp/lib/xmpp/bind.sld`

函数：`bind-request resource`、`bind-result full-jid`、`bind-error conflict|bad-request`、`choose-resource policy`。

XML：
```xml
<iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>
<iq type='result' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'><jid>user@example.org/res</jid></bind></iq>
```

用例：客户端给 resource / 不给（服务端生成 UUID）、冲突策略 `reject`（`conflict` 错误）与 `override`、绑定后 full JID 写入 session。

### 1.5 stanza 路由（RFC 6121 §8）
文件：`pkgs/messaging/lib/messaging/router.sld`

函数：
- `route-message ctx stanza` → 按 RFC 6121 规则：
  1. `to` 为本地 bare JID：找资源；有在线资源按优先级最高投递；无在线写离线表 + MAM。
  2. `to` 为本地 full JID：仅投该资源；不存在 → 离线或错误 `item-not-found`。
  3. `to` 为远端域：转 `s2s`。
  4. 无 `to`：服务端代为处理（如 IQ）。
- `route-presence ctx stanza`、`route-iq ctx stanza`。
- `priority-of stanza`。

用例：三资源优先级 `[highest, 0, -1]` 只投最高；全离线写离线与 MAM；full JID 不存在返回 `item-not-found`；跨域转 s2s；`no-copy` 不被 Carbons 复制。

### 1.6 错误码全表
文件：`pkgs/xmpp/lib/xmpp/errors.sld`

stanza 错误条件与类型（RFC 6120 §8.3）：
| 条件 | 类型 |
| --- | --- |
| `bad-request` | modify |
| `conflict` | cancel |
| `feature-not-implemented` | cancel |
| `forbidden` | auth |
| `gone` | cancel |
| `internal-server-error` | cancel |
| `item-not-found` | cancel |
| `jid-malformed` | modify |
| `not-acceptable` | modify |
| `not-allowed` | cancel |
| `not-authorized` | auth |
| `payment-required` | auth |
| `recipient-unavailable` | wait |
| `redirect` | modify |
| `registration-required` | auth |
| `remote-server-not-found` | cancel |
| `remote-server-timeout` | wait |
| `resource-constraint` | wait |
| `service-unavailable` | cancel |
| `subscription-required` | auth |
| `undefined-condition` | cancel |
| `unexpected-request` | wait |

流错误条件（RFC 6120 §4.9）：`bad-format`、`bad-namespace-prefix`、`conflict`、`connection-timeout`、`host-gone`、`host-unknown`、`improper-stream-header`、`invalid-from`、`invalid-namespace`、`invalid-xml`、`not-authorized`、`policy-violation`、`remote-connection-failed`、`reset`、`resource-constraint`、`restricted-xml`、`see-other-host`、`system-shutdown`、`undefined-condition`、`unsupported-encoding`、`unsupported-feature`、`unsupported-stanza-type`、`unsupported-version`。

函数：`stanza-error original condition type [text]`、`stream-error condition [text]`、`condition->http-like code`。

用例：上表逐条构造并解析往返；未知条件映射 `undefined-condition`；错误 stanza 保留原 `id`/`from`/`to`。

---

## 2. RFC 7622 JID / PRECIS

文件：`pkgs/xmpp/lib/xmpp/jid.sld`

| 部分 | profile | 规则 |
| --- | --- | --- |
| localpart | `UsernameCaseMapped` | 大小写映射、宽度映射、禁止空格类字符 |
| domain | IDNA2008 UTS#46 非过渡 | `xn--`，label ≤63，domain ≤253 |
| resourcepart | `OpaqueString` | 保留大小写，空格映射为空格（非折叠） |

函数：`string->jid`、`jid->string`、`jid-bare`、`jid-full`、`jid-domain`、`jid-localpart`、`jid-resource`、`jid=?`、`valid-jid?`、`valid-domain?`、`precis-prepare profile s`、`idna-to-ascii domain`。

用例：
| 输入 | 期望 |
| --- | --- |
| `User@Example.COM/Resource` | `user@example.com/Resource` |
| `user@example.com/romeo` vs `user@example.com/Romeo` | 不相等 |
| `straße.de` | `xn--strae-oqa.de` |
| Cyrillic `а` vs Latin `a` | 不同 JID（同形不合并） |
| localpart 含空格 | 拒绝 |
| domain 空 label（`a..b`） | 拒绝 |
| 256 字节域名 | 拒绝 |
| resource 含 `&` | 正确转义为 `&amp;` |

---

## 3. RFC 7590 / RFC 6125 TLS 策略

文件：`pkgs/connection/lib/connection/c2s.sld`、`pkgs/s2s/lib/s2s/identity.sld`、`pkgs/encryption/lib/encryption/tls-policy.sld`

函数：`c2s-require-tls? ctx`、`s2s-require-tls? ctx`、`verify-hostname cert domain`（SAN dNSName 优先，CN 回退，通配符仅最左 label）、`min-tls-version ctx`、`reload-certificates! cfg`。

用例：c2s 未 STARTTLS 前禁止 SASL（返回流错误 `policy-violation`）；s2s 证书 CN/SAN 匹配、通配符 `*.example.org` 匹配子域但不匹配 `a.b.example.org`、过期证书拒绝、证书热重载后新连接生效。

---

## 4. XEP 逐项规格

> 每个 XEP 子库位于 `pkgs/xmpp/lib/xmpp/xep/<name>.sld`，统一导出
> `encode-<name>`、`decode-<name>`、`feature-ns`、`disco-features`。
> 下表逐项给出命名空间、XML、行为、库、用例。

### 4.1 XEP-0199 Ping
- NS：`urn:xmpp:ping`
- XML：`<iq type='get' id='p1' from='a@b' to='c@d'><ping xmlns='urn:xmpp:ping'/></iq>` → `<iq type='result' id='p1'/>`
- 函数：`encode-ping to id`、`decode-ping stanza`、`handle-ping ctx stanza`
- 用例：合法 ping 返回 result；`type=set` 的 ping 返回 `bad-request`；无 `to` 视为服务器 ping。

### 4.2 XEP-0030 Service Discovery
- NS：`http://jabber.org/protocol/disco#info`、`#items`
- XML：`<iq type='get' id='d1'><query xmlns='http://jabber.org/protocol/disco#info'/></iq>` → `<identity category='server' type='im'/>` + `<feature var='...'/>`
- 函数：`encode-disco-info node`、`decode-disco-info`、`disco-info-for ctx node`、`encode-disco-items node`、`disco-items-page`（分页）。
- 用例：服务器 info 含 RFC 6120 必需 feature；节点不存在返回 `item-not-found`；items 分页 `max`/`after`。

### 4.3 XEP-0198 Stream Management
- NS：`urn:xmpp:sm:3`
- XML：`<enable xmlns='urn:xmpp:sm:3'/>` → `<enabled xmlns='urn:xmpp:sm:3' id='...' resume='true'/>`；`<r xmlns='urn:xmpp:sm:3'/>` ↔ `<a h='12' xmlns='urn:xmpp:sm:3'/>`
- 函数：`sm-enable`、`sm-enabled`、`sm-handle`、`sm-ack h`、`sm-request`、`sm-resume`、`sm-failed`。
- 状态：`accepted → running → resume → resumed | failed`。
- 用例：序号递增、ack 确认已处理、重放窗口内重复 stanza 去重、`h` 非法返回 `unexpected-request`、resume 超过 TTL 返回 `sm-failed`。

### 4.4 XEP-0160 / 0203 离线消息
- NS：`urn:xmpp:offline`、`jabber:x:delay`
- 表：`offline_messages(id, owner, sender, stanza, created_at)`
- 函数：`store-offline`、`fetch-offline`、`mark-delivered`、`expire-offline`。
- 用例：离线写入、上线后按序投递、延迟戳 `<delay stamp='...'/>`、超过保留期删除。

### 4.5 XEP-0280 Carbons
- NS：`urn:xmpp:carbons:2`
- XML：`<enable xmlns='urn:xmpp:carbons:2'/>`；`<message><sent xmlns='urn:xmpp:carbons:2'><message .../></sent></message>`
- 函数：`carbons-enable`、`carbons-disable`、`wrap-sent`、`wrap-received`、`should-copy?`（`no-copy` 与私聊规则）。
- 用例：开启后另一资源收到副本；带 `<no-copy/>` 不复制；Carbons 副本不再触发 Carbons（防环）。

### 4.6 XEP-0313 MAM
- NS：`urn:xmpp:mam:2`
- XML：`<iq type='set' id='m1'><query xmlns='urn:xmpp:mam:2' queryid='q1'><x xmlns='jabber:x:data' type='submit'>...</x></query></iq>`
- 表：`archive_messages(id, owner, peer, direction, ts, stanza, stanza_id, source)`
- 函数：`mam-query`、`mam-result-page`、`mam-finish`、`rsm-apply`。
- 用例：按时间/对端过滤、`queryid` 回显、RSM `before`/`last`/`max`、权限（仅本人/房间成员）、空结果 `<fin complete='true'/>`。

### 4.7 XEP-0059 RSM
- NS：`http://jabber.org/protocol/rsm`
- 函数：`rsm-parse set`、`rsm-apply set rows`、`rsm-result first last count`。
- 用例：`max` 截断、`before`/`after` 定位、`index` 返回、`first`/`last` 元素。

### 4.8 XEP-0352 Client State Indication
- NS：`urn:xmpp:csi:0`
- XML：`<active xmlns='urn:xmpp:csi:0'/>`、`<inactive xmlns='urn:xmpp:csi:0'/>`
- 函数：`csi-active`、`csi-inactive`、`csi-state session`。
- 用例：inactive 时压制非关键 presence，关键消息仍投递。

### 4.9 XEP-0054 vCard-temp
- NS：`vcard-temp`
- XML：`<iq type='get'><vCard xmlns='vcard-temp'><FN>...</FN></vCard></iq>`
- 函数：`vcard-get`、`vcard-set`、`vcard->avatar-hash`。
- 用例：读取/更新、字段白名单、过大 vCard 拒绝、头像 hash 与 XEP-0084 一致。

### 4.10 XEP-0012 Last Activity
- NS：`jabber:iq:last`
- 函数：`last-activity-for jid`、`handle-last-activity`。
- 用例：在线返回 0、离线返回秒数、无权限返回 `forbidden`。

### 4.11 XEP-0202 Entity Time
- NS：`urn:xmpp:time`
- 函数：`entity-time-response` → `<tzo>+00:00</tzo><utc>2026-12-18T...Z</utc>`。
- 用例：UTC 格式正确、精度毫秒。

### 4.12 XEP-0092 Software Version
- NS：`jabber:iq:version`
- 函数：`version-response name version os`。
- 用例：返回产品名与版本、可选字段省略。

### 4.13 XEP-0077 带内注册
- NS：`jabber:iq:register`
- 函数：`register-form`、`handle-register`（默认关闭）、`register-error`。
- 用例：关闭时返回 `service-unavailable`；开启后字段校验、重复用户名 `conflict`。

### 4.14 XEP-0115 Entity Caps
- NS：`http://jabber.org/protocol/caps`
- XML：`<c xmlns='http://jabber.org/protocol/caps' hash='sha-1' node='https://x.org' ver='...'/>`
- 函数：`caps-ver features` = base64(SHA-1(拼接排序后的 feature 字符串))、`caps-parse`、`caps-cache-get/put`。
- 用例：ver 计算与规范示例一致、缓存命中、hash 不匹配回退 disco#info。

### 4.15 XEP-0191 Blocking Command
- NS：`urn:xmpp:blocking`
- XML：`<iq type='set'><block xmlns='urn:xmpp:blocking'><item jid='x@y'/></block></iq>`
- 表：`blocks(owner, jid, created_at)`
- 函数：`block-add/remove`、`block-list`、`is-blocked?`。
- 用例：屏蔽后不收 presence/message、取消后恢复、屏蔽列表推送。

### 4.16 XEP-0084 / 0292 / 0153 头像
- NS：`urn:xmpp:avatars`、`vcard-temp`
- 函数：`avatar-metadata`、`avatar-data-get`、`avatar-hash`。
- 用例：元数据 PEP 通知、按 id 取图、hash 不匹配返回 `item-not-found`。

### 4.17 XEP-0184 回执
- NS：`urn:xmpp:receipts`
- 函数：`receipt-request`、`receipt-response`。
- 用例：带 `<request/>` 的消息收到 `<received id=.../>`；`no-copy` 消息的回执不复制。

### 4.18 XEP-0085 聊天状态
- NS：`http://jabber.org/protocol/chatstates`
- 函数：`chatstate-parse`、`chatstate-validate`（`active/composing/paused/inactive/gone`）。
- 用例：非法状态值拒绝、会话隔离。

### 4.19 XEP-0308 消息更正
- NS：`urn:xmpp:message-correct:0`
- 函数：`correction-validate replace-id`、`apply-correction archive`。
- 用例：`replace` 指向存在的 stanza、跨用户更正拒绝、归档保留原文与更正记录。

### 4.20 XEP-0333 消息标记
- NS：`urn:xmpp:chat-markers:0`
- 函数：`marker-parse`、`marker-validate`（`markable/acknowledged/received/displayed`）。
- 用例：标记只能引用收到的消息、重复标记幂等。

### 4.21 XEP-0359 稳定 ID
- NS：`urn:xmpp:sid:0`
- 函数：`origin-id new`、`stanza-id scope id`、`sid-for stanza`。
- 用例：服务端生成 stanza-id、客户端 origin-id 保留、MAM 结果携带 stanza-id。

### 4.22 XEP-0424 消息撤回
- NS：`urn:xmpp:retract:0`
- 函数：`retract-message id`、`apply-retraction`。
- 用例：只能撤回自己的消息、撤回后 MAM 返回 tombstone 或删除（可配）、超时拒绝。

### 4.23 XEP-0444 表情回应
- NS：`urn:xmpp:reactions:0`
- 函数：`reactions-parse`、`reactions-toggle`。
- 用例：同一用户对同一消息只能一次、emoji 白名单/长度限制、计数正确。

### 4.24 XEP-0461 回复
- NS：`urn:xmpp:reply:0`
- 函数：`reply-to original`、`validate-reply`。
- 用例：`to`/`id` 必须指向有效消息、回复链不循环。

### 4.25 XEP-0380 显式加密标记
- NS：`urn:xmpp:eme:0`
- 函数：`encryption-marker? stanza`、`strip-for-search`。
- 用例：带标记的密文正文不进入搜索索引、服务端不解密。

### 4.26 XEP-0363 HTTP File Upload
- NS：`urn:xmpp:http:upload:0`
- XML：`<request xmlns='urn:xmpp:http:upload:0' filename='a.png' size='123' content-type='image/png'/>` → `<slot><put url='...'/><get url='...'/></slot>`
- 函数：`issue-slot ctx req`、`validate-upload req`、`slot-expires`。
- 用例：大小超限拒绝、类型白名单、槽位一次性、过期槽位 404、配额扣减。

### 4.27 XEP-0277 Microblogging
- NS：`urn:xmpp:microblog:0`
- 函数：`atom-entry->post`、`post->atom-entry`、`publish-to-pep`。
- 用例：XEP-0277 示例 Atom 条目往返、可见性映射到 PEP 访问模型、与 AP `Create(Note)` 投影一致。

### 4.28 XEP-0060 PubSub / XEP-0163 PEP
- NS：`http://jabber.org/protocol/pubsub`
- 表：`pubsub_nodes`、`pubsub_affiliations`、`pubsub_subscriptions`、`pubsub_items`、`pubsub_node_config`。
- 函数：`node-create/delete`、`publish`、`subscribe/unsubscribe`、`affiliation-set`、`notify-fanout`、`pep-auto-create`、`pep-presence-filter`。
- 访问模型：`open`、`whitelist`、`presence`、`publishers`、`owners`。
- 用例：节点创建权限、订阅确认、条目持久化与 RSM、PEP 仅对订阅者且 presence 可见者通知、发布选项正确。

### 4.29 XEP-0045 MUC
- NS：`http://jabber.org/protocol/muc`
- 表：`muc_rooms`、`muc_affiliations`、`muc_room_config`、`muc_history`、`muc_invites`。
- 函数：`room-create/configure/destroy`、`occupant-join/leave`、`kick/ban`、`role-affiliation-transition`、`history-replay`、`invite-send`。
- 角色：`moderator/participant/visitor/none`；归属：`owner/admin/member/outcast/none`。
- 用例：加入需密码房间、被封禁重入拒绝、角色提升/降级、历史条数限制、MUC-MAM 查询、匿名占位符 XEP-0421、XEP-0425 审核删除。

### 4.30 XEP-0223 / 0402 私有数据与书签
- NS：`jabber:iq:private`、`storage:bookmarks`
- 函数：`private-get/set`、`bookmarks-get/set`。
- 用例：私有数据按账号隔离、书签 XEP-0402 PEP 同步。

### 4.31 XEP-0357 Push Notifications
- NS：`urn:xmpp:push:0`
- 函数：`push-enable/disable`、`push-forward`。
- 用例：离线时推送到已注册节点、在线时不推送、节点失效清理。

### 4.32 RFC 7395 WebSocket
- 路径：`/xmpp-websocket`
- 函数：`ws-upgrade`、`ws-frame->bytes`、`ws-stream-bridge`。
- 用例：浏览器客户端经 WS 登录、收发消息、WS 与 TCP 会话状态一致、ping/pong 保活。

### 4.33 XEP-0388/0440/0386/0484 现代认证
- NS：`urn:xmpp:sasl:0`、`urn:xmpp:bind:0`
- 函数：`sasl2-mechanisms`、`cb-type-capability`、`bind2-request`、`fast-handshake`。
- 用例：SASL2 机制列表、通道绑定能力声明、Bind2 多资源、FAST token 重用。

---

## 5. S2S 逐项规格

| 协议 | 命名空间/端口 | 函数 | 用例 |
| --- | --- | --- | --- |
| SRV | `_xmpp-server._tcp` / `_xmpps-server._tcp` 5269/5270 | `resolve-srv`、`srv-cache` | 优先级/权重排序、缓存过期、无 SRV 回退 |
| Dialback XEP-0220 | `jabber:server:dialback` | `db-key`、`db-verify`、`db-result` | 合法/非法 key、验证超时 |
| SASL EXTERNAL | `urn:ietf:params:xml:ns:xmpp-sasl` | `sasl-external` | 证书身份与域一致 |
| 直连 TLS XEP-0368 | `_xmpps-server._tcp` | `connect-direct-tls` | 握手、证书校验 |
| Bidi XEP-0288 | `urn:xmpp:bidi` | `bidi-request/accept` | 双向流建立 |
| 证书身份 RFC 6125/9525 | — | `verify-hostname` | CN/SAN/通配符/过期 |

---

## 6. 数据表（XMPP 域）

| 表 | 列 | 用途 |
| --- | --- | --- |
| `accounts` | id, domain, username, kind, status, created_at, updated_at | 账号 |
| `account_credentials` | account_id, argon2_hash, created_at | 非 SCRAM 口令 |
| `scram_credentials` | account_id, mechanism, salt, iterations, stored_key, server_key | SCRAM 验证子 |
| `roster_items` | owner, jid, subscription, ask, groups, version | 花名册 |
| `roster_versions` | owner, version | 版本 |
| `offline_messages` | id, owner, sender, stanza, created_at | 离线 |
| `archive_messages` | id, owner, peer, direction, ts, stanza, stanza_id, source | MAM |
| `sm_states` | id, h, node, expires_at | SM 恢复 |
| `blocks` | owner, jid, created_at | 屏蔽 |
| `pubsub_*` | 见 §4.28 | PubSub |
| `muc_*` | 见 §4.29 | MUC |
| `uploads` | id, owner, type, size, sha256, blob_key, status | 上传 |

---

## 7. 测试夹具文件

| 文件 | 内容 |
| --- | --- |
| `tests/fixtures/stream-valid.xml` | 合法流头 |
| `tests/fixtures/stream-bad-dtd.xml` | 禁 DTD |
| `tests/fixtures/stanza-message.xml` | 完整 message |
| `tests/fixtures/scram-rfc5802.txt` | RFC 5802 向量 |
| `tests/fixtures/scram-rfc7677.txt` | SHA-256 向量 |
| `tests/fixtures/jid-rfc7622.txt` | JID 向量 |
| `tests/fixtures/disco-info.xml` | disco 示例 |
| `tests/fixtures/mam-result.xml` | MAM 示例 |
| `tests/fixtures/muc-presence.xml` | MUC 示例 |
| `tests/fixtures/xep-*.xml` | 每个 XEP 至少一个规范样例 |

---

## 8. 互通测试脚本

| 脚本 | 对端 | 断言 |
| --- | --- | --- |
| `tests/interop/c2s-slixmpp.sh` | slixmpp | 登录、加好友、收发、重连 |
| `tests/interop/c2s-conversations.sh` | Conversations | STARTTLS、SCRAM、MAM、Carbons |
| `tests/interop/s2s-prosody.sh` | Prosody | 双向 s2s、Dialback |
| `tests/interop/s2s-ejabberd.sh` | ejabberd | 同上 |
| `tests/interop/muc.sh` | 标准客户端 | 加入/历史/角色 |
| `tests/interop/pubsub.sh` | 标准客户端 | 节点/订阅/PEP |
| `tests/interop/compliance-0479.sh` | XEP-0479 套件 | 核心 + IM 配置 |

---

## 9. 关联但不属于 XMPP 包的规范

| 规范 | 归属 | 说明 |
| --- | --- | --- |
| RFC 9421 HTTP Message Signatures | `activity-pub/signature.sld` | AP 出站签名，见 `docs/IMPLEMENTATION.md` P3 |
| XEP-0114 外部组件网关 | `bot/component.sld` | Bot 组件，见 P5 |
| XEP-0518 / 0070 支付 | 不在项目范围 | 见 `docs/PLAN.md` 范围 |

> 上述三项已在 `docs/PLAN.md` 中出现，但不属于 `pkgs/xmpp`；在此显式列出以避免被误认为遗漏。

---

## 10. 完成判定

条目标记 `TESTED` 前必须满足：
1. 单测文件存在且 `npl test` 通过；
2. 规范样例 XML 的 encode/decode 往返用例通过；
3. 互通类条目有 Docker 脚本并实际跑通；
4. `docs/protocol-matrix.md` 状态改为 `done` 并写入用例路径；
5. `docs/IMPLEMENTATION.md` 对应条目写明实际执行结果。
