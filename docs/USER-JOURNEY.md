# npl-messages 完整 User Journey（穷尽版）

> 本文是 `docs/IMPLEMENTATION.md` 与 `docs/XMPP-DETAIL.md` 的**场景化映射**：
> 每个角色、每个场景、每一步动作 → 系统行为 → 对应文件/函数 → 验证用例。
> 覆盖成功路径与主要失败分支。未列出步骤的功能不得标记完成。
> J1–J13 到 `TC-*` 用例的逐行追溯见 `docs/TRACEABILITY.md` §3；字节级 E2E 场景见 `docs/tests/04-e2e-scenarios.md`。

角色：
- `OP` 运维/管理员
- `U` 本地 XMPP 用户
- `R` 远端 XMPP 用户/服务器
- `F` Fediverse 用户/实例
- `B` Bot/组件运维

---

## J1. 运维：从零部署到服务可用

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 准备配置 S 表达式 `config.scm` | 配置含 domain、db、xmpp、http、log | `lib/messages/config.sld` `config-from-alist` | `tests/config.scm` |
| 2 | 用环境变量覆盖敏感项 | `MESSAGES_DB_DSN` 等覆盖 | `env-apply!` / `env-over!` | `tests/config.scm`（TODO 环境变量用例） |
| 3 | `npl pkg resolve` | 解析依赖、写 `package.lock` | `package.meta` | `npl pkg check` |
| 4 | `npl run messages doctor` | 校验配置/crypto/TLS/SQLite/DB/迁移版本 | `app.sld` `cmd-doctor` | 实跑输出 7 项 OK |
| 5 | `npl run messages migrate` | 执行 4 个迁移，写版本表 | `storage/db.sld` `migrate!` | `tests/migrations.scm` |
| 6 | `npl run messages serve` | 启动 HTTP 服务，监听 http-host:port | `app.sld` `cmd-serve` / `http-serve` | `scripts/run-server-test.sh` |
| 7 | 访问 `/healthz` `/readyz` `/metrics` | 返回状态与指标 | `make-handler` | 同上，实测 200 |
| 8 | 配置 PostgreSQL | 注册驱动并用 libpq 连接 | `dbi-postgresql/driver.sld` `register-postgresql-driver!` | `tests/postgres.scm`（TODO） |
| 9 | 证书热重载 | 新连接使用新证书 | `encryption/tls-policy.sld` `reload-certs!` | `tests/tls-policy.scm`（TODO） |

失败分支：
- 配置缺 domain → `config-valid?` 失败 → `run-app` 输出错误、退出码 1。
- DB 不可达 → `doctor` DB 项 FAIL；`migrate` 抛错退出非 0。
- libpq 缺失 → `postgresql-available?` 为 #f，open 抛明确错误（当前桩行为）。

---

## J2. 用户：注册与登录（c2s）

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 客户端 TCP 连接 5222 | 监听器 accept，创建会话 | `connection/c2s.sld` `start-listener`/`accept-loop` | `tests/c2s.scm` |
| 2 | 服务端发流头 | 校验 `to`/`version`/命名空间 | `xmpp/xmlstream.sld` `stream-open` | `tests/xmlstream.scm` `stream-open-valid` |
| 3 | 广播 STARTTLS（required） | `stream-features.sld` `features-for 'pre-tls` | `tests/features.scm` |
| 4 | 客户端发 `<starttls/>` | 回 `<proceed/>`，切异步 TLS 引擎 | `c2s.sld` `do-starttls` | `tests/starttls.scm` |
| 5 | TLS 握手成功 | `reset-parser!`，重新发流头 | `xmlstream.sld` `reset-parser!` | 同上 |
| 6 | 广播 SASL mechanisms | 按优先级与 CB 能力 | `xmpp/sasl.sld` `advertise-sasl` | `tests/sasl.scm` |
| 7 | 客户端 SCRAM-SHA-256-PLUS 认证 | 取通道绑定、验证 proof | `xmpp/scram.sld` `scram-server-first/final`、`verify-stored-key` | RFC 5802/7677 向量 |
| 8 | 认证成功 | `<success/>`，进入 post-sasl | `sasl.sld` `sasl-step` | 同上 |
| 9 | 资源绑定 | `<bind/>` → full JID | `xmpp/bind.sld` `bind-request/result` | `tests/bind.scm` |
| 10 | 会话上线 | 注册到 session registry | `session/registry.sld` `register-session` | `tests/registry.scm` |
| 11 | 开启 SM / Carbons / CSI | 记录 SM 序号、开启 Carbon 副本 | `xmpp/sm.sld`、`messaging/carbons.sld`、`xmpp/xep/csi.sld` | 各 XEP 用例 |

