# 测试用例库 · 社交与联邦

> 本文是 `docs/EXECUTION-PLAN.md` 所述文档集的一部分，给出 AP / BLOG / FED / BRDG / PSUB / MUC / BOT 七个域的 `TC-*` 用例全集。
> 图例：`U` 单元、`I` 集成、`E` 端到端、`X` 互通、`S` 安全、`L` 负载；迭代 `I1`…`I10`。
> 每条用例的「关联任务」指向 `docs/tasks/03-social.md` 中绑定它的 `T-*`；期望结果一律为精确值、字符串、计数、HTTP 码或 XMPP 错误条件。

## AP

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-AP-001 | U | I6 | T-AP-001 | `make-actor "alice" "localhost"` | `as2->json`→`json->as2` | `type="Person"`、`id="https://localhost/users/alice"`、`preferredUsername="alice"`，往返一致 |
| TC-AP-002 | U | I6 | T-AP-001 | `make-note` | 往返 | `type="Note"`、`attributedTo`、`content`、`published` 齐全 |
| TC-AP-003 | U | I6 | T-AP-001 | 13 种活动/对象类型 | `validate-object` | 全部 `#t`；未知类型 `#f` |
| TC-AP-004 | U | I6 | T-AP-001 | `Create(Note)` | `activity?` | `#t`，`object.type="Note"` |
| TC-AP-005 | U | I6 | T-AP-001 | `Follow`/`Accept`/`Reject`/`Undo` | 编解码 | `object`/`actor` 字段往返一致 |
| TC-AP-006 | U | I6 | T-AP-001 | `Like`/`Announce`/`Delete(Tombstone)`/`Update` | 编解码 | 结构与类型逐一正确 |
| TC-AP-007 | U | I6 | T-AP-001 | `Block`/`Flag`/`Move` | 编解码 | 结构正确，`Flag.object` 为数组 |
| TC-AP-008 | U | I6 | T-AP-001 | 缺 `@context` 的 JSON | `json->as2` | `#f`/抛明确解析错误，不产生部分对象 |
| TC-AP-009 | U | I6 | T-AP-002 | 请求 `(request-target) host date` | `headers-string` | 精确签名串 `(request-target): post /users/alice/inbox\nhost: localhost\ndate: ...` |
| TC-AP-010 | U | I6 | T-AP-002 | body `{"a":1}` | `build-digest` | `SHA-256=<base64(SHA-256(body))>` 与已知答案一致 |
| TC-AP-011 | U | I6 | T-AP-002 | 测试 RSA 密钥 | `sign-request`→`verify-request` | `#t`，`Signature` 含 `keyId`/`algorithm=rsa-sha256`/`headers`/`signature` |
| TC-AP-012 | S | I6 | T-AP-002 | 篡改 body 1 字节 | `verify-request` | `#f`，错误 `bad-digest` |
| TC-AP-013 | S | I6 | T-AP-002 | 篡改 signature | `verify-request` | `#f`，错误 `bad-signature` |
| TC-AP-014 | S | I6 | T-AP-002 | `Date` 偏移 600s（窗口 300s） | `verify-request` | `#f`，错误 `date-out-of-window` |
| TC-AP-015 | U | I6 | T-AP-003 | `acct:alice@localhost` | `parse-resource` | 得 `("alice" "localhost")`；非法前缀返回 `#f` |
| TC-AP-016 | U | I6 | T-AP-003 | 上一步 | `webfinger-response` | JRD `subject="acct:alice@localhost"`，`links` 含 `rel="self"` `type="application/activity+json"` `href="https://localhost/users/alice"` |
| TC-AP-017 | S | I6 | T-AP-003 | 不存在用户 / 缺 `resource` 参数 | 调用 | `404` / `400`，无空 JRD |
| TC-AP-018 | U | I6 | T-AP-004 | 无 | `well-known-nodeinfo` | `links` 含 `rel="http://nodeinfo.diaspora.software/ns/schema/2.1"` |
| TC-AP-019 | U | I6 | T-AP-004 | 无 | `nodeinfo-21` | `version="2.1"`、`software.name="npl-messages"`、`protocols` 含 `"activitypub"`、`usage.users.total` 为整数 |
| TC-AP-020 | U | I6 | T-AP-005 | 3 个 followers | `ordered-collection` | `type="OrderedCollection"`、`totalItems=3`、`first` 为分页 URL |
| TC-AP-021 | U | I6 | T-AP-005 | 10 项 + `max=3` | `collection-page` | `type="OrderedCollectionPage"`、`orderedItems` 3 项、`next`/`prev` 正确 |
| TC-AP-022 | U | I6 | T-AP-005 | 最后一页 | `collection-page` | `next=#f`、`last`/`prev` 存在 |
| TC-AP-023 | U | I6 | T-AP-005 | 空集合 | `ordered-collection` | `totalItems=0`、`first=#f` |
| TC-AP-024 | U | I6 | T-AP-006 | 展开 AS2 JSON | `compact-context` | 得到标准 `@context` 数组（AS2 + security），键被正确压缩 |
| TC-AP-025 | U | I6 | T-AP-006 | 压缩后文档 | `expand-context` | 展开回完整 IRI，与压缩前语义等价 |
| TC-AP-026 | U | I6 | T-AP-006 | 未知 term | 调用 | 保留为完整 IRI，不静默丢弃 |
| TC-AP-027 | U | I6 | T-AP-007 | 键序不同、数值写法不同的等价 JSON | `json->canonical-string` | 两次规范化后字节完全相同（JCS） |
| TC-AP-028 | U | I6 | T-AP-008 | 无 | 生成 Note/Create id | 形如 `https://localhost/users/alice/statuses/<uuid-v7>`，`published` 为 UTC ms 整数派生的 ISO8601 |
| TC-AP-029 | U | I7 | T-AP-009 | RFC 9421 签名基串 | `sign-request` | 与 RFC 9421 向量一致；draft-cavage 头部仍同时存在（过渡期） |
| TC-AP-030 | U | I6 | T-AP-010 | `tests/signature.scm` 已知答案 | 跑签名向量 | 全部逐条通过，密钥与向量文件不含真实私钥 |

