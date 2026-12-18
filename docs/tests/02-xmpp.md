# 测试用例库 · XMPP 与领域服务

> 本文是 `docs/EXECUTION-PLAN.md` 所述文档集的一部分，给出 XMPP / XEP / AUTH / ENC / SESS / CONN / MSG / PRES / S2S 九个域的 `TC-*` 用例全集。
> 图例：`U` 单元、`I` 集成（内存 DB + fake clock + 进程内客户端）、`E` 端到端（真实进程）、`X` 互通、`S` 安全、`L` 负载；迭代 `I1`…`I10`。
> 每条用例的「关联任务」指向 `docs/tasks/02-xmpp.md` 中绑定它的 `T-*`；期望结果一律为精确值、字符串、计数或错误条件名。

## XMPP

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-XMPP-001 | U | I1 | T-XMPP-001 | `make-stream-parser` 默认 limits | 喂入 `stream-valid.xml` 流头 | 返回 `to="localhost"`、`version="1.0"`、`xmlns="jabber:client"`；生成 stream id 为 UUID v7 文本 |
| TC-XMPP-002 | U | I1 | T-XMPP-001 | 流头缺 `version` | `feed!` | 抛流错误 `bad-format` |
| TC-XMPP-003 | U | I1 | T-XMPP-001 | `to='other.org'` | `feed!` | 抛流错误 `host-unknown` |
| TC-XMPP-004 | U | I1 | T-XMPP-001 | `xmlns='wrong'` | `feed!` | 抛流错误 `invalid-namespace` |
| TC-XMPP-005 | U | I1 | T-XMPP-001 | 合法 stanza 字节流 | 逐字节 `feed!` vs 整块 `feed!` | 两次 `next-stanza` 的 SXML 结构完全相等 |
| TC-XMPP-006 | S | I1 | T-XMPP-001 | `<!DOCTYPE x>` | `feed!` | 抛 `dtd-forbidden`，无 stanza 产出 |
| TC-XMPP-007 | S | I1 | T-XMPP-001 | `<!-- x -->` 与 `<?pi x?>` | 分别 `feed!` | 分别抛 `comment-forbidden`、`pi-forbidden` |
| TC-XMPP-008 | S | I1 | T-XMPP-001 | 深度 33 的嵌套元素 | `feed!` | 抛 `depth-limit`；深度 32 通过 |
| TC-XMPP-009 | S | I1 | T-XMPP-001 | 65 KiB 的 `<body/>` | `feed!` | 抛 `stanza-too-large`；恰好 65536 字节通过 |
| TC-XMPP-010 | S | I1 | T-XMPP-001 | 属性数 65 的元素 | `feed!` | 抛 `attr-limit`；64 个通过 |
| TC-XMPP-011 | S | I1 | T-XMPP-001 | 字节 `0xFF` 与不完整 UTF-8 序列 | `feed!` | 抛 `invalid-utf8` |
| TC-XMPP-012 | U | I1 | T-XMPP-001 | 一个已解析流 | `reset-parser!` 后喂新流头 | 旧 buffer 清空、流 id 保留、`next-stanza` 返回 `#f` |
| TC-XMPP-013 | U | I1 | T-XMPP-002 | SXML stanza | `serialize-stanza` | 属性顺序为 `from,to,type,id,xml:lang`，XML 声明无 BOM |
| TC-XMPP-014 | U | I1 | T-XMPP-002 | 文本 `a&b<c>d"e'f` | `serialize-stanza` | 精确输出 `a&amp;b&lt;c&gt;d&quot;e&apos;f` |
| TC-XMPP-015 | U | I1 | T-XMPP-002 | 序列化结果 | 再 `feed!` 解析 | SXML 与原输入等价（往返一致） |
| TC-XMPP-016 | U | I1 | T-XMPP-002 | `stream-header`/`stream-close` | 生成并解析 | 头含 `xmlns:stream="http://etherx.jabber.org/streams"`；尾为 `</stream:stream>` |
| TC-XMPP-017 | U | I1 | T-XMPP-002 | 同一 stanza 序列化两次 | 字节比较 | 两次输出完全相同（确定性，可 golden 对比） |
| TC-XMPP-018 | U | I1 | T-XMPP-003 | `User@Example.COM/Resource` | `string->jid`→`jid->string` | 精确 `user@example.com/Resource` |
| TC-XMPP-019 | U | I1 | T-XMPP-003 | `user@example.com/romeo`、`user@example.com/Romeo` | `jid=?` | `#f`（resource 大小写保留） |
| TC-XMPP-020 | U | I1 | T-XMPP-003 | `alice@example.com/res` | `jid-bare`/`jid-full`/`jid-domain`/`jid-localpart`/`jid-resource` | 依次 `alice@example.com`、`alice@example.com/res`、`example.com`、`alice`、`res` |
| TC-XMPP-021 | S | I1 | T-XMPP-003 | localpart 含空格、`a..b` 空 label、256 字节域名 | `valid-jid?`/`valid-domain?` | 三者全 `#f` |
| TC-XMPP-022 | U | I1 | T-XMPP-003 | `User@EXAMPLE.COM` 与 `user@example.com` | `jid=?` | `#t`（localpart/domain 大小写归一） |
| TC-XMPP-023 | U | I1 | T-XMPP-003 | resource 含 `&` | `jid->string` 后序列化 | 输出 `&amp;`，解析后 resource 不变 |
| TC-XMPP-024 | U | I1 | T-XMPP-004 | `make-message` 带 `to/type/id` + `<body>` | `validate-stanza` | `#t`，`stanza-to="bob@localhost"`，`stanza-type="chat"`，`stanza-id` 原样 |
| TC-XMPP-025 | U | I1 | T-XMPP-004 | `make-iq type='set'`、`make-presence` | `validate-stanza` | 两者 `#t`；iq 的 `type` 为 `set` |
| TC-XMPP-026 | S | I1 | T-XMPP-004 | 顶层元素 `<foo/>`、`iq type='bogus'` | `validate-stanza` | 两者 `#f`，无异常抛出 |
| TC-XMPP-027 | U | I1 | T-XMPP-004 | `<message xml:lang='zh'>` | `stanza-lang` | `"zh"`；无该属性时 `#f` |
| TC-XMPP-028 | U | I1 | T-XMPP-004 | 缺 `id` 的 iq | `stanza-id` | `#f`（不自动生成） |
| TC-XMPP-029 | U | I1 | T-XMPP-004 | 三类 stanza | 检查默认命名空间 | 全为 `jabber:client` |
| TC-XMPP-030 | U | I1 | T-XMPP-005 | `(stanza-error orig 'bad-request 'modify)` | 构造并解析 | `<error type='modify'><bad-request xmlns='urn:ietf:params:xml:ns:xmpp-stanzas'/></error>`，保留原 `id`/`from`/`to` |
| TC-XMPP-031 | U | I1 | T-XMPP-005 | 6 个 I1 条件 | 逐个构造 | 映射恰为 `bad-request/modify`、`conflict/cancel`、`not-authorized/auth`、`service-unavailable/cancel`、`item-not-found/cancel`、`recipient-unavailable/wait` |
| TC-XMPP-032 | U | I1 | T-XMPP-005 | `(stream-error 'policy-violation)` | 构造 | `<stream:error><policy-violation xmlns='urn:ietf:params:xml:ns:xmpp-streams'/></stream:error>` |
| TC-XMPP-033 | U | I1 | T-XMPP-005 | 带 `text` 参数 | 构造 | `<text xml:lang='en'>...</text>` 存在且转义正确 |
| TC-XMPP-034 | U | I1 | T-XMPP-005 | `condition->http-like` | 调用 | 返回整数码表（如 `bad-request`→400、`service-unavailable`→503），非 `#f` |
| TC-XMPP-035 | S | I1 | T-XMPP-005 | 未知条件 `'bogus` | `stanza-error` | 归一为 `undefined-condition`（类型 `cancel`） |
| TC-XMPP-036 | U | I1 | T-XMPP-006 | `features-for ctx 'pre-tls` | 生成 | 恰含 `mechanisms` 一个子元素（I1 明文模式） |
| TC-XMPP-037 | U | I1 | T-XMPP-006 | `'post-sasl` | 生成 | 恰含 `<bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/>` |
| TC-XMPP-038 | U | I1 | T-XMPP-006 | `'post-bind` | 生成 | 空 `<stream:features/>` |
| TC-XMPP-039 | S | I1 | T-XMPP-006 | 未知 phase `'bogus` | 调用 | 抛 `error`，不返回部分 features |
| TC-XMPP-040 | U | I1 | T-XMPP-007 | 无 | `advertise-sasl` | 恰含 `<mechanism>PLAIN</mechanism>`，NS `urn:ietf:params:xml:ns:xmpp-sasl` |
| TC-XMPP-041 | U | I1 | T-XMPP-007 | `AGFsaWNlAHMzY3JldA==` | `sasl-step` 解码 | 得 `("alice" "s3cret")`，authzid 为 `#f` |
| TC-XMPP-042 | U | I1 | T-XMPP-007 | base64 串无 NUL 分隔 | `sasl-step` | 返回 `not-authorized`，不抛异常 |
| TC-XMPP-043 | U | I1 | T-XMPP-007 | 未知机制 `FOO` | `sasl-select` | `#f` |
| TC-XMPP-044 | U | I1 | T-XMPP-007 | 正确口令 | `sasl-step` | 返回 `(values #t "<success .../>")` |
| TC-XMPP-045 | S | I1 | T-XMPP-007 | 错误口令 | `sasl-step` | `<failure><not-authorized/></failure>` |
| TC-XMPP-046 | U | I1 | T-XMPP-007 | `plain-allowed? ctx` | 非 TLS 且 `allow-plaintext=#f` | `#f`（I2 起恒 `#f`） |
| TC-XMPP-047 | U | I1 | T-XMPP-008 | bind 请求带 `resource='phone'` | `bind-result` | `<jid>alice@localhost/phone</jid>` |
| TC-XMPP-048 | U | I1 | T-XMPP-008 | bind 请求不带 resource | `choose-resource` | 生成 UUID v7 文本，格式 `^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$` |
| TC-XMPP-049 | U | I1 | T-XMPP-008 | 同 full JID 重复绑定 + `reject` | `bind-error` | `<error type='cancel'><conflict/></error>` |
| TC-XMPP-050 | U | I1 | T-XMPP-008 | 同 full JID + `override` | `choose-resource` | 旧会话被踢，registry 仅剩新 full JID |
| TC-XMPP-051 | S | I1 | T-XMPP-008 | 空 resource 字符串 | `bind-request` | `bad-request` |
| TC-XMPP-052 | U | I1 | T-XMPP-008 | 绑定成功 | 查 registry | full JID 已写入 session，bare JID 可路由到该资源 |
| TC-XMPP-053 | U | I2 | T-XMPP-009 | `straße.de` | `idna-to-ascii` | `xn--strae-oqa.de` |
| TC-XMPP-054 | U | I2 | T-XMPP-009 | Cyrillic `а` vs Latin `a` | `jid=?` | `#f`（同形字符不合并） |
| TC-XMPP-055 | U | I2 | T-XMPP-009 | `User@Example.COM/Resource` | `precis-prepare` 两 profile | localpart→`user`，resource→`Resource`（大小写保留） |
| TC-XMPP-056 | S | I2 | T-XMPP-009 | localpart 含空格类字符 | `precis-prepare 'UsernameCaseMapped` | 抛 precis 错误 |
| TC-XMPP-057 | S | I2 | T-XMPP-009 | label 64 字节、domain 254 字节 | `valid-domain?` | 两者 `#f`；63/253 通过 |
| TC-XMPP-058 | U | I2 | T-XMPP-009 | `EXAMPLE.COM.` 尾点 | `idna-to-ascii` | `example.com` |
| TC-XMPP-059 | S | I2 | T-XMPP-009 | 双向控制字符 / 混合 RTL | `precis-prepare` | 拒绝（bidi 规则） |
| TC-XMPP-060 | U | I2 | T-XMPP-009 | `OpaqueString` 空格 | 准备后 | 空格保留为 U+0020，不折叠 |
| TC-XMPP-061 | U | I2 | T-XMPP-009 | IDNA UTS#46 非过渡 | `straße.de` | 与过渡映射 `strasse.de` 不同（非过渡结果） |
| TC-XMPP-062 | U | I2 | T-XMPP-009 | JID 全集夹具 `jid-rfc7622.txt` | 遍历 | 全部期望值逐条匹配，无失败项 |
| TC-XMPP-063 | U | I2 | T-XMPP-010 | RFC 6120 §8.3 的 22 条件 | 逐条 `stanza-error`→解析 | 条件与类型全表逐一相等（含 `recipient-unavailable/wait`） |
| TC-XMPP-064 | U | I2 | T-XMPP-010 | RFC 6120 §4.9 的 24 流错误条件 | 逐条 `stream-error`→解析 | 全表逐一相等 |
| TC-XMPP-065 | U | I2 | T-XMPP-010 | 未知条件 | 归一 | `undefined-condition`（类型 `cancel`） |
| TC-XMPP-066 | U | I2 | T-XMPP-010 | `condition->http-like` 22 条 | 调用 | 每条返回整数，值域 400..599，无重复缺失 |
| TC-XMPP-067 | U | I2 | T-XMPP-011 | 嵌套命名空间作用域 stanza | 序列化→解析 | 子元素 NS 继承正确，无多余 `xmlns` 声明 |
| TC-XMPP-068 | U | I2 | T-XMPP-011 | 重复属性、空元素 | 序列化 | 重复属性合并，空元素为 `<x/>` 形式 |
| TC-XMPP-069 | U | I2 | T-XMPP-012 | `'pre-tls`/`'post-tls`/`'post-sasl`/`'post-bind` | 依次 `features-for` | TLS 后不再广播 STARTTLS；post-bind 含 SM/disco 声明，顺序固定 |
| TC-XMPP-070 | U | I2 | T-XMPP-013 | 全部 6 机制 | `sasl-select` | 优先级顺序恰为 `SCRAM-SHA-256-PLUS,SCRAM-SHA-1-PLUS,SCRAM-SHA-256,SCRAM-SHA-1,EXTERNAL,PLAIN` |
| TC-XMPP-071 | U | I2 | T-XMPP-013 | 无 CB 能力 | `advertise-sasl` | 不广播 `-PLUS` 机制 |
| TC-XMPP-072 | U | I2 | T-XMPP-013 | 非 TLS 连接 | `plain-allowed?` | `#f`，mechanisms 不含 `PLAIN` |
| TC-XMPP-073 | U | I2 | T-XMPP-013 | TLS + 配置开启 | `plain-allowed?` | `#t`，`PLAIN` 排最后 |
| TC-XMPP-074 | U | I2 | T-XMPP-014 | RFC 5802 向量 user=`user` pass=`pencil` nonce=`fyko+d2lbbFgONRv9qkxdawL` salt=`QSXCR+Q6sek8bf92` i=4096 | 全流程计算 | ClientProof/ServerSignature 与 RFC 5802 §5 完全一致 |
| TC-XMPP-075 | U | I2 | T-XMPP-014 | RFC 7677 SHA-256 向量 | 全流程计算 | 与 RFC 7677 §3 一致 |
| TC-XMPP-076 | U | I2 | T-XMPP-014 | `=2C`、`=3D` | `scram-username-escape/unescape` | 往返得 `,`/`=`；非法 `=2` 拒绝 |
| TC-XMPP-077 | S | I2 | T-XMPP-014 | 错误 proof / 重放 nonce | `verify-stored-key` | `#f` / 抛 `nonce-replay` |
| TC-XMPP-078 | U | I2 | T-XMPP-014 | `tls-server-end-point` CB 值 | 构造 client-final | `c=base64("n,,ssl-server-end-point=<base64(cert hash)>")` |
| TC-XMPP-079 | U | I2 | T-XMPP-015 | 三类 stanza + 未知 IQ 类型 | 分发 | 匹配注册 handler；未知类型返回 `feature-not-implemented` |
| TC-XMPP-080 | U | I3 | T-XMPP-016 | `<enable xmlns='urn:xmpp:sm:3'/>` | `sm-enable` | `<enabled id='...' resume='true'/>`，状态 `accepted` |
| TC-XMPP-081 | U | I3 | T-XMPP-016 | 发送 5 条 stanza | `sm-handle` | 出站计数 h 从 0 递增到 5 |
| TC-XMPP-082 | U | I3 | T-XMPP-016 | `<a h='3'/>` | `sm-ack` | 已确认 3 条，重放窗口仅剩后 2 条 |
| TC-XMPP-083 | S | I3 | T-XMPP-016 | `h=6`（大于已发送 5） | `sm-ack` | `unexpected-request`，状态不变 |
| TC-XMPP-084 | U | I3 | T-XMPP-016 | 断线后 `<resume h='3' previd='...'/>` | `sm-resume` | `<resumed h='5'/>`，补发 2 条 |
| TC-XMPP-085 | S | I3 | T-XMPP-016 | 超过 TTL 的 previd | `sm-resume` | `<failed h='...'/>`，状态 `failed` |
| TC-XMPP-086 | U | I3 | T-XMPP-016 | `<r/>` | `sm-request` | 返回 `<a h='当前值'/>` |
| TC-XMPP-087 | U | I4 | T-XMPP-017 | XEP-0479 核心+IM feature 清单 | 自检 | 必需 feature 全部在 disco#info 中，缺失项精确列出 |
| TC-XMPP-088 | U | I5 | T-XMPP-018 | `xmlns='jabber:server'` db 流头 | `stream-open` | 接受并返回 `db` 命名空间声明 |
| TC-XMPP-089 | S | I5 | T-XMPP-018 | 入站 `from='evil.org'` 声明为 `trusted.org` | 校验 | 拒绝并不信任流头 `from`，以证书/Dialback 结果为准 |
| TC-XMPP-090 | U | I5 | T-XMPP-018 | 域级 `to` 与 `from` | 校验 | 二者必须是域名（无 localpart/resource），否则 `host-unknown` |
| TC-XMPP-091 | L | I4 | T-XMPP-019 | 1000 条随机合法/畸形流（固定种子） | 回放 | 全部在 10s 内完成，峰值内存 < 64 MiB，无未捕获异常 |