失败分支：
- 非 TLS 下 SASL → 流错误 `policy-violation`。
- 未知用户名/错误口令 → `not-authorized`，耗时相近。
- 资源冲突 → `conflict`（`reject` 策略）或覆盖（`override`）。
- DTD/超大 stanza/非法 UTF-8 → 流错误并断开。

---

## J3. 用户：好友与 presence

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 取 roster | 读 `roster_items` | `presence/roster.sld` `get-roster` | `tests/roster.scm` |
| 2 | 添加好友 `<iq type=set>` | 写 item、发 subscribe | `set-roster-item`、`handle-subscription` | 订阅状态机 `none→to→from→both` |
| 3 | 对方接受 | 更新 subscription=both，写 `roster_versions` | `roster-version` | 同上 |
| 4 | 发初始 presence | 广播给联系人 | `presence/broadcast.sld` `broadcast-presence` | 多资源聚合 |
| 5 | 修改优先级 | 重新计算路由目标 | `session/registry.sld` `set-presence-priority` | 优先级路由 |
| 6 | 屏蔽用户 | 写 `blocks`，不再投递 | `presence/blocking.sld` `block-add` | 屏蔽/取消 |
| 7 | 查 Last Activity / Time / Version | 返回对应 IQ | `xmpp/xep/last-activity.sld` 等 | 各 XEP 用例 |
| 8 | 更新头像 | 写 PEP 节点、发元数据 | `presence/avatar.sld` | hash 一致 |

---

## J4. 用户：收发消息、离线与归档

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 发 message 给在线好友 | RFC 6121 路由，投最高优先级资源 | `messaging/router.sld` `route-message` | 多资源只投最高 |
| 2 | 多条资源在线 | 按 priority 排序 | `priority-of` | 同上 |
| 3 | 对方离线 | 写 `offline_messages` + `archive_messages` | `messaging/offline.sld` `store-offline` | 离线写入与延迟戳 |
| 4 | 对方上线 | 按序投递离线、清表 | `fetch-offline` | 上线投递 |
| 5 | 查询 MAM | 按时间/对端过滤 + RSM 分页 | `messaging/mam.sld` `mam-query`、`rsm-apply` | `mam-result-page` 分页边界 |
| 6 | 开启 Carbons | 另一资源收到 `<sent/>`/`<received/>` | `carbons.sld` `wrap-sent/received` | `no-copy` 不复制、防环 |
| 7 | 请求回执 | 收到 `<received/>` | `receipts.sld` | XEP-0184 用例 |
| 8 | 发聊天状态 | `composing/paused/...` | `chatstate.sld` | 非法值拒绝 |
| 9 | 更正/撤回/回复/表情 | 按 XEP 校验并更新归档 | `correction/retraction/reply/reactions.sld` | 各 XEP 用例 |
| 10 | 标记加密消息 | 不写搜索索引，不解密 | `encryption-marker.sld` | 密文不索引 |
| 11 | 断线重连 | SM resume，按 h 补发 | `xmpp/sm.sld` `sm-resume` | ack 丢包恢复 |
| 12 | Push 通知 | 离线时推送节点 | `messaging/push.sld` `push-forward` | 在线不推送 |

---

## J5. 用户：群聊（MUC）

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 发现房间 | disco#items | `xmpp/xep/disco.sld` | 分页 |
| 2 | 加入房间 | 校验密码/白名单，分配占位符 | `muc/rooms.sld` `occupant-join`、`muc/anon.sld` | 密码错误拒绝 |
| 3 | 收历史 | 按配置条数回放 | `muc/history.sld` `history-replay` | 条数限制 |
| 4 | 发言 | 按角色权限转发 | `muc/affiliations.sld` `role-transition` | visitor 不能发言 |
| 5 | 邀请用户 | XEP-0249 | `muc/invite.sld` | 邀请送达 |
| 6 | 提升/降级/踢/封禁 | 更新 affiliations | `role-affiliation-transition` | 被封禁重入拒绝 |
| 7 | 查房间 MAM | XEP-0313 | `messaging/mam.sld` | 成员权限 |
| 8 | 审核删除消息 | XEP-0425 | `muc/moderation.sld` | 仅 moderator 可删 |
| 9 | 离开/销毁房间 | 清理 | `occupant-leave`、`room-destroy` | 状态清理 |