## BLOG

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-BLOG-001 | I | I7 | T-BLOG-001 | alice 账号 | `create-post` | `posts` 1 行，`id` UUID v7、`visibility="public"`、`published` UTC ms 整数 |
| TC-BLOG-002 | I | I7 | T-BLOG-001 | 上一步 | `edit-post` | 内容更新、`updated` 递增、`id` 不变，生成 `Update(Note)` 任务 |
| TC-BLOG-003 | I | I7 | T-BLOG-001 | 上一步 | `delete-post` | 状态为 tombstone、`Delete(Tombstone)` 入队，时间线不再返回 |
| TC-BLOG-004 | U | I7 | T-BLOG-001 | 4 种可见性 | `visibility-filter` | `public/unlisted/followers-only/direct` 各自过滤正确 |
| TC-BLOG-005 | S | I7 | T-BLOG-001 | 非作者 | `edit-post`/`delete-post` | 拒绝，返回权限错误，数据不变 |
| TC-BLOG-006 | I | I7 | T-BLOG-001 | 超长正文 | `create-post` | 拒绝且不落库 |
| TC-BLOG-007 | I | I7 | T-BLOG-001 | 事务回滚 | 检查 | `posts` 与 outbox 任务同时回滚，无孤儿活动 |
| TC-BLOG-008 | I | I7 | T-BLOG-002 | 5 帖 | `home-timeline` | 仅关注者+自己的帖，按 ts 降序 |
| TC-BLOG-009 | I | I7 | T-BLOG-002 | 本地/远端帖 | `local-timeline` | 仅本地域帖 |
| TC-BLOG-010 | I | I7 | T-BLOG-002 | 公开本地/远端帖 | `federated-timeline` | 两者都含，仅公开可见性 |
| TC-BLOG-011 | I | I7 | T-BLOG-002 | 20 帖 + 游标 | 分页 | 每页 10 条，无重复无遗漏 |
| TC-BLOG-012 | I | I7 | T-BLOG-002 | 删除帖 | 三个时间线 | 该帖从全部时间线消失 |
| TC-BLOG-013 | I | I7 | T-BLOG-003 | 回复帖 | `reply` | `in_reply_to` 正确，生成 `Create(Note{inReplyTo})` |
| TC-BLOG-014 | I | I7 | T-BLOG-003 | 两次 `like` | `like` | `likes` 1 行（唯一约束），第二次幂等 |
| TC-BLOG-015 | I | I7 | T-BLOG-003 | 两次 `announce` | `announce` | `announces` 1 行，时间线出现 1 次转发 |
| TC-BLOG-016 | I | I7 | T-BLOG-003 | 点赞/转发活动 | 检查 | 生成 `Like`/`Announce` 并投递到原作者 |
| TC-BLOG-017 | S | I7 | T-BLOG-003 | 对仅关注者帖点赞 | `like` | 拒绝，无副作用 |
| TC-BLOG-018 | U | I7 | T-BLOG-004 | `"hello #tag @bob@localhost"` | 抽取 | `post_tags` 1 行 `tag`、`post_mentions` 1 行 `bob@localhost` |
| TC-BLOG-019 | U | I7 | T-BLOG-004 | 两个附件 + alt | 落库 | `post_media` 2 行，`type`/`alt` 正确 |
| TC-BLOG-020 | U | I7 | T-BLOG-004 | 重复标签 | 抽取 | 去重后 1 行 |
| TC-BLOG-021 | S | I7 | T-BLOG-004 | 非法媒体类型 | 落库 | 拒绝，`post_media` 0 行 |
| TC-BLOG-022 | U | I7 | T-BLOG-005 | XEP-0277 规范 `<entry>` | `atom-entry->post`→`post->atom-entry` | `id/title/published/updated/content/link` 逐字段往返一致 |
| TC-BLOG-023 | U | I7 | T-BLOG-005 | 同一 post | 生成 AP 投影 | `content`/`published`/`attachment` 与 Atom 一致 |
| TC-BLOG-024 | U | I7 | T-BLOG-005 | 可见性 → 节点访问模型 | 映射 | 公开→`open`、仅关注者→`presence`/自定义策略，可断言 |
| TC-BLOG-025 | S | I7 | T-BLOG-005 | 缺 `<id>` / 非法时间 | `atom-entry->post` | `bad-request`，`posts` 无新增 |
| TC-BLOG-026 | U | I7 | T-BLOG-006 | 公开帖 | `visibility→to/cc` | `to` 含 `https://www.w3.org/ns/activitystreams#Public`，`cc` 含 followers |
| TC-BLOG-027 | U | I7 | T-BLOG-006 | 仅关注者帖 | 映射 | 不含 `as:Public`，`to` 仅 followers 集合 |
| TC-BLOG-028 | U | I7 | T-BLOG-006 | 回复/标签/附件 | 映射 | `inReplyTo`/`tag`/`attachment` 字段齐全 |
| TC-BLOG-029 | U | I7 | T-BLOG-007 | 删除 | `Delete(Tombstone)` | `object` 为 Tombstone，id 与原帖一致 |
| TC-BLOG-030 | U | I7 | T-BLOG-007 | 编辑 | `Update(Note)` | `object` 为更新后 Note，`updated` 递增，本地归档一致 |