## XEP

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-XEP-001 | U | I2 | T-XEP-001 | ping IQ `type='get' id='p1'` | `decode-ping`→`handle-ping` | `<iq type='result' id='p1'/>`；`type='set'` 返回 `bad-request/modify`；无 `to` 视为服务器 ping |
| TC-XEP-002 | U | I2 | T-XEP-002 | `disco#info` 查询 | `disco-info-for` | 含 `<identity category='server' type='im'/>` 与 RFC 6120 必需 feature 全集 |
| TC-XEP-003 | S | I2 | T-XEP-002 | 不存在节点 `node='nope'` | `disco-info-for` | `item-not-found/cancel` |
| TC-XEP-004 | U | I2 | T-XEP-002 | 10 个 items + `<max>3</max>`/`<after>` | `disco-items-page` | 每页 ≤3 条，`first`/`last` 正确，无重复 |
| TC-XEP-005 | U | I2 | T-XEP-003 | `<active/>` 与 `<inactive xmlns='urn:xmpp:csi:0'/>` | `csi-state` | 状态分别为 `active`/`inactive` 且编解码往返一致；I2 不断言压制（压制断言在 I3 的 TC-PRES-018） |
| TC-XEP-006 | U | I2 | T-XEP-004 | 在线/离线/无权限 | `last-activity-for` | 在线 `seconds=0`（查 session registry）；离线为正整数秒；I2 不断言 `forbidden`（权限判定在 I3 的 TC-PRES-035） |
| TC-XEP-007 | U | I2 | T-XEP-005 | 固定 fake clock 1700000000123 | `entity-time-response` | `<tzo>+00:00</tzo>`、`<utc>2023-11-14T22:13:20.123Z</utc>` |
| TC-XEP-008 | U | I2 | T-XEP-006 | 无 | `version-response` | `<name>npl-messages</name><version>` 等于 `package.meta` 的 `version`（I2 时点为 `0.2.0`），可选 `<os/>` 省略 |
| TC-XEP-009 | U | I2 | T-XEP-007 | 配置关闭 | `handle-register` | `service-unavailable/cancel`；开启后重复用户名返回 `conflict/cancel` |
| TC-XEP-010 | U | I3 | T-XEP-008 | XEP-0115 规范示例 feature 列表 | `caps-ver` | 与规范 `ver` 值完全一致（base64(SHA-1(排序拼接))） |
| TC-XEP-011 | U | I3 | T-XEP-008 | `<c hash='sha-1' node='https://x.org' ver='...'/>` | `caps-parse` | 得 `hash=sha-1`、`node=https://x.org`、`ver=...` |
| TC-XEP-012 | U | I3 | T-XEP-008 | 已缓存 ver / 未知 ver | `caps-cache-get/put` | 已缓存命中返回 feature 列表；未知返回 `#f` 并触发回退 disco#info |
| TC-XEP-013 | U | I3 | T-XEP-009 | `<block><item jid='x@y'/></block>` | `block-add` | `blocks` 1 行；推送 `<push xmlns='urn:xmpp:blocking:0'><item jid='x@y'/></push>` |
| TC-XEP-014 | U | I3 | T-XEP-009 | 屏蔽后取消 | `block-remove`→`block-list` | 列表为空；`is-blocked?` 由 `#t` 变 `#f` |
| TC-XEP-015 | U | I3 | T-XEP-009 | 屏蔽项含 full JID | `is-blocked?` | bare JID 匹配规则正确，full JID 不误判 |
| TC-XEP-016 | U | I3 | T-XEP-010 | 头像数据 | `avatar-hash` | SHA-1 值与 XEP-0084 metadata `<info id=.../>` 一致 |
| TC-XEP-017 | S | I3 | T-XEP-010 | 请求不存在 hash | `avatar-data-get` | `item-not-found/cancel` |
| TC-XEP-018 | U | I3 | T-XEP-010 | vCard 更新 | `vcard->avatar-hash` | 与 XEP-0153 `<PHOTO><BINVAL>` 的 hash 一致 |
| TC-XEP-019 | U | I3 | T-XEP-011 | 带 `<request/>` 的消息 | `receipt-response` | `<received id='m1'/>`；带 `<no-copy/>` 时回执不被 Carbons 复制 |
| TC-XEP-020 | U | I3 | T-XEP-012 | 5 状态与非法值 | `chatstate-validate` | `active/composing/paused/inactive/gone` 为 `#t`；其它 `#f`；会话间隔离 |
| TC-XEP-021 | U | I3 | T-XEP-013 | `<replace id='m1'/>` | `correction-validate`/`apply-correction` | 指向存在 stanza 时归档保留原文 + 更正记录；跨用户返回 `forbidden` |
| TC-XEP-022 | U | I3 | T-XEP-014 | 4 种 marker 与重复发送 | `marker-validate` | 合法 4 状态；重复标记幂等（计数不增） |
| TC-XEP-023 | U | I3 | T-XEP-015 | 客户端 `<origin-id/>` | `sid-for` | 保留客户端 origin-id；服务端生成 UUID v7 `<stanza-id/>` |
| TC-XEP-024 | U | I3 | T-XEP-015 | MAM `<result>` | 检查 `<stanza-id/>` | 每条 result 携带 `by` 与 `id`，UUID v7 格式 |
| TC-XEP-025 | U | I3 | T-XEP-016 | 自己/他人消息、超时 | `apply-retraction` | 仅本人可撤回；超时 `not-allowed`；归档 tombstone 或删除按配置 |
| TC-XEP-026 | U | I3 | T-XEP-017 | 同一用户两次 toggle | `reactions-toggle` | 计数 1→0；emoji 白名单外或超长拒绝 |
| TC-XEP-027 | U | I3 | T-XEP-018 | 有效/无效/自引用 | `validate-reply` | 有效通过；无效 `item-not-found`；回复链不成环 |
| TC-XEP-028 | U | I3 | T-XEP-019 | 带 EME 密文正文 | `encryption-marker?`/`strip-for-search` | `#t`；正文不进入搜索索引，服务端不解密 |
| TC-XEP-029 | U | I2 | T-XEP-020 | `<max>5</max>` 与 20 行 | `rsm-apply` | 返回 5 行，`<first>`/`<last>`/`count=20` 正确 |
| TC-XEP-030 | U | I2 | T-XEP-020 | `<before>id10</before>` | `rsm-apply` | 返回 id10 之前的行，不含 id10 |
| TC-XEP-031 | U | I2 | T-XEP-020 | `<after>id5</after>`/`<index>` | `rsm-apply`/`rsm-result` | 起点正确，`index` 返回 0-based 整数 |
| TC-XEP-032 | U | I2 | T-XEP-021 | `queryid='q1'` | `mam-query` | 每个 `<result queryid='q1'/>`，`<fin queryid='q1' complete='true'/>` |
| TC-XEP-033 | S | I2 | T-XEP-021 | 查询他人归档 | `mam-query` | `forbidden/auth` |
| TC-XEP-034 | U | I2 | T-XEP-021 | 空归档 | `mam-query` | 仅 `<fin complete='true'/>`，无 `<result>` |
| TC-XEP-035 | U | I2 | T-XEP-021 | 10 条 + `<max>3</max>` + `<before/>` | `mam-result-page` | 3 条按 ts 升序，`<set>` 含正确 `first`/`last`/`count=10` |
| TC-XEP-036 | U | I2 | T-XEP-022 | 3 条离线消息 | 上线取回 | 按 created_at 升序，各带 `<delay xmlns='jabber:x:delay' stamp='...'/>`；`mark-delivered` 后无重复 |
| TC-XEP-037 | U | I2 | T-XEP-022 | 保留期 7 天（fake clock） | `expire-offline` | 超过保留期的行被删除，未超期保留 |
| TC-XEP-038 | U | I2 | T-XEP-022 | 离线消息头 | 检查 NS | `urn:xmpp:offline` 与 `jabber:x:delay` 均正确 |
| TC-XEP-039 | U | I3 | T-XEP-023 | `<enable xmlns='urn:xmpp:carbons:2'/>` | `carbons-enable`→`wrap-sent` | 另一资源收到 `<sent>` 包裹副本，内容与原 stanza 相同 |
| TC-XEP-040 | U | I3 | T-XEP-023 | 带 `<no-copy/>` / 私聊 | `should-copy?` | 两者 `#f` |
| TC-XEP-041 | U | I3 | T-XEP-023 | Carbons 副本 | 再进 `should-copy?` | `#f`（防环） |
| TC-XEP-042 | U | I3 | T-XEP-023 | `<disable/>` | `carbons-disable` | 后续消息不再产生副本 |
| TC-XEP-043 | U | I9 | T-XEP-024 | `filename='a.png' size='123' content-type='image/png'` | `validate-upload`/`issue-slot` | 返回 `<slot><put url='...'/><get url='...'/></slot>` |
| TC-XEP-044 | S | I9 | T-XEP-024 | 超大小/非白名单类型/过期槽位 | `validate-upload` | `not-acceptable`/`not-acceptable`/`item-not-found` |
| TC-XEP-045 | U | I9 | T-XEP-024 | 槽位用两次 | 第二次 PUT | 404（一次性），配额只扣 1 次 |
| TC-XEP-046 | U | I7 | T-XEP-025 | XEP-0277 规范 `<entry>` | `atom-entry->post`→`post->atom-entry` | `id/title/published/updated/content/link` 往返一致 |
| TC-XEP-047 | U | I7 | T-XEP-025 | 同一 post | 生成 AP `Create(Note)` | `content`/`published`/`attachment` 与 Atom 投影一致 |
| TC-XEP-048 | S | I7 | T-XEP-025 | 缺少 `<id>` 或非法时间 | `atom-entry->post` | `bad-request`，无落库 |
| TC-XEP-049 | U | I9 | T-XEP-026 | `sasl2-mechanisms` | 调用 | 机制列表与 I2 优先级一致，含 CB 能力声明 |
| TC-XEP-050 | U | I9 | T-XEP-026 | `cb-type-capability` | 调用 | 声明 `tls-server-end-point`/`tls-exporter` 两类 |
| TC-XEP-051 | U | I9 | T-XEP-026 | `bind2-request` 多资源 | 调用 | 一次绑定 2 个资源，各自 full JID 写入 registry |
| TC-XEP-052 | U | I9 | T-XEP-026 | FAST token | `fast-handshake` | token 重用成功；过期/篡改 token 回退标准 SCRAM |
| TC-XEP-053 | U | I8 | T-XEP-027 | pubsub `<publish node='n'>` | 编解码 | item id/payload 往返一致；`feature-ns` 为 `http://jabber.org/protocol/pubsub` |
| TC-XEP-054 | U | I8 | T-XEP-027 | PEP 通知 | 编解码 | `<event xmlns='http://jabber.org/protocol/pubsub#event'/>` 结构正确 |
| TC-XEP-055 | U | I8 | T-XEP-027 | 无 | `disco-features` | 含 `pubsub#publish`/`pubsub#subscribe`/`pubsub#persist-items` 等 |
| TC-XEP-056 | U | I8 | T-XEP-028 | `<x xmlns='http://jabber.org/protocol/muc'/>` | 编解码 | join presence 结构正确，history `<maxchars>`/`<maxstanzas>` 解析 |
| TC-XEP-057 | U | I8 | T-XEP-028 | status code 110/201/301/307 | 解码 | 分别映射为 self-presence/room-created/affiliation-change/kicked |
| TC-XEP-058 | U | I8 | T-XEP-028 | `<item role='moderator' affiliation='owner'/>` | 编解码 | 角色/归属往返一致 |
| TC-XEP-059 | U | I8 | T-XEP-029 | XEP-0223 私有数据 / XEP-0402 书签 | 编解码 | 按账号隔离；`<conference name=... autojoin='true'/>` 往返一致 |
| TC-XEP-060 | U | I9 | T-XEP-030 | 离线 + 推送节点 | `push-forward` | 生成 1 次推送；在线时 0 次；节点失效后清理 |
| TC-XEP-061 | U | I9 | T-XEP-031 | WS 升级请求 | `ws-upgrade` | 101 + `Sec-WebSocket-Accept` 与 RFC 6455 计算值一致 |
| TC-XEP-062 | U | I9 | T-XEP-031 | 文本帧/分片/控制帧 | `ws-frame->bytes` | 重组后 XML 流与原字节一致 |
| TC-XEP-063 | S | I9 | T-XEP-031 | 非法 opcode / 超长帧 | 解析 | 断开连接且服务进程存活 |
| TC-XEP-064 | U | I5 | T-XEP-032 | `<db:verify .../>` / `<db:result type='valid'/>` | 编解码 | 元素与 `jabber:server:dialback` NS 正确，key 不落日志 |
| TC-XEP-065 | U | I5 | T-XEP-033 | `<bidi xmlns='urn:xmpp:bidi'/>` | 编解码 | 请求/接受结构一致 |
| TC-XEP-066 | U | I5 | T-XEP-034 | `_xmpps-server._tcp` SRV | 声明 | 端口 5270、直连 TLS feature 声明正确 |
| TC-XEP-067 | U | I4 | T-XEP-035 | XEP-0479 核心+IM 清单 | `compliance.sld` 自检 | 全部必需项存在，缺项精确列出 |
| TC-XEP-068 | U | I4 | T-XEP-036 | 现代认证 feature 声明 | 能力协商 | 声明存在但不启用实现（I9 实现），disco 不误报为可用 |
| TC-XEP-069 | U | I8 | T-XEP-037 | XEP-0249 邀请 / 0421 占位符 / 0425 审核 | 编解码 | 三种元素结构与 NS 逐一正确 |