---

## J6. 用户：PubSub / PEP

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 创建节点 | 校验权限与访问模型 | `pubsub/nodes.sld` `node-create` | open/whitelist/presence |
| 2 | 订阅节点 | 写 subscriptions | `pubsub/subscriptions.sld` `subscribe` | 确认回执 |
| 3 | 发布条目 | 写 items、扇出通知 | `pubsub/items.sld` `publish`、`notify-fanout` | 仅订阅者收到 |
| 4 | 取条目 + RSM | 分页 | `items.sld`、`rsm.sld` | 边界 |
| 5 | PEP 自动建节点 | 账号节点 | `pubsub/pep.sld` `pep-auto-create` | 首次发布自动建 |
| 6 | presence 过滤 | 只对可见联系人通知 | `pep-presence-filter` | 不可见不通知 |
| 7 | 私有数据 / 书签 | XEP-0223/0402 | `private.sld`、`bookmarks.sld` | 隔离与同步 |

---

## J7. 用户：微博 / moments 与 XMPP↔AP 桥接

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 通过 PEP 发帖 | XEP-0277 Atom 条目 | `microblog/xep0277.sld` `publish-to-pep` | Atom 往返 |
| 2 | 模型落库 | 写 posts/likes/announces | `microblog/posts.sld` | 可见性过滤 |
| 3 | 桥接转 AP | `Create(Note)` → outbox | `lib/messages/bridge.sld` `bridge-translate` | 与 AP 投影一致 |
| 4 | AP 远端回复 | `inbox` 验签 → 落库 → 生成 XMPP 消息 | `federation/inbox.sld`、`bridge.sld` | 防回环：本地 AP 活动不再触发本地 XMPP |
| 5 | 关注远端 | AP Follow，同时建 roster 订阅 | `bridge-rules` `follow-remote-same-software` | Accept→subscription=both |
| 6 | 纯 AP 远端用户 | 只作微博联系人，不发 s2s | `follow-remote-pure-ap` | 无 s2s 尝试 |

---

## J8. 用户：文件上传与 WebSocket

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 请求上传槽位 | XEP-0363 `<request/>` | `web/upload.sld` `issue-slot` | 大小/类型校验 |
| 2 | PUT 到槽位 | 写 blob、扣配额 | `storage/blob.sld` `blob-put` | 哈希分桶、一次性槽位 |
| 3 | 分享 URL | `get` URL 返回 | `issue-slot` | 过期 404 |
| 4 | 浏览器 WS 登录 | RFC 7395 升级 | `web/websocket.sld` `ws-upgrade` | 握手 |
| 5 | WS 收发消息 | 与 TCP 共用会话状态 | `ws-stream-bridge` | WS/TCP 状态一致 |

---

## J9. S2S 联邦

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 解析远端 SRV | `_xmpp-server._tcp` / `_xmpps-server._tcp` | `s2s/resolver.sld` `resolve-srv` | 优先级/权重、缓存 |
| 2 | 建立连接 | 连接池复用 | `s2s/connect.sld`、`pool.sld` | 复用、上限 |
| 3 | STARTTLS/直连 TLS | 握手 | `connect-direct-tls` | 证书错误拒绝 |
| 4 | 校验证书身份 | RFC 6125/9525 | `s2s/identity.sld` `verify-hostname` | 通配符、过期 |
| 5 | 认证 | SASL EXTERNAL 或 Dialback | `dialback.sld`、`sasl.sld` | XEP-0220 流程 |
| 6 | Bidi | 可选 | `bidi.sld` | 握手 |
| 7 | 投递 stanza | 域队列、退避 | `s2s/connect.sld` | 失败重试、死信 |

---