## FED

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-FED-001 | E | I6 | T-FED-001 | 服务启动 | `GET /users/alice` `Accept: application/activity+json` | 200、`Content-Type: application/activity+json`、`type="Person"` |
| TC-FED-002 | E | I6 | T-FED-001 | 同上 `Accept: text/html` | 请求 | 200 `text/html`，含用户名，不含私钥 |
| TC-FED-003 | E | I6 | T-FED-001 | 无 | 检查 Actor 字段 | `id/inbox/outbox/followers/following/publicKey/preferredUsername` 齐全 |
| TC-FED-004 | E | I6 | T-FED-001 | 不存在用户 | `GET /users/nope` | 404 |
| TC-FED-005 | E | I6 | T-FED-001 | 无 | 检查 `publicKey` | `id`/`owner`/`publicKeyPem` 与 `actor_keys` 一致 |
| TC-FED-006 | E | I6 | T-FED-002 | 无 | `GET /.well-known/webfinger?resource=acct:alice@localhost` | 200 `application/jrd+json`，`subject` 与 `self` 链接正确 |
| TC-FED-007 | E | I6 | T-FED-002 | 无 | `GET /.well-known/nodeinfo`、`/nodeinfo/2.1` | 200，2.1 结构正确 |
| TC-FED-008 | E | I6 | T-FED-002 | 缺 `resource` | 请求 | 400 |
| TC-FED-009 | E | I6 | T-FED-003 | 合法签名 `Follow` | `POST /users/alice/inbox` | 201/202；`ap_activities` 1 行；生成 `Accept` 入队 |
| TC-FED-010 | S | I6 | T-FED-003 | 篡改 body | 请求 | 401，`ap_activities` 0 行、无副作用 |
| TC-FED-011 | S | I6 | T-FED-003 | Date 超窗 600s | 请求 | 401 `date-out-of-window` |
| TC-FED-012 | S | I6 | T-FED-003 | 签名 `keyId` 域与活动 `actor` 域不一致 | 请求 | 401 `domain-mismatch` |
| TC-FED-013 | S | I6 | T-FED-003 | 重复活动 id | 第二次 POST | 去重丢弃，`ap_activities` 仍 1 行，无第二个 `Accept` |
| TC-FED-014 | S | I6 | T-FED-003 | 超限请求频率 | 连续 100 次 | 第 N 次起 429 且含 `Retry-After` |
| TC-FED-015 | I | I6 | T-FED-003 | 验签通过/失败 | 检查顺序 | 副作用仅在验签通过后产生（事务+入队原子） |
| TC-FED-016 | I | I6 | T-FED-003 | 事务失败 | 检查 | 活动与副作用同时回滚，无外部可见 |
| TC-FED-017 | U | I6 | T-FED-004 | `Follow` 目标 | 生成 | `type="Follow"`、`actor`/`object` 正确、id 为本地 URI |
| TC-FED-018 | U | I6 | T-FED-004 | `Accept`/`Reject`/`Undo` | 生成 | 结构正确，`object` 引用原活动 id |
| TC-FED-019 | U | I6 | T-FED-004 | `Create(Note)` | 生成 | `object` 为 Note，`to`/`cc` 按可见性 |
| TC-FED-020 | U | I6 | T-FED-004 | `Update`/`Delete`/`Like`/`Announce` | 生成 | 类型与 object 引用逐一正确 |
| TC-FED-021 | I | I6 | T-FED-004 | `follows` 表 | 检查 | 作为 AP 联邦规范数据，状态与活动一致 |
| TC-FED-022 | E | I6 | T-FED-005 | 3 个 follower | `GET /users/alice/followers` | `OrderedCollection`、`totalItems=3` |
| TC-FED-023 | E | I6 | T-FED-005 | `?page=1` | 请求 | `OrderedCollectionPage`，`first/next/last/prev` 正确 |
| TC-FED-024 | E | I6 | T-FED-005 | `GET /users/alice/outbox` | 请求 | 仅公开活动，`totalItems` 与实际一致 |
| TC-FED-025 | E | I6 | T-FED-005 | `/collections/featured` | 请求 | 200，结构为 OrderedCollection |
| TC-FED-026 | I | I6 | T-FED-006 | 远端 Actor URL | 首次抓取 | `remote_actors` 1 行，含 `inbox`/`sharedInbox`/公钥 |
| TC-FED-027 | I | I6 | T-FED-006 | 二次请求 | 检查 | 命中缓存，fake fetch 计数仍为 1 |
| TC-FED-028 | I | I6 | T-FED-006 | TTL 过期 | 刷新 | 回源一次，`fetched_at` 更新 |
| TC-FED-029 | E | I6 | T-FED-006 | `/objects/{id}`、`/users/alice/statuses/{id}` | 请求 | 200 且对象 id 与路径一致；不存在 404 |
| TC-FED-030 | E | I6 | T-FED-007 | `POST /inbox` 共享投递 | 请求 | 按 `to`/`cc` 扇出到目标用户，不只落首个 |
| TC-FED-031 | I | I7 | T-FED-008 | 3 个目标域、每域 2 条 | 投递 | 同一域内严格顺序、不同域并行，共 3 个队列 |
| TC-FED-032 | I | I7 | T-FED-008 | 429 + `Retry-After: 30` | 投递 | 下次 run_at ≥ now+30s，不立即重试 |
| TC-FED-033 | I | I7 | T-FED-008 | 5xx | 投递 | 指数退避+抖动，序列 1s/2s/4s…（fake clock） |
| TC-FED-034 | S | I7 | T-FED-008 | 404/410 | 投递 | 远端 Actor 标记失效，停止向该目标投递 |
| TC-FED-035 | S | I7 | T-FED-008 | 永久 4xx | 投递 | 进死信，`dead-letter-list` 可见 |
| TC-FED-036 | I | I7 | T-FED-008 | 公开帖 + 3 followers | 投递 | 按域聚合后目标集合数最少（共享 inbox 合并） |
| TC-FED-037 | I | I7 | T-FED-008 | 仅关注者帖 | 投递 | 不含 `as:Public`，仅 followers inbox |
| TC-FED-038 | I | I7 | T-FED-008 | 提及远端用户 | 投递 | 目标集合含被提及者 inbox |
| TC-FED-039 | I | I7 | T-FED-008 | 出站事务 | 检查 | 业务表 + outbox 行同事务提交，提交后 worker 才认领 |
| TC-FED-040 | I | I7 | T-FED-008 | 投递成功 | 检查 | `ap_deliveries` state=`done`，attempts 精确 |
| TC-FED-041 | U | I7 | T-FED-009 | 出站请求 | `sign-request` | `Signature`/`Digest`/`Date` 头齐全，`keyId` 可解析到 `publicKey` |
| TC-FED-042 | U | I7 | T-FED-009 | body | `Digest` | `SHA-256=` 值与 body 哈希一致 |
| TC-FED-043 | S | I7 | T-FED-009 | 篡改后重发 | 对端验签 | `#f` |
| TC-FED-044 | U | I7 | T-FED-009 | 密钥轮换 | 出站签名 | 使用新 `keyId`，旧公钥在兼容窗口仍可验签 |
| TC-FED-045 | I | I7 | T-FED-010 | 同一 activity id 两次 | 入库 | `ap_activities` 1 行（唯一约束），无重复副作用 |
| TC-FED-046 | I | I7 | T-FED-010 | 同一投递任务重放 | worker | 副作用只发生一次（幂等键） |
| TC-FED-047 | I | I7 | T-FED-010 | 并发 10 个相同 id | 入库 | 仅 1 行，无未捕获异常 |
| TC-FED-048 | U | I7 | T-FED-011 | `<script>alert(1)</script><p>hi</p>` | `sanitize-html` | 输出 `<p>hi</p>`，无脚本/事件属性 |
| TC-FED-049 | U | I7 | T-FED-011 | `contentMap` 多语言 | 校验 | 保留合法语言键，净化后内容一致 |
| TC-FED-050 | S | I7 | T-FED-011 | 伪装扩展名的脚本/超大媒体 | 校验 | magic bytes 与大小上限拒绝 |
| TC-FED-051 | E | I7 | T-FED-012 | `/media/{id}` | 请求 | 200 且 `Content-Type` 与存储类型一致 |
| TC-FED-052 | E | I7 | T-FED-012 | `/upload` | 上传 | 200 且 `uploads` 1 行；私网 URL 媒体代理被拒 |
| TC-FED-053 | I | I7 | T-FED-012 | 缓存命中 | 检查 | `media_fetch_cache` 命中，无重复出站抓取 |
| TC-FED-054 | I | I7 | T-FED-013 | 举报 | 落库 | `reports` 1 行，`state="open"` |
| TC-FED-055 | I | I7 | T-FED-013 | 域黑名单/白名单 | 检查 | 黑名单域入站被拒，白名单优先 |
| TC-FED-056 | I | I7 | T-FED-013 | 审核动作 | 检查 | 状态变为 `resolved`，`audit_log` 有记录 |
| TC-FED-057 | I | I7 | T-FED-013 | 死信 | 告警事件 | 产生 1 条死信告警事件记录（目标域、任务 id、原因），计数 +1；不含正文。告警通道、去重窗口与 hook 由 I10 的 `T-TELE-008` 交付并在 `TC-TELE-029` 断言 |
| TC-FED-058 | I | I7 | T-FED-014 | 连续 10 次失败 | 熔断 | 域进入熔断，恢复探测成功后解除 |
| TC-FED-059 | I | I10 | T-FED-015 | 一次投递 | 审计 | 记录目标/结果/耗时，不含正文 |
| TC-FED-060 | I | I10 | T-FED-015 | 失败投递 | 审计 | 记录状态码与退避值，可查询 |