## AUTH

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-AUTH-001 | I | I1 | T-AUTH-001 | 内存 DB + 0005 迁移 | `create-account "alice" "s3cret"` | `accounts` 1 行、`account_credentials` 1 行；哈希串以 `$argon2id$` 开头，不含 `s3cret` |
| TC-AUTH-002 | I | I1 | T-AUTH-001 | 上一步 | 正确/错误口令 | `verify-password` 分别 `#t`/`#f` |
| TC-AUTH-003 | I | I1 | T-AUTH-001 | 重复用户名 | `create-account` | 抛唯一约束错误（23505/SQLITE_CONSTRAINT），无第二行 |
| TC-AUTH-004 | I | I1 | T-AUTH-001 | alice 账号 | `account-by-username` | 返回 domain=`localhost`、kind=`human`、status=`active`、created_at 为 UTC ms 整数 |
| TC-AUTH-005 | U | I1 | T-AUTH-001 | Argon2id 已知向量 | `hash-password`/`verify-password` | 与 `(npl crypto)` argon2id 向量一致，salt 每次不同、验证均 `#t` |
| TC-AUTH-006 | E | I1 | T-AUTH-002 | 空 DB | `messages admin add-user alice --password s3cret` | 退出 0；DB 2 行；进程日志不含 `s3cret` |
| TC-AUTH-007 | E | I1 | T-AUTH-002 | 已存在 alice | 再执行 add-user | 退出非 0，输出含 `已存在`，无重复行 |
| TC-AUTH-008 | E | I1 | T-AUTH-002 | 无 | `admin add-user bob --password hunter2` | 退出 0；alice/bob 两账号可分别 `verify-password` 成功 |
| TC-AUTH-009 | I | I2 | T-AUTH-003 | 在线 alice | `disable-account` | status=`disabled`；已在线会话被踢；再认证 `not-authorized` |
| TC-AUTH-010 | I | I2 | T-AUTH-003 | alice | `change-password` | 旧口令失败、新口令成功；SCRAM 验证子失效需重新惰性生成 |
| TC-AUTH-011 | U | I2 | T-AUTH-004 | 账号+IP 连续 6 次失败 | `auth-throttle-check` | 第 6 次起 `#f`（节流），错误含 `resource-constraint/wait` |
| TC-AUTH-012 | L | I2 | T-AUTH-004 | 未知用户名 vs 错误口令 | 各 100 次计时 | 平均耗时差 < 10%（防用户枚举） |
| TC-AUTH-013 | U | I2 | T-AUTH-004 | 窗口过期（fake clock） | 推进窗口后再测 | `#t`（节流解除） |
| TC-AUTH-014 | I | I2 | T-AUTH-005 | bot 账号 | `has-role?`/`grant-role` | 未授权 `#f`；授予 `post` 后 `#t`，越权动作仍被拒 |
| TC-AUTH-015 | U | I2 | T-AUTH-006 | 默认关闭/显式开启 | `register-form`/`handle-register` | 关闭 `service-unavailable`；开启后字段校验、重复 `conflict` |
| TC-AUTH-016 | I | I2 | T-AUTH-007 | 无 | `issue-token` | DB 存 SHA-256 哈希（64 hex），无明文 token 列 |
| TC-AUTH-017 | I | I2 | T-AUTH-007 | 正确/篡改/过期 token | `verify-token-hash` | `#t`/`#f`/`#f` |
| TC-AUTH-018 | I | I2 | T-AUTH-007 | 有效 token | `revoke-token` | 之后 `verify-token-hash` 为 `#f` |
| TC-AUTH-019 | I | I6 | T-AUTH-008 | 无 | 生成 Actor 密钥对 | `actor_keys` 1 行；`public_pem` 可解析；`private_sealed` 为 AEAD 密文不含 `BEGIN PRIVATE KEY` |
| TC-AUTH-020 | I | I6 | T-AUTH-008 | 上一步 | 读 Actor `publicKey` | `id`/`owner`/`publicKeyPem` 与缓存一致 |
| TC-AUTH-021 | I | I6 | T-AUTH-008 | 轮换 | 生成新 key | 旧 key 在兼容窗口内仍可验签，新签名用新 keyId |
| TC-AUTH-022 | U | I9 | T-AUTH-009 | PKCE `S256` 向量 | `pkce-verify` | 与 RFC 7636 向量一致 |
| TC-AUTH-023 | U | I9 | T-AUTH-009 | `authorize` | 调用 | 返回授权码，`oauth_codes` 存哈希且带 `pkce` 与 `expires_at` |
| TC-AUTH-024 | U | I9 | T-AUTH-009 | 正确 verifier / 错误 verifier | `token-exchange` | 分别返回 token / `invalid_grant` |
| TC-AUTH-025 | U | I9 | T-AUTH-009 | 授权码用两次 | 第二次 `token-exchange` | `invalid_grant`（一次性） |
| TC-AUTH-026 | U | I9 | T-AUTH-009 | 过期 code / 过期 token | 检查 | 两者被拒绝，`oauth_tokens` 只存哈希 |
| TC-AUTH-027 | U | I2 | T-AUTH-010 | RFC 5802 向量 | `derive-keys` | SaltedPassword/ClientKey/StoredKey/ServerKey 与规范一致 |
| TC-AUTH-028 | I | I2 | T-AUTH-010 | 无 | `scram-verifier-store` | `scram_credentials` 4 列（salt/iterations/stored_key/server_key）齐全，无明文口令 |
| TC-AUTH-029 | I | I2 | T-AUTH-010 | 首次 SCRAM 登录 | `scram-verifier-load` | 惰性生成验证子后可读回，mechanism 唯一 |
| TC-AUTH-030 | I | I2 | T-AUTH-010 | 两机制 | 存储/加载 | `SCRAM-SHA-256` 与 `SCRAM-SHA-1` 各自独立成行 |
| TC-AUTH-031 | U | I2 | T-AUTH-011 | 机制→验证子分派 | 调用 | PLAIN/SCRAM/EXTERNAL 各自命中正确 proc |
| TC-AUTH-032 | U | I2 | T-AUTH-011 | authzid 与 authcid 不一致 | 规范化 | 拒绝 `invalid-authzid` |
| TC-AUTH-033 | U | I2 | T-AUTH-011 | 各类失败 | 统一错误码 | 全部返回 `not-authorized`（不区分未知用户/错口令） |
| TC-AUTH-034 | I | I10 | T-AUTH-012 | 旧密钥签名 | 轮换主密钥后验签 | 旧签名在窗口内仍有效；窗口外拒绝；新数据用新密钥 |
| TC-AUTH-035 | U | I10 | T-AUTH-013 | 短口令/常见口令/历史口令 | `change-password` | 三者被拒，错误信息不含口令内容 |