## J10. Fediverse（ActivityPub）

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 远端 WebFinger 查询 | 返回 `acct:` 与 actor 链接 | `activity-pub/webfinger.sld`、`federation/webfinger-endpoint.sld` | RFC 7033 样例 |
| 2 | 取 Actor | 内容协商 JSON-LD | `federation/actor.sld` | 样例 |
| 3 | 远端 Follow | 入站验签流水线 | `federation/signature-verify.sld` `verify-request` | 重放/篡改/时间窗/SSRF |
| 4 | 回 Accept | 写 follows，入 outbox | `federation/outbox.sld` | 投递 |
| 5 | 本地发帖 | 生成 `Create(Note)`，投 followers + 共享 inbox | `federation/delivery.sld` | 可见性 to/cc |
| 6 | 收 Create/Like/Announce | 去重、落库、入队副作用 | `federation/inbox.sld` | 按 id 去重 |
| 7 | 删除/编辑 | `Delete(Tombstone)` / `Update` | `as2.sld` | 往返 |
| 8 | 集合分页 | followers/following/outbox | `activity-pub/collections.sld` | first/next/last |
| 9 | 出站签名 | draft-cavage + Digest | `activity-pub/signature.sld` `sign-request` | 签名向量 |
| 10 | 媒体代理 | SSRF 校验后拉图 | `web/fetch.sld` `safe-fetch` | 私网地址拒绝 |

---

## J11. Bot / 组件

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 注册 bot 账号 | kind=bot | `auth/account.sld` | 建号 |
| 2 | 订阅事件 | 消息/MUC/AP 提及 | `bot/events.sld` | 事件到达 |
| 3 | 受限动作 | 发消息/发帖/回复/关注 | `bot/actions.sld` | 越权拒绝 |
| 4 | XEP-0114 组件 | 连接组件端口 | `bot/component.sld` | 组件握手 |

---

## J12. 失败与恢复

| 场景 | 触发 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| DB 重启 | 连接断开 | 重连 + 事务重试 | `storage/retry.sld` | 序列化失败重试 |
| worker 被杀 | 租约超时 | `expire-leases!` 重回 pending | `jobs/lease.sld` | 租约竞争 |
| 任务反复失败 | 达 max_attempts | 进 dead letter | `jobs/dead-letter.sld` | 死信列表 |
| 证书过期 | 校验失败 | 拒绝握手 | `encryption/tls-policy.sld` | 过期拒绝 |
| 投递失败 | 5xx/超时 | 退避重试；429 尊重 Retry-After | `federation/delivery.sld` | 重试序列 |
| 签名重放 | 重复 activity id | 去重丢弃 | `federation/inbox.sld` | 去重 |
| SSRF 攻击 | 私网 URL | 拒绝 | `web/fetch.sld` `safe-url?` | 私网判定 |
| 畸形 XML | DTD/超深 | 流错误断开 | `xmpp/xmlstream.sld` | 各攻击向量 |
| 认证爆破 | 失败过多 | 按账号+IP 节流 | `auth/account.sld` `auth-throttle-check` | 节流 |

---

## J13. 运维可观测与升级

| 步骤 | 动作 | 系统行为 | 文件/函数 | 用例 |
| --- | --- | --- | --- | --- |
| 1 | 看 `/metrics` | 连接数、stanza 速率、队列积压 | `telemetry/metrics.sld` | 指标递增 |
| 2 | 看 `/healthz` `/readyz` | 汇总 health | `telemetry/health.sld` | 失败项列出 |
| 3 | 审计查询 | 管理动作与安全事件 | `telemetry/audit.sld` | 记录可查 |
| 4 | 备份 | `VACUUM INTO` / PG 备份 | `deploy/` 文档 | 恢复演练 |
| 5 | 零停机升级 | 前向兼容迁移 | `storage/migrations` | 升级后 doctor OK |
| 6 | 多节点 | PG NOTIFY 路由、SM 跨节点 | P6 | 负载/故障注入 |

---

## 14. Journey 与文件/用例的对应校验

每条 journey 的步骤必须满足：
1. 引用的文件/函数在 `docs/IMPLEMENTATION.md` 或 `docs/XMPP-DETAIL.md` 有条目；
2. 引用的用例在对应 `tests/*.scm` 或脚本中存在且有期望值；
3. 标记为 `TODO` 的文件/用例不得出现在「已完成」声明中；
4. 失败分支必须有用例覆盖，否则该 journey 不得标记完成。

> 当前已**实际验证**的 journey：`J1` 步骤 3–7（doctor/migrate/serve/端点实测）。
> 其余 journey 均为设计映射，未验证，不得声称完成。