## BRDG

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-BRDG-001 | U | I7 | T-BRDG-001 | 无 | `bridge-rules` | 恰 11 条规则，键与 `IMPLEMENTATION.md` §1.5 逐一相同 |
| TC-BRDG-002 | U | I7 | T-BRDG-001 | 首项规则 | 取值 | `(follow-remote-same-software . roster-subscription-both)` |
| TC-BRDG-003 | U | I7 | T-BRDG-001 | 规则表 | 检查 | `post-public→create-note-as-public` 等 11 项全部存在 |
| TC-BRDG-004 | U | I7 | T-BRDG-002 | XEP-0277 Atom 发帖 | `bridge-translate` | 生成 `Create(Note)`，内容/时间/可见性一致 |
| TC-BRDG-005 | U | I7 | T-BRDG-002 | AP `Create(Note)` | 反向翻译 | 生成 Atom `<entry>` 与 XMPP 消息，正文一致 |
| TC-BRDG-006 | U | I7 | T-BRDG-002 | 回复 | 翻译 | `inReplyTo`/`<link rel="in-reply-to">` 双向正确 |
| TC-BRDG-007 | U | I7 | T-BRDG-002 | 点赞/转发 | 翻译 | 分别生成 `Like`/`Announce` 与 XMPP reactions/引用事件 |
| TC-BRDG-008 | U | I7 | T-BRDG-002 | 撤回/编辑 | 翻译 | `Delete(Tombstone)`/`Update(Note)` 与 XEP-0424/0308 对应 |
| TC-BRDG-009 | U | I7 | T-BRDG-002 | 媒体 | 翻译 | `Document`/`Image` 附件 ↔ PEP 媒体引用一致 |
| TC-BRDG-010 | U | I7 | T-BRDG-002 | 未知事件类型 | 调用 | 返回可断言的 `#f`/`unsupported`，不崩溃 |
| TC-BRDG-011 | I | I7 | T-BRDG-003 | 一条帖子 | `id_map` | 1 行，`xmpp_id` 与 `ap_uri` 双向唯一 |
| TC-BRDG-012 | I | I7 | T-BRDG-003 | 重复翻译同一事件 | 检查 | 不产生第二个对象，映射仍 1 行 |
| TC-BRDG-013 | I | I7 | T-BRDG-003 | 反查 | 通过 ap_uri 查 xmpp_id | 返回原 XMPP id，往返一致 |
| TC-BRDG-014 | I | I7 | T-BRDG-003 | 缺失映射 | 调用 | 返回 `#f`，不猜测生成 |
| TC-BRDG-015 | I | I7 | T-BRDG-004 | 同软件远端 `Follow`→`Accept` | 映射 | `follows` 与双方 roster `subscription=both` |
| TC-BRDG-016 | I | I7 | T-BRDG-004 | 纯 AP 远端用户 | 映射 | 只作微博联系人，s2s 连接计数 0 |
| TC-BRDG-017 | I | I7 | T-BRDG-004 | 纯 XMPP 远端用户 | 映射 | 只维护 roster，不生成 AP Follow |
| TC-BRDG-018 | I | I7 | T-BRDG-004 | `Undo(Follow)` | 映射 | 取关后 roster 订阅状态正确回退 |
| TC-BRDG-019 | I | I7 | T-BRDG-004 | 重复 `Accept` | 映射 | 幂等，roster 版本不重复递增 |
| TC-BRDG-020 | I | I7 | T-BRDG-005 | 本地生成的 AP 活动 | 观察本地 XMPP 会话 | 0 条回灌消息，防回环计数 +1 |
| TC-BRDG-021 | I | I7 | T-BRDG-005 | 远端活动指向本地 outbox 对象 | 检查 | 不回灌自身 outbox，无重复 `Create` |
| TC-BRDG-022 | I | I7 | T-BRDG-005 | 双向同步 3 轮 | 检查 | 每轮对象数不变，无指数放大 |
| TC-BRDG-023 | I | I7 | T-BRDG-006 | 翻译失败/投递失败 | 补偿 | 幂等重放后状态一致，无重复帖子 |
| TC-BRDG-024 | I | I7 | T-BRDG-006 | 死信恢复后 | 重放 | 桥接结果一致，映射无重复 |
| TC-BRDG-025 | L | I10 | T-BRDG-007 | 1000 次翻译 | 指标 | 成功/失败/回环拦截计数与实录一致 |