## ENC

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-ENC-001 | U | I2 | T-ENC-001 | `MESSAGES_MASTER_KEY` 环境变量 | `load-master-key` | 返回 32 字节密钥，与 env 十六进制解码一致 |
| TC-ENC-002 | U | I2 | T-ENC-001 | 0600 密钥文件 / 0644 文件 | `load-master-key` | 0600 成功；0644 抛 `insecure-key-file` |
| TC-ENC-003 | U | I2 | T-ENC-001 | 无 env 无文件 | `load-master-key` | 抛明确 `master-key-missing`，不自动生成到明文文件 |
| TC-ENC-004 | U | I2 | T-ENC-002 | 明文 `"secret"` | `seal`→`unseal` | 往返得 `"secret"`；密文不含 `"secret"` |
| TC-ENC-005 | S | I2 | T-ENC-002 | 篡改密文 1 字节 | `unseal` | 抛 `auth-failed` |
| TC-ENC-006 | U | I2 | T-ENC-002 | 同一明文 seal 两次 | 比较 | nonce 不同、密文不同，`unseal` 均成功 |
| TC-ENC-007 | U | I2 | T-ENC-002 | 主密钥轮换前后密文 | `unseal` | 新旧密钥信封均可解开（带 key-id 标识） |
| TC-ENC-008 | U | I2 | T-ENC-003 | TLS1.0/1.1/1.2/1.3 ClientHello | `min-version` | 1.0/1.1 拒绝；1.2/1.3 接受，优先协商 1.3 |
| TC-ENC-009 | U | I2 | T-ENC-003 | 无 | `cipher-policy` | 禁用 NULL/RC4/3DES；仅含 AEAD 套件 |
| TC-ENC-010 | U | I2 | T-ENC-003 | 换新证书文件 | `reload-certs!` | 新连接使用新证书指纹；已建立连接不受影响 |
| TC-ENC-011 | S | I2 | T-ENC-003 | 证书不存在/权限过大/过期 | 加载 | 分别抛 `cert-missing`/`insecure-cert-file`/`cert-expired` |
| TC-ENC-012 | U | I2 | T-ENC-004 | 已知证书 DER 哈希 | `server-end-point` | 与 `SHA-256(cert DER)` 的 base64 一致 |
| TC-ENC-013 | U | I2 | T-ENC-004 | TLS 会话 | `exporter` | 32 字节导出值与 `(npl tls)` 通道绑定 API 一致 |
| TC-ENC-014 | U | I2 | T-ENC-004 | 上一步 CB 值 | 构造 SCRAM-PLUS `c=` | `c=base64(gs2-flag + cbind-data)` 与 `TC-XMPP-078` 一致 |
| TC-ENC-015 | S | I2 | T-ENC-004 | 伪造 CB 值 | `verify-stored-key` | `#f`（拒绝） |
| TC-ENC-016 | U | I5 | T-ENC-005 | SAN `dNSName=example.org`, CN=other | `verify-hostname cert "example.org"` | `#t`（SAN 优先） |
| TC-ENC-017 | U | I5 | T-ENC-005 | 仅 CN=`example.org` | 调用 | `#t`（CN 回退）；CN=`other` 时 `#f` |
| TC-ENC-018 | U | I5 | T-ENC-005 | 证书 `*.example.org` | 对 `a.example.org` / `a.b.example.org` | 分别 `#t`/`#f`（通配符仅最左 label） |
| TC-ENC-019 | S | I5 | T-ENC-005 | 过期/未生效证书 | 调用 | `#f`，错误含 `cert-expired`/`cert-not-yet-valid` |
| TC-ENC-020 | U | I5 | T-ENC-005 | 证书链不受信 | 调用 | `#f`，错误含 `unknown-ca` |
| TC-ENC-021 | U | I10 | T-ENC-006 | device list PEP 节点 | `store-device-list` | 落库为 PubSub 条目，服务端无解密动作 |
| TC-ENC-022 | U | I10 | T-ENC-006 | `route-bundle` | 调用 | 仅转发 bundle IQ，不解析 prekey 内容 |
| TC-ENC-023 | S | I10 | T-ENC-006 | 日志/归档 | 检查 | 不含任何明文密钥材料 |
| TC-ENC-024 | S | I10 | T-ENC-007 | 磁盘/日志/指标全扫描 | 搜索 `BEGIN PRIVATE KEY`、主密钥字节 | 0 命中；审计记录存在密钥轮换动作 |

## SESS

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-SESS-001 | U | I1 | T-SESS-001 | 空 registry | `register-session "alice@localhost/phone"` | `sessions-for-bare` 返回 1 个 full JID |
| TC-SESS-002 | U | I1 | T-SESS-001 | 两个资源 | `sessions-for-bare "alice@localhost"` | 恰 2 个 full JID，顺序按注册序 |
| TC-SESS-003 | U | I1 | T-SESS-001 | 存在的 full JID | `route-to-resource` | 返回该会话的出站队列 |
| TC-SESS-004 | U | I1 | T-SESS-001 | 不存在的 full JID | `route-to-resource` | `#f` |
| TC-SESS-005 | U | I1 | T-SESS-001 | 已注册会话 | `unregister-session` | `sessions-for-bare` 变空，重复注销不抛异常 |
| TC-SESS-006 | L | I1 | T-SESS-001 | 100 线程并发注册不同 bare JID | 并发执行 | 全部注册成功，无丢失、无死锁 |
| TC-SESS-007 | U | I1 | T-SESS-002 | 队列容量 2 | `enqueue-outbound` 3 次 | 前 2 次 `#t`，第 3 次 `#f` 且 `queue-full?` 为 `#t` |
| TC-SESS-008 | U | I1 | T-SESS-002 | 队列 2 条 | 依次取出 | FIFO 顺序与写入一致 |
| TC-SESS-009 | U | I1 | T-SESS-002 | 队列满 + 背压策略 `drop-oldest` | 再入队 | 最旧一条被丢弃，新 stanza 在队尾 |
| TC-SESS-010 | U | I1 | T-SESS-002 | 空队列 | `queue-full?`/取出 | `#f`/`#f`，不阻塞 |
| TC-SESS-011 | U | I2 | T-SESS-003 | 3 资源 priority 5/0/-1 | 路由 | 只投 priority=5 的资源 |
| TC-SESS-012 | U | I2 | T-SESS-003 | 同 full JID + `reject` | 注册 | 抛 `conflict`，旧会话不变 |
| TC-SESS-013 | U | I2 | T-SESS-003 | 同 full JID + `override` | 注册 | 旧会话被注销，registry 只保留新会话 |
| TC-SESS-014 | U | I2 | T-SESS-003 | 修改 priority | `set-presence-priority` | 路由目标随新优先级变化 |
| TC-SESS-015 | I | I3 | T-SESS-004 | 5 条已发未确认 stanza | `sm-state-get/put` | 恢复态 h=5、重放窗口含 5 条、ID 为 UUID v7 |
| TC-SESS-016 | I | I3 | T-SESS-004 | TTL 过期 | `sm-state-get` | `#f`，`sm_states` 行被清理 |
| TC-SESS-017 | I | I3 | T-SESS-004 | 进程重启 | 重新加载 | 恢复态从 DB 读回，h 与重启前一致 |
| TC-SESS-018 | I | I3 | T-SESS-004 | ack h=3 | 重放窗口 | 仅剩后 2 条，无重复投递 |
| TC-SESS-019 | L | I4 | T-SESS-005 | 16 分片、1000 并发注册 | 并发压测 | 无死锁，吞吐 ≥ 基准阈值，分片分布均匀 |
| TC-SESS-020 | U | I4 | T-SESS-005 | 同 bare JID 并发注册不同资源 | 并发执行 | 2 个资源都在，无竞争丢失 |
| TC-SESS-021 | I | I10 | T-SESS-006 | 两节点 | 在线表记录 | 每条会话带 `node-id`，与 `node_registry` 一致 |
| TC-SESS-022 | I | I10 | T-SESS-006 | 节点 A 用户→节点 B 用户 | PG NOTIFY 路由 | 消息跨节点送达，仅投一次 |
| TC-SESS-023 | I | I10 | T-SESS-006 | 跨节点 SM resume | `sm-resume` | 状态从 DB 恢复，补发不重复 |
| TC-SESS-024 | L | I10 | T-SESS-006 | 节点宕机 | 故障注入 | 该节点会话在租约超时后清理，其它节点不受影响 |
| TC-SESS-025 | I | I3 | T-SESS-007 | 断线/超时/重复登录 | 清理 | 旧资源被回收，向联系人发 `unavailable` presence，registry 无残留 |