## PSUB

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-PSUB-001 | I | I8 | T-PSUB-001 | 无 | `node-create` | `pubsub_nodes` 1 行，默认 `access_model="open"` |
| TC-PSUB-002 | I | I8 | T-PSUB-001 | 重复节点 | `node-create` | `conflict/cancel` |
| TC-PSUB-003 | S | I8 | T-PSUB-001 | 非 owner | `node-delete` | `forbidden/auth` |
| TC-PSUB-004 | U | I8 | T-PSUB-001 | 5 种访问模型 | 创建/读取 | 逐项与 `pubsub_node_config` 一致 |
| TC-PSUB-005 | U | I8 | T-PSUB-001 | `affiliation-set` | 调用 | owner/publisher/member/outcast/none 落库正确 |
| TC-PSUB-006 | U | I8 | T-PSUB-001 | 配置项读写 | 调用 | 键值往返一致 |
| TC-PSUB-007 | S | I8 | T-PSUB-001 | 不存在节点 | 各种操作 | `item-not-found/cancel` |
| TC-PSUB-008 | I | I8 | T-PSUB-002 | `subscribe` | 调用 | `pubsub_subscriptions` 1 行，state=`subscribed`，回执成功 |
| TC-PSUB-009 | I | I8 | T-PSUB-002 | `unsubscribe` | 调用 | 行被清，后续无通知 |
| TC-PSUB-010 | I | I8 | T-PSUB-002 | 重复订阅 | 调用 | 幂等，1 行 |
| TC-PSUB-011 | S | I8 | T-PSUB-002 | whitelist 节点非白名单订阅 | 调用 | `forbidden/auth` |
| TC-PSUB-012 | I | I8 | T-PSUB-003 | `publish` | 调用 | `pubsub_items` 1 行，item_id 与 payload 一致 |
| TC-PSUB-013 | I | I8 | T-PSUB-003 | 2 订阅者+1 非订阅者 | `notify-fanout` | 仅 2 个订阅者收到 `<event>` |
| TC-PSUB-014 | I | I8 | T-PSUB-003 | 10 条目 + `<max>3</max>` | `items-query` | 3 条、RSM `first`/`last`/`count=10` |
| TC-PSUB-015 | I | I8 | T-PSUB-003 | 指定 item id | 查询 | 返回该条目；不存在 `item-not-found` |
| TC-PSUB-016 | S | I8 | T-PSUB-003 | 非 publisher | `publish` | `forbidden/auth` |
| TC-PSUB-017 | I | I8 | T-PSUB-003 | persist-items=false | 配置 | 不落 `pubsub_items`，仍扇出通知 |
| TC-PSUB-018 | I | I8 | T-PSUB-004 | 首次 PEP 发布 | `pep-auto-create` | 自动建账号节点并发布成功 |
| TC-PSUB-019 | I | I8 | T-PSUB-004 | 再次发布 | 检查 | 不重复建节点 |
| TC-PSUB-020 | I | I8 | T-PSUB-004 | presence 可见/不可见联系人 | `pep-presence-filter` | 可见者收到通知，不可见者 0 条 |
| TC-PSUB-021 | I | I8 | T-PSUB-004 | 订阅者但 presence 不可见 | 过滤 | 不通知（presence 优先） |
| TC-PSUB-022 | I | I8 | T-PSUB-004 | 通知内容 | 检查 | 含 `<items node=...>` 与正确 item id |
| TC-PSUB-023 | I | I8 | T-PSUB-005 | alice/bob 各写私有数据 | `private-get/set` | 互相不可见，各自读回一致 |
| TC-PSUB-024 | S | I8 | T-PSUB-005 | 越权读他人私有数据 | 调用 | `forbidden/auth` |
| TC-PSUB-025 | U | I8 | T-PSUB-005 | XEP-0223 命名空间 | 检查 | `jabber:iq:private` 正确 |
| TC-PSUB-026 | I | I8 | T-PSUB-006 | `bookmarks-get/set` | 调用 | `bookmarks` 行正确，`autojoin` 为 0/1 |
| TC-PSUB-027 | I | I8 | T-PSUB-006 | 书签变更 | 同步 | PEP 通知送达所有资源 |
| TC-PSUB-028 | S | I8 | T-PSUB-006 | 越权改他人书签 | 调用 | `forbidden/auth` |
| TC-PSUB-029 | U | I8 | T-PSUB-007 | 5 访问模型 × 5 归属 | 表驱动 | 25 格发布/订阅权限与规范逐格一致 |
| TC-PSUB-030 | U | I8 | T-PSUB-007 | outcast | 操作 | 发布与订阅均 `forbidden` |
| TC-PSUB-031 | U | I8 | T-PSUB-007 | presence 模型 | 操作 | 仅 presence 可见者可订阅 |
| TC-PSUB-032 | U | I8 | T-PSUB-007 | owners 模型 | 操作 | 仅 owner 可发布/配置 |
| TC-PSUB-033 | I | I8 | T-PSUB-008 | 同一事件重复扇出 | 检查 | 每个订阅者恰 1 条通知 |
| TC-PSUB-034 | I | I8 | T-PSUB-008 | 10 次连续发布 | 检查 | 通知顺序与发布顺序一致 |
| TC-PSUB-035 | I | I8 | T-PSUB-008 | 订阅后取消 | 检查 | 取消后 0 条通知 |