## CONN

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-CONN-001 | U | I1 | T-CONN-001 | 明文 TCP 传输实现 | `transport-read!/write!/close!` | 写入字节可被对端逐字节读回，close 后读返回 EOF |
| TC-CONN-002 | U | I1 | T-CONN-001 | TLS/WS 未来实现 | 检查接口 | 三者导出相同签名，可替换而不改上层 |
| TC-CONN-003 | S | I1 | T-CONN-001 | 对端提前关闭 | `transport-write!` | 抛明确 `transport-closed`，不崩溃 |
| TC-CONN-004 | E | I1 | T-CONN-002 | 配置 `xmpp-port=52220` | 启动 serve，TCP connect | connect 成功；`xmpp_connections` 指标为 1 |
| TC-CONN-005 | E | I1 | T-CONN-002 | 两个客户端 | 同时连接 | 2 个独立所有者虚拟线程，各自解析器状态隔离 |
| TC-CONN-006 | E | I1 | T-CONN-002 | C1 半包/粘包发送 stanza | 分片与合并 | 解析结果与整块发送一致 |
| TC-CONN-007 | E | I1 | T-CONN-002 | C1 快速发 100 条 | 观察 C2 接收 | 100 条全部按序到达，无队头阻塞 |
| TC-CONN-008 | E | I1 | T-CONN-002 | 一个慢客户端不读 | 另一客户端继续收发 | 另一客户端延迟 < 阈值（无全局队头阻塞） |
| TC-CONN-009 | E | I1 | T-CONN-002 | 慢客户端断开 | 检查 | 会话注销、出站队列释放、`xmpp_connections` 减 1 |
| TC-CONN-010 | E | I1 | T-CONN-002 | 正常关闭 | `</stream:stream>` | 服务端先排空队列再关 socket，无截断 stanza |
| TC-CONN-011 | E | I1 | T-CONN-002 | 同一账号两连接 | 检查 registry | 2 个资源，消息按 full JID 分别可投 |
| TC-CONN-012 | E | I1 | T-CONN-002 | 100 条 stanza | 查指标 | `xmpp_stanzas_total` 精确递增 100 |
| TC-CONN-013 | U | I1 | T-CONN-003 | 新连接 | 状态 | `await-header` |
| TC-CONN-014 | U | I1 | T-CONN-003 | 合法流头 | 状态迁移 | `await-auth`，返回 features |
| TC-CONN-015 | U | I1 | T-CONN-003 | 认证成功 | 状态迁移 | `await-header`（RFC 要求新流）后 `await-bind` |
| TC-CONN-016 | U | I1 | T-CONN-003 | bind 成功 | 状态迁移 | `bound`，注册到 registry |
| TC-CONN-017 | S | I1 | T-CONN-003 | `await-header` 时发 `<message/>` | 状态机 | 流错误 `not-authorized`/`unexpected-request`，连接关闭 |
| TC-CONN-018 | S | I1 | T-CONN-003 | `bound` 时再发 `<auth/>` | 状态机 | 流错误 `bad-request`，状态不变 |
| TC-CONN-019 | S | I1 | T-CONN-003 | 非法 IQ 序列 | 状态机 | 返回 `unexpected-request`，不进入 `bound` |
| TC-CONN-020 | E | I1 | T-CONN-003 | 任阶段异常 | `close-session` | 排空出站、注销会话、关 socket，无异常逃逸 |
| TC-CONN-021 | E | I2 | T-CONN-004 | 配置证书 | 发 `<starttls/>` | `<proceed xmlns='urn:ietf:params:xml:ns:xmpp-tls'/>` 后握手成功 |
| TC-CONN-022 | E | I2 | T-CONN-004 | 握手成功 | `reset-parser!` | 解析器重置、流 id 保留，新流头被接受 |
| TC-CONN-023 | S | I2 | T-CONN-004 | 客户端坏 ClientHello | 握手 | `<failure><bad-certificate/></failure>` 并关闭，服务存活 |
| TC-CONN-024 | E | I2 | T-CONN-004 | `sni=example.org` | 握手 | 选中对应证书（多证书配置） |
| TC-CONN-025 | S | I2 | T-CONN-004 | bind 之后发 `<starttls/>` | 状态机 | 流错误 `bad-request` |
| TC-CONN-026 | E | I2 | T-CONN-004 | TLS 会话 | `tls-session-output-pending` | 有密文待写时为 `#t`，`drain!` 后 `#f` |
| TC-CONN-027 | U | I2 | T-CONN-004 | TLS 会话 | `tls-session-channel-binding` | 返回 32 字节 CB 值，与 TC-ENC-013 一致 |
| TC-CONN-028 | U | I2 | T-CONN-004 | TLS 会话 | `tls-session-sni/alpn` | SNI 与 ALPN 值与客户端声明一致 |
| TC-CONN-029 | E | I2 | T-CONN-004 | 握手成功后收发 | 完整消息流 | 明文 body 经 TLS 收发一致，无字节损坏 |
| TC-CONN-030 | E | I2 | T-CONN-005 | socket 可读、出站非空、定时器三类事件 | `poll-set-wait!` | 三类事件分别被唤醒，无忙等（CPU 空闲 < 5%） |
| TC-CONN-031 | U | I2 | T-CONN-005 | `make-waker`/`waker-set!` | 从其它线程投递 stanza | 出站队列入队后即刻唤醒所有者线程 |
| TC-CONN-032 | U | I2 | T-CONN-005 | 定时器到期 | 事件循环 | 触发空闲/心跳处理，定时误差 < 100ms |
| TC-CONN-033 | S | I2 | T-CONN-005 | `would-block` | 写路径 | 等待可写事件后重试成功，不丢数据 |
| TC-CONN-034 | S | I2 | T-CONN-006 | 65 KiB stanza / 1000 stanza/s | 限额 | 分别 `stanza-too-large`/`policy-violation` 或 `resource-constraint/wait` |
| TC-CONN-035 | U | I2 | T-CONN-006 | 队列深度上限 | `enqueue-outbound` | 超限时按背压策略处理且有指标计数 |
| TC-CONN-036 | U | I2 | T-CONN-006 | 队列满 | 恢复可写 | 积压被排空后恢复接收，无永久卡死 |
| TC-CONN-037 | U | I2 | T-CONN-006 | 出站字节与 socket 背压 | I/O 泵 | `tls-session-drain!` 全部写出，无静默丢包 |
| TC-CONN-038 | L | I2 | T-CONN-007 | Argon2id/DBI/DNS 调用 | `virtual-thread-block!` | carrier 线程未被阻塞，helper 池上限 64，后续请求正常 |
| TC-CONN-039 | E | I2 | T-CONN-008 | 单连接 TLS spike | 握手→收发→关闭 | 全流程成功，无死锁、无内存泄漏（峰值 < 2 MiB/连接） |
| TC-CONN-040 | E | I2 | T-CONN-009 | 非 TLS 客户端 | 直接 `<auth/>` | 流错误 `policy-violation`，features 含 `<required/>`，明文分支不存在 |
| TC-CONN-041 | E | I4 | T-CONN-010 | 连接数上限 1000 | 第 1001 个连接 | 拒绝并返回 `resource-constraint`，已有连接不受影响 |
| TC-CONN-042 | S | I4 | T-CONN-010 | slowloris（每 30s 1 字节） | 空闲超时 | 超时后关闭并释放资源，服务存活 |
| TC-CONN-043 | S | I4 | T-CONN-010 | 半开连接 500 个 | 清理 | 全部在超时窗口内清理，fd 数回落 |
| TC-CONN-044 | E | I5 | T-CONN-011 | 5269 | 入站 STARTTLS 流 | 握手成功，features 含 s2s 必需项 |
| TC-CONN-045 | E | I5 | T-CONN-011 | 5270 | 直连 TLS | 握手成功并校验证书身份 |
| TC-CONN-046 | S | I5 | T-CONN-011 | 未认证 s2s stanza | 入站 | 拒绝且不路由，`audit_log` 有安全事件 |
| TC-CONN-047 | E | I9 | T-CONN-012 | WS 与 TCP 双资源 | 同一账号登录 | registry 中 2 个资源，状态一致 |
| TC-CONN-048 | E | I9 | T-CONN-012 | WS 客户端发消息 | 发给 TCP 客户端 | 正常投递，body 一致 |
| TC-CONN-049 | E | I9 | T-CONN-012 | WS 断开 | 检查 | 与 TCP 断开走同一 `close-session` 清理路径 |
| TC-CONN-050 | S | I9 | T-CONN-012 | WS 帧→XML 不完整 | 桥接 | 缓存半帧直到完整 stanza，不向下游发残缺 XML |
| TC-CONN-051 | E | I10 | T-CONN-013 | 升级/停机 | `drain!` | 停止 accept、在途 stanza 落库、SM 状态落库、已排空队列后退出 |
| TC-CONN-052 | U | I1 | T-CONN-014 | 空 poll-set + 1 个 waker | 所有者线程阻塞在 `poll-set-wait!`；另一线程 `wakeup-signal!` | 所有者线程在 `100` 毫秒内返回且 `waker-signaled?` 为 `#t`；`waker-clear!` 后再次 `poll-set-wait!` 不立即返回；等待期间采样 CPU 占用 `< 5%`（无忙等） |
| TC-CONN-053 | E | I1 | T-CONN-014 | bob 已 bound 且**此后不再发送任何字节** | alice 发 `id='m1'` 的 chat message | bob 在 `500` 毫秒内收到完整 stanza（`body` 逐字节一致）；期间 bob 的所有者线程没有任何读事件，证明投递由 waker 唤醒而非读循环顺带写出；`xmpp_stanzas_total` 精确 `+1` |
| TC-CONN-054 | S | I1 | T-CONN-014 | 所有者线程运行中 | 另一线程依次尝试 `transport-read!`、`reset-parser!`、直接向 socket 写字节 | 三次均抛 `error` 且消息含 `"single-owner"`；仅 `wakeup-signal!` 合法且不抛；`wakeup-close!` 后 `poll-set-wait!` 立即返回且不挂起 |
| TC-CONN-055 | S | I1 | T-CONN-003 | 会话已 `bound` | 依次发 `<presence/>`、`<iq type='get' id='q1'><foo xmlns='urn:x'/></iq>`、未知顶层元素 `<foo xmlns='jabber:client'/>`、`<message type='groupchat'/>`、`<message type='error'/>` | 前三者分别返回 `service-unavailable`（presence，类型 `cancel`）、`feature-not-implemented`（未知 IQ，保留 `id='q1'`）、`service-unavailable`（未知顶层元素）；后两者按 RFC 6121 §8.5/§8.3 处理（`groupchat` 无房间 → `service-unavailable`；`type='error'` 不路由）；**会话保持 `bound`、连接不断开**，后续 message 仍可正常收发 |

## MSG

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-MSG-001 | U | I1 | T-MSG-001 | alice/bob 各 1 资源 | `route-message` to=`bob@localhost` | 投递到 bob 的出站队列，`to` 被重写为 bob 的 full JID |
| TC-MSG-002 | U | I1 | T-MSG-001 | alice 的 stanza 伪造 `from='evil@localhost'` | 路由 | `from` 被强制改为 alice 的 full JID |
| TC-MSG-003 | U | I1 | T-MSG-001 | 客户端 `id='m1'` | 路由 | 接收方 stanza `id='m1'`（原样回传） |
| TC-MSG-004 | U | I1 | T-MSG-001 | `<body>hello bob</body>` | 路由 | body 文本逐字节一致 |
| TC-MSG-005 | U | I1 | T-MSG-001 | `<body>你好，Bob 👋</body>` | 路由 | UTF-8 字节完全一致 |
| TC-MSG-006 | U | I1 | T-MSG-001 | `to='bob@localhost/res'` | 路由 | 只投该资源；不存在时 `item-not-found/cancel` |
| TC-MSG-007 | U | I1 | T-MSG-001 | `to='carol@localhost'`（无账号/离线） | 路由 | `recipient-unavailable/wait` |
| TC-MSG-008 | S | I1 | T-MSG-001 | `to` 缺失的 message | 路由 | `bad-request/modify`，不进入离线表 |
| TC-MSG-009 | U | I1 | T-MSG-001 | 连续 3 条消息 | 路由 | 同一会话内按发送顺序入队（FIFO） |
| TC-MSG-010 | U | I1 | T-MSG-001 | 收方队列满 | 路由 | 按背压策略处理并返回可断言结果，不阻塞其它会话 |
| TC-MSG-011 | U | I2 | T-MSG-002 | 3 资源 priority `[5,0,-1]` | 路由 bare JID | 只投 priority=5 的资源 |
| TC-MSG-012 | U | I2 | T-MSG-002 | 全部资源 priority=-1 | 路由 | 不投任何资源，按离线处理（RFC 6121） |
| TC-MSG-013 | U | I2 | T-MSG-002 | 无 `to` 的 IQ | 路由 | 服务端代为处理并返回 result/error |
| TC-MSG-014 | U | I2 | T-MSG-002 | `to='bob@remote.example'` | 路由 | 交给 s2s 域队列接口（I5 前为可断言的 `#f`/接口调用记录） |
| TC-MSG-015 | U | I2 | T-MSG-002 | `route-iq`/`route-presence` | 调用 | 各自进入对应分支，不误投 message 路径 |
| TC-MSG-016 | S | I2 | T-MSG-002 | 客户端 `from` 与认证 JID 不符 | 路由 | 覆盖为认证 full JID，`audit_log` 记录 |
| TC-MSG-017 | U | I3 | T-MSG-003 | 未授权 IQ | `route-iq` | `forbidden/auth` |
| TC-MSG-018 | U | I3 | T-MSG-003 | 错误回执 | 路由 | 保留原 `id`/`from`/`to`，类型与条件匹配 |
| TC-MSG-019 | U | I3 | T-MSG-003 | presence probe | `route-presence` | 返回目标当前聚合 presence |
| TC-MSG-020 | I | I2 | T-MSG-004 | bob 离线、3 条消息 | `store-offline` | `offline_messages` 3 行，stanza 为 TEXT，created_at UTC ms 递增 |
| TC-MSG-021 | I | I2 | T-MSG-004 | 上一步 | `fetch-offline` | 3 条按 created_at 升序，带 `jabber:x:delay` 延迟戳 |
| TC-MSG-022 | I | I2 | T-MSG-004 | 投递成功 | `mark-delivered` | 对应行被清，重连不重复投递 |
| TC-MSG-023 | I | I2 | T-MSG-004 | 保留期 7 天 fake clock | `expire-offline` | 超期行删除，未超期保留 |
| TC-MSG-024 | I | I2 | T-MSG-004 | 路由事务 | 检查 | MAM 归档与离线表在同一事务内写入（回滚时同时消失） |
| TC-MSG-025 | S | I2 | T-MSG-004 | 超大 stanza | `store-offline` | 拒绝且不落库 |
| TC-MSG-026 | I | I2 | T-MSG-004 | 进程重启 | 上线取回 | 3 条仍在且按序（持久化） |
| TC-MSG-027 | I | I2 | T-MSG-005 | 10 条归档 | `mam-query` 按 peer 过滤 | 仅返回该 peer 的行 |
| TC-MSG-028 | I | I2 | T-MSG-005 | 时间窗口 | `mam-query` | 窗口外行不返回 |
| TC-MSG-029 | I | I2 | T-MSG-005 | `<max>5</max>` | `mam-result-page` | 恰 5 条 `<result>`，`<fin>` 的 `complete` 按剩余行数正确 |
| TC-MSG-030 | I | I2 | T-MSG-005 | `<before>`/`<after>` | 分页 | 定位正确、无重复无遗漏 |
| TC-MSG-031 | I | I2 | T-MSG-005 | `queryid='q1'` | 查询 | 每条 `<result>` 与 `<fin>` 都回显 `q1` |
| TC-MSG-032 | I | I2 | T-MSG-005 | 空归档 | 查询 | `<fin complete='true'/>`，0 条 `<result>` |
| TC-MSG-033 | S | I2 | T-MSG-005 | 查他人归档 | 查询 | `forbidden/auth` |
| TC-MSG-034 | I | I2 | T-MSG-005 | `rsm-apply` | 检查 | `first`/`last`/`count=10` 精确 |
| TC-MSG-035 | I | I2 | T-MSG-005 | 归档写入 | 检查列 | `direction`∈{`in`,`out`}、`ts` 为 UTC ms、`stanza_id` 唯一 |
| TC-MSG-036 | I | I3 | T-MSG-006 | 两资源开启 Carbons | 一端发消息 | 另一端收到 `<sent>` 副本，内容一致 |
| TC-MSG-037 | I | I3 | T-MSG-006 | 收到消息 | `wrap-received` | 另一资源收到 `<received>` 副本 |
| TC-MSG-038 | I | I3 | T-MSG-006 | `<no-copy/>`、私聊、Carbons 副本 | `should-copy?` | 三者 `#f`（防环） |
| TC-MSG-039 | I | I3 | T-MSG-006 | `<disable/>` | 后续消息 | 不再产生副本 |
| TC-MSG-040 | I | I3 | T-MSG-006 | 多资源 | 投递顺序 | 原消息与副本顺序确定，可 golden 对比 |
| TC-MSG-041 | U | I3 | T-MSG-007 | `<request/>` | 转发 | `<received id='m1'/>` 送达发送者 |
| TC-MSG-042 | U | I3 | T-MSG-007 | `<composing/>`/`<paused/>` | 转发 | 原样送达且无归档、无离线 |
| TC-MSG-043 | S | I3 | T-MSG-007 | 非法 chatstate | 校验 | `bad-request`，不转发 |
| TC-MSG-044 | I | I3 | T-MSG-008 | `<replace id='m1'/>` | `apply-correction` | 归档保留原文 + 更正记录，MAM 返回两条 |
| TC-MSG-045 | I | I3 | T-MSG-008 | `<displayed id='m1'/>` 重复 | 标记 | 幂等，计数不增 |
| TC-MSG-046 | I | I3 | T-MSG-008 | 服务端生成 stanza-id | 归档 | `stanza-id` 为 UUID v7 且 MAM `<result>` 携带 |
| TC-MSG-047 | I | I3 | T-MSG-008 | `<retract id='m1'/>` | 撤回 | 仅本人可撤回；归档 tombstone/删除按配置 |
| TC-MSG-048 | I | I3 | T-MSG-008 | 两次 `<reactions>` toggle | 计数 | 1→0，`message_reactions` 唯一约束生效 |
| TC-MSG-049 | I | I3 | T-MSG-008 | `<reply to=... id=.../>` | 校验 | 有效消息通过，回复链不成环 |
| TC-MSG-050 | I | I3 | T-MSG-008 | EME 密文正文 | `strip-for-search` | 不进入索引，服务端不解密 |
| TC-MSG-051 | I | I3 | T-MSG-008 | 各类增强 | 归档一致性 | 归档与 XMPP 投影一致，无双写不一致 |
| TC-MSG-052 | S | I3 | T-MSG-008 | 跨用户更正/撤回 | 校验 | 均返回 `forbidden`，归档不变 |
| TC-MSG-053 | I | I3 | T-MSG-009 | alice 屏蔽 bob | bob 发消息/presence | 两者都不投递，日志无正文 |
| TC-MSG-054 | I | I3 | T-MSG-009 | 取消屏蔽 | bob 再发 | 恢复投递 |
| TC-MSG-055 | I | I3 | T-MSG-009 | 屏蔽列表推送 | 检查 | alice 的所有资源收到 `blocking` push |
| TC-MSG-056 | I | I5 | T-MSG-010 | `to='bob@remote.example'` | 路由 | 进入 s2s 域队列，入站 `from` 域校验通过 |
| TC-MSG-057 | S | I5 | T-MSG-010 | 入站非授权域 | 路由 | 拒绝并记录安全事件 |
| TC-MSG-058 | I | I5 | T-MSG-010 | 跨域消息 | 归档 | 本地归档仍写入，方向 `out` |
| TC-MSG-059 | I | I8 | T-MSG-011 | 房间 3 人 | 扇出 | 每人 1 条，`from` 为房间占位符 JID |
| TC-MSG-060 | I | I8 | T-MSG-011 | 房间消息 | 历史 | `muc_history` 1 行，stanza_id 唯一 |
| TC-MSG-061 | I | I8 | T-MSG-011 | 历史回放 | 上线加入 | 按配置条数回放，顺序正确 |
| TC-MSG-062 | I | I9 | T-MSG-012 | 离线/在线 + 推送节点 | `push-forward` | 离线 1 次推送；在线 0 次；节点失效后清理 |
| TC-MSG-063 | I | I10 | T-MSG-013 | 保留期 90 天 fake clock | 清理 | 超期归档删除，审计记录存在 |
| TC-MSG-064 | L | I10 | T-MSG-014 | 1 万条路由 | 查指标 | 投递延迟 p99 < 阈值，背压/失败计数与实录一致 |