## MUC

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-MUC-001 | I | I8 | T-MUC-001 | 无 | `room-create` | `muc_rooms` 1 行，默认配置为持久/非匿名/半开放 |
| TC-MUC-002 | I | I8 | T-MUC-001 | `configure` | 调用 | `muc_room_config` 键值与提交表单一致 |
| TC-MUC-003 | I | I8 | T-MUC-001 | `destroy` | 调用 | 房间及关联行清理，disco#items 不再出现 |
| TC-MUC-004 | S | I8 | T-MUC-001 | 密码房间错误密码 | join | `not-authorized/auth` |
| TC-MUC-005 | I | I8 | T-MUC-001 | disco#items | 请求 | 房间列表含该房间 JID |
| TC-MUC-006 | S | I8 | T-MUC-001 | 非 owner | `configure`/`destroy` | `forbidden/auth` |
| TC-MUC-007 | I | I8 | T-MUC-002 | 3 用户加入 | `occupant-join` | 每人收到其它 2 人 presence 占位符，首个含 status 110/201 |
| TC-MUC-008 | I | I8 | T-MUC-002 | 昵称冲突 | join | `conflict/cancel` |
| TC-MUC-009 | I | I8 | T-MUC-002 | 占位符 JID | 检查 | 形如 `room@conference.localhost/nick`，不含真 JID（非匿名房间对 moderator 可见） |
| TC-MUC-010 | I | I8 | T-MUC-002 | `occupant-leave` | 调用 | 其它人收到 `unavailable` presence |
| TC-MUC-011 | I | I8 | T-MUC-002 | 历史 20 条 + `maxstanzas=5` | `history-replay` | 恰 5 条，顺序正确 |
| TC-MUC-012 | I | I8 | T-MUC-002 | 新加入者 | 检查 | 收到 self-presence 后再收历史 |
| TC-MUC-013 | U | I8 | T-MUC-003 | 4 角色 × 5 归属 | 迁移表 | 20 格结果与 XEP-0045 权限表逐格一致 |
| TC-MUC-014 | I | I8 | T-MUC-003 | visitor | 发 groupchat 消息 | `forbidden/auth` |
| TC-MUC-015 | I | I8 | T-MUC-003 | moderator 提升 participant→moderator | 检查 | 权限生效，其余人收到角色变更 presence |
| TC-MUC-016 | I | I8 | T-MUC-003 | `kick` | 调用 | 被踢者收到 status 307，占位符释放 |
| TC-MUC-017 | I | I8 | T-MUC-003 | `ban` 后重入 | join | `forbidden/auth`，`muc_affiliations` 仍 outcast |
| TC-MUC-018 | U | I8 | T-MUC-003 | owner/admin/member/outcast/none | 归属 | 5 种归属读写正确 |
| TC-MUC-019 | S | I8 | T-MUC-003 | 非 admin 踢人/封禁 | 调用 | `forbidden/auth` |
| TC-MUC-020 | I | I8 | T-MUC-003 | 角色降级 | 检查 | 降级后发言被拒 |
| TC-MUC-021 | I | I8 | T-MUC-004 | 20 条历史 | MUC-MAM 成员查询 | 返回 20 条，RSM 分页正确 |
| TC-MUC-022 | S | I8 | T-MUC-004 | 非成员查询 | 调用 | `forbidden/auth` |
| TC-MUC-023 | I | I8 | T-MUC-004 | `maxchars` 限制 | 回放 | 字节数不超上限 |
| TC-MUC-024 | I | I8 | T-MUC-004 | 历史归档 | 检查 | `muc_history` 每行 stanza_id 唯一、ts 为 UTC ms |
| TC-MUC-025 | I | I8 | T-MUC-004 | 退出后重入 | 回放 | 不重复收到已读历史（按配置） |
| TC-MUC-026 | I | I8 | T-MUC-005 | XEP-0249 直接邀请 | `invite-send` | 被邀请者收到 `<x xmlns='jabber:x:conference'/>`，`muc_invites` 1 行 |
| TC-MUC-027 | I | I8 | T-MUC-005 | 中介邀请 | 调用 | 房间转发 `<message><x xmlns='http://jabber.org/protocol/muc#user'><invite/></x></message>` |
| TC-MUC-028 | S | I8 | T-MUC-005 | 非成员邀请到成员-only 房间 | 调用 | `forbidden/auth` |
| TC-MUC-029 | I | I8 | T-MUC-006 | 半匿名房间 | 检查 | 普通成员只见占位符，moderator 可见真 JID |
| TC-MUC-030 | I | I8 | T-MUC-006 | XEP-0421 占位符 | 检查 | 占位符稳定且与账号无关联 |
| TC-MUC-031 | S | I8 | T-MUC-006 | 占位符反查真 JID | 调用 | 普通成员 `forbidden` |
| TC-MUC-032 | I | I8 | T-MUC-007 | moderator 审核删除 | 调用 | 消息被 tombstone 替换并附原因与 `retract` 标记 |
| TC-MUC-033 | S | I8 | T-MUC-007 | 普通成员审核删除 | 调用 | `forbidden/auth`，历史不变 |
| TC-MUC-034 | I | I8 | T-MUC-007 | 审核通知 | 检查 | 房间成员收到 XEP-0425 审核消息 |
| TC-MUC-035 | I | I8 | T-MUC-007 | 删除后查 MAM | 查询 | 返回 tombstone 而非原正文 |
| TC-MUC-036 | I | I8 | T-MUC-008 | 最后一人离开临时房间 | 检查 | 房间与历史清理 |
| TC-MUC-037 | I | I8 | T-MUC-008 | `destroy` 后 | 检查 | 占位符/邀请/订阅/历史全清，无孤儿行 |
| TC-MUC-038 | S | I10 | T-MUC-009 | 房间数/成员数超限 | 创建/加入 | `resource-constraint/wait` |
| TC-MUC-039 | I | I10 | T-MUC-009 | 配额配置 | 读写 | 值生效，超额精确拒绝 |
| TC-MUC-040 | L | I10 | T-MUC-009 | 100 房间 × 50 人 | 压测 | 通知延迟 p99 < 阈值，无丢通知 |