## PRES

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-PRES-001 | I | I3 | T-PRES-001 | 空 roster | `get-roster` | `<query xmlns='jabber:iq:roster'/>` 且 0 个 `<item>` |
| TC-PRES-002 | I | I3 | T-PRES-001 | `set-roster-item` | 调用 | `roster_items` 1 行，`jid/subscription/ask/groups` 正确 |
| TC-PRES-003 | I | I3 | T-PRES-001 | 修改 item | `roster-version` | 版本号单调递增（整数） |
| TC-PRES-004 | I | I3 | T-PRES-001 | roster push | 检查 | 所有在线资源收到 `<iq type='set'>` push |
| TC-PRES-005 | S | I3 | T-PRES-001 | 越权修改他人 roster | `set-roster-item` | `forbidden/auth` |
| TC-PRES-006 | I | I3 | T-PRES-001 | 删除 item | `get-roster` | 列表为空，版本递增 |
| TC-PRES-007 | U | I3 | T-PRES-002 | `none` + `subscribe` | `handle-subscription` | 状态 `none`+`ask=subscribe`，向对端发 subscribe |
| TC-PRES-008 | U | I3 | T-PRES-002 | `none` + `subscribed` | 调用 | 状态 `from`，发 roster push |
| TC-PRES-009 | U | I3 | T-PRES-002 | `from` + `subscribe` → `subscribed` | 调用 | 双方收敛到 `both`，`ask` 清空 |
| TC-PRES-010 | U | I3 | T-PRES-002 | `both` + `unsubscribe` | 调用 | 状态变 `from`，版本递增 |
| TC-PRES-011 | U | I3 | T-PRES-002 | `both` + `unsubscribed` | 调用 | 状态变 `to`，不再收对端 presence |
| TC-PRES-012 | U | I3 | T-PRES-002 | 全矩阵 4 状态 × 4 动作 | 表驱动遍历 | 16 格结果与状态机定义逐格一致 |
| TC-PRES-013 | U | I3 | T-PRES-002 | 重复 `subscribe` | 调用 | 幂等，不重复发 subscribe |
| TC-PRES-014 | U | I3 | T-PRES-002 | 每次变更 | `roster-version` | 恰好每次 +1 |
| TC-PRES-015 | I | I3 | T-PRES-003 | 3 个联系人 both | `broadcast-presence` | 3 个联系人各收到 1 份 presence |
| TC-PRES-016 | I | I3 | T-PRES-003 | 多资源不同 priority | `aggregate-presence` | 聚合取最高 priority 资源的 `<show>`/`<status>` |
| TC-PRES-017 | I | I3 | T-PRES-003 | `priority-of` | 调用 | 返回整数，缺省为 0 |
| TC-PRES-018 | I | I3 | T-PRES-003 | CSI inactive 联系人 | 广播非关键 presence | 被压制，`<message/>` 仍投递 |
| TC-PRES-019 | I | I3 | T-PRES-003 | 屏蔽联系人 | 广播 | 不投递 |
| TC-PRES-020 | I | I3 | T-PRES-003 | 初始 presence | 服务端 | 向联系人广播可用状态并触发 probe |
| TC-PRES-021 | I | I3 | T-PRES-004 | presence probe / 断线 | 调用 | probe 返回当前状态；断线发 `unavailable` |
| TC-PRES-022 | U | I3 | T-PRES-005 | `disco#info` 服务器节点 | 调用 | 必需 feature 全集存在，身份 `server/im` |
| TC-PRES-023 | U | I3 | T-PRES-005 | `disco#items` | 调用 | 返回已注册服务/房间列表 |
| TC-PRES-024 | S | I3 | T-PRES-005 | 不存在节点 | 调用 | `item-not-found/cancel` |
| TC-PRES-025 | U | I3 | T-PRES-006 | `block-add/remove` | 调用 | `blocks` 增删正确，`block-list` 顺序确定 |
| TC-PRES-026 | U | I3 | T-PRES-006 | 屏蔽推送 | 检查 | 所有资源收到 blocking push |
| TC-PRES-027 | U | I3 | T-PRES-006 | 取消后 | `is-blocked?` | `#f`，presence 与消息恢复 |
| TC-PRES-028 | U | I3 | T-PRES-007 | 已知 ver | `caps-cache-get` | 命中并返回 feature 列表 |
| TC-PRES-029 | U | I3 | T-PRES-007 | 未知/hash 不匹配 ver | `caps-cache-get` | `#f` 并回退 `disco#info` 请求 |
| TC-PRES-030 | U | I3 | T-PRES-007 | 缓存写入 | `caps-cache-put` | `caps_cache` 1 行，重复写入幂等 |
| TC-PRES-031 | U | I3 | T-PRES-008 | `vcard-get/set!` | 调用 | 往返一致，字段白名单外被剔除 |
| TC-PRES-032 | S | I3 | T-PRES-008 | 过大 vCard（>64 KiB） | 调用 | `not-acceptable/modify` |
| TC-PRES-033 | U | I3 | T-PRES-008 | 头像 hash | `vcard->avatar-hash` | 与 XEP-0153 计算一致 |
| TC-PRES-034 | U | I3 | T-PRES-008 | 元数据 PEP 通知 | 检查 | 订阅者收到 `<event>` metadata |
| TC-PRES-035 | U | I3 | T-PRES-009 | 在线/离线/无权限 | `last-activity-for` | `0`/正整数秒/`forbidden` |
| TC-PRES-036 | I | I5 | T-PRES-010 | 跨域订阅 | `broadcast-presence` | 经 s2s 队列扇出，状态机一致 |
| TC-PRES-037 | I | I7 | T-PRES-011 | AP `Accept(Follow)` | 映射 | 双方 roster `subscription=both`，且不再重复建订阅 |
| TC-PRES-038 | I | I8 | T-PRES-012 | PEP 通知 + presence 不可见联系人 | 过滤 | 不可见者 0 条通知，可见者 1 条 |

## S2S

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-S2S-001 | U | I5 | T-S2S-001 | 3 条 SRV（优先级 10/20，权重 0/100） | `resolve-srv` | 按优先级升序、同优先级按权重排序，结果确定 |
| TC-S2S-002 | U | I5 | T-S2S-001 | TTL=300 | `srv-cache` | 缓存命中；fake clock 推进 301s 后失效重查 |
| TC-S2S-003 | U | I5 | T-S2S-001 | 无 SRV | 回退 | A/AAAA + 端口 5269 |
| TC-S2S-004 | U | I5 | T-S2S-001 | `_xmpps-server._tcp` | 解析 | 目标端口 5270 且标记直连 TLS |
| TC-S2S-005 | S | I5 | T-S2S-001 | 超时/畸形 SRV 响应 | 调用 | 重试后回退，不抛未捕获异常 |
| TC-S2S-006 | E | I5 | T-S2S-002 | 远端域 | `connect-domain` | 建立连接并发 `jabber:server` 流头 |
| TC-S2S-007 | E | I5 | T-S2S-002 | 5269 | `starttls-or-direct` | STARTTLS 成功，证书校验通过 |
| TC-S2S-008 | E | I5 | T-S2S-002 | 5270 | `connect-direct-tls` | 直连 TLS 握手成功 |
| TC-S2S-009 | S | I5 | T-S2S-002 | 证书域名不匹配/过期 | 连接 | 拒绝，`audit_log` 记录 |
| TC-S2S-010 | E | I5 | T-S2S-002 | 两次连接同一域 | 检查 | 复用池连接（第二次 TCP 连接数不增） |
| TC-S2S-011 | U | I5 | T-S2S-003 | 池上限 5 | `pool-get/put` | 借还正常；第 6 个被拒或等待，不超限 |
| TC-S2S-012 | U | I5 | T-S2S-003 | 失效连接 | 池 | 被剔除并重建 |
| TC-S2S-013 | U | I5 | T-S2S-003 | 空闲超时 | 池 | 超时连接被关闭，计数正确 |
| TC-S2S-014 | E | I5 | T-S2S-004 | 合法 `<db:verify>` | `db-verify` | `<db:result type='valid'/>` |
| TC-S2S-015 | S | I5 | T-S2S-004 | 非法 key | `db-verify` | `type='invalid'`，不路由后续 stanza |
| TC-S2S-016 | S | I5 | T-S2S-004 | 验证超时 | 调用 | `remote-server-timeout/wait` |
| TC-S2S-017 | U | I5 | T-S2S-004 | `db-key` | 生成 | 不落日志、含域与流 id，可复现验证 |
| TC-S2S-018 | E | I5 | T-S2S-005 | 证书 SAN=remote.example | SASL EXTERNAL | `<success/>`，域与 `from` 一致 |
| TC-S2S-019 | S | I5 | T-S2S-005 | 证书域与流 `from` 不一致 | 调用 | `not-authorized` |
| TC-S2S-020 | U | I5 | T-S2S-005 | 无证书 | 调用 | 机制不广播，不可用 |
| TC-S2S-021 | I | I5 | T-S2S-006 | 同目标域 5 条 | 域队列 | 严格按序投递，不同域并行 |
| TC-S2S-022 | I | I5 | T-S2S-006 | 5xx 连续失败 | 退避 | 序列 1s/2s/4s/8s…（fake clock），上限可配 |
| TC-S2S-023 | I | I5 | T-S2S-006 | 达 max_attempts | 死信 | `jobs` state=`dead`，可从死信恢复 |
| TC-S2S-024 | S | I5 | T-S2S-006 | 单条入站触发 100 条出站 | 防放大 | 被限流策略拦截，出站 ≤ 阈值 |
| TC-S2S-025 | I | I5 | T-S2S-006 | 队列积压 | 指标 | 积压数与 s2s 域队列表行数一致（不引用 AP 投递表） |
| TC-S2S-026 | S | I5 | T-S2S-007 | 入站伪造 `from` | 校验 | 拒绝且 0 条 stanza 被路由 |
| TC-S2S-027 | S | I5 | T-S2S-007 | 未认证入站 stanza | 校验 | 拒绝并记录安全事件 |
| TC-S2S-028 | E | I5 | T-S2S-007 | 合法 Dialback 入站 | 校验 | 通过后才允许 stanza |
| TC-S2S-029 | S | I5 | T-S2S-007 | `to` 非本域 | 校验 | `host-unknown` |
| TC-S2S-030 | E | I5 | T-S2S-008 | 支持 Bidi 对端 | `<bidi/>` | 双向流建立，后续复用同一连接 |
| TC-S2S-031 | U | I5 | T-S2S-009 | 域策略限速 | 调用 | 超限返回 `policy-violation`，计数精确 |
| TC-S2S-032 | U | I5 | T-S2S-009 | 黑名单域 | 调用 | 全部入站/出站被拒 |
| TC-S2S-033 | U | I5 | T-S2S-009 | 白名单优先 | 调用 | 白名单域覆盖黑名单规则 |
| TC-S2S-034 | L | I10 | T-S2S-010 | 两节点池 | 故障转移 | 节点宕机后另一节点接管域队列，消息不丢 |