## BOT

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-BOT-001 | I | I9 | T-BOT-001 | 订阅消息事件 | 发 1 条消息 | bot 收到 1 次事件，含 `from`/`body`/`id` |
| TC-BOT-002 | I | I9 | T-BOT-001 | 订阅 MUC/PubSub/AP 提及 | 各触发 1 次 | 4 类事件分别到达，计数精确 |
| TC-BOT-003 | I | I9 | T-BOT-001 | 取消订阅 | 再发消息 | 0 次事件 |
| TC-BOT-004 | I | I9 | T-BOT-001 | 事件重放 | 重复投递同一事件 | 幂等，只处理一次 |
| TC-BOT-005 | I | I9 | T-BOT-002 | 受限动作 `send-message` | 有权限 bot 调用 | 消息送达，动作有审计记录 |
| TC-BOT-006 | S | I9 | T-BOT-002 | 无 `post` 权限 | `create-post` | 权限拒绝，无副作用 |
| TC-BOT-007 | S | I9 | T-BOT-002 | 无 `follow` 权限 | `follow` | 权限拒绝 |
| TC-BOT-008 | I | I9 | T-BOT-002 | `reply`/`like`/`announce` | 调用 | 三类动作分别生效且幂等 |
| TC-BOT-009 | S | I9 | T-BOT-002 | 伪造他人身份发消息 | 调用 | `forbidden`，`from` 不被冒用 |
| TC-BOT-010 | I | I9 | T-BOT-002 | 动作参数缺失 | 调用 | `bad-request`，无副作用 |
| TC-BOT-011 | E | I9 | T-BOT-003 | 组件端口 | XEP-0114 握手 | `<handshake>` 校验通过，返回空 `<handshake/>` |
| TC-BOT-012 | S | I9 | T-BOT-003 | 错误 handshake | 调用 | 流错误 `not-authorized` 并断开 |
| TC-BOT-013 | E | I9 | T-BOT-003 | 组件命名空间 | 发 stanza | 组件域 stanza 正常路由，不进入用户命名空间 |
| TC-BOT-014 | S | I9 | T-BOT-003 | 组件伪装用户 JID | 调用 | 拒绝并记录安全事件 |
| TC-BOT-015 | U | I9 | T-BOT-004 | 动作速率上限 | 连续调用 | 超限返回 `resource-constraint/wait` |
| TC-BOT-016 | U | I9 | T-BOT-004 | 配额 | 检查 | 配额扣减精确，超限 0 动作 |
| TC-BOT-017 | U | I9 | T-BOT-004 | 窗口过期（fake clock） | 再调用 | 恢复允许 |
| TC-BOT-018 | E | I9 | T-BOT-005 | `examples/echo-bot.scm` | alice 发 `ping` | 收到 `ping` 回显，动作审计 1 行 |
| TC-BOT-019 | I | I10 | T-BOT-006 | 100 次 bot 动作 | 查审计 | 100 行审计，含 actor/action/target/ts |
| TC-BOT-020 | S | I10 | T-BOT-006 | 组件与用户命名空间互访 | 调用 | 隔离生效，无越权 |
