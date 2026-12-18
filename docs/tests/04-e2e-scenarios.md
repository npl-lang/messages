# 端到端场景与用例 · 字节级脚本

> 配套 `docs/EXECUTION-PLAN.md` §5（I1 详细）、`docs/tasks/04-release.md` 的 `T-E2E-*`。
> 本文件是"第一版就能看到两个用户之间发消息"的**可执行说明书**，并把同一形式延续到 I10 的每版退出门禁。
> 每个场景：`SCN-<迭代>-NN`；场景内逐条断言绑定 `TC-E2E-*`；所有 `E` 层用例必须真实起 `messages serve` 进程、走真实 TCP/HTTP 字节。

## 通用 harness（`tests/e2e/harness.sld`，T-TEST-003）

| 约束 | 值 |
| --- | --- |
| 端口 | 临时端口（默认 52220 / HTTP 18080，可由环境变量覆盖） |
| DSN | **临时文件** `${TMPDIR}/messages-e2e-<pid>.db`（WAL + `busy_timeout=5000`），退出删除。**禁止 `:memory:`**：`admin add-user` 等 CLI 是独立进程，内存库不跨进程共享，账号会写进 serve 进程看不到的库（见 TC-TEST-021） |
| 域名 | `localhost`（I5 起第二域 `remote.example` 用 hosts/容器网络） |
| 启动等待 | 轮询 `/healthz` 与 TCP connect，最多 40×0.5s |
| 清理 | `trap` 杀进程、删临时文件，保留 transcript 到 `${TMPDIR:-/tmp}/messages-e2e-transcript-<pid>/` |
| 断言库 | `tests/e2e/assert.sld`：`assert-xml-equal`（SXML 等价）、`assert-body`、`assert-attr`、`assert-no-log`（脱敏） |
| transcript | 逐条打印 `C1→S` / `S→C1` / `C2→S` / `S→C2` 原始字节（截断上限 4 KiB），便于人工核对"看到两个用户之间发消息" |
| 空闲接收方 | 断言"bob 不发任何字节也能收到 alice 的消息"（TC-CONN-053），证明投递由 `T-CONN-014` 的 waker 唤醒，而非读循环顺带写出 |

---

## I1 / v0.1.0「两人互发消息」

### SCN-I1-01 主场景：alice 与 bob 互发消息（成功路径）

**启动**：

```sh
MESSAGES_DOMAIN=localhost \
MESSAGES_XMPP_HOST=127.0.0.1 \
MESSAGES_XMPP_PORT=52220 \
MESSAGES_ALLOW_PLAINTEXT=1 \
MESSAGES_HTTP_PORT=18080 \
MESSAGES_DB_DSN="${TMPDIR:-/tmp}/messages-e2e-$$.db" \
  npl run messages serve > "$LOG" 2>&1 &
npl run messages admin add-user alice --password s3cret
npl run messages admin add-user bob   --password hunter2
```

**字节流**（`\0`=NUL，`<uuid>` 为 UUID v7 文本，断言只校验格式不校验固定值）：

```
C1→S  <?xml version='1.0'?><stream:stream to='localhost' version='1.0'
       xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>
S→C1  <?xml version='1.0'?><stream:stream id='<uuid>' from='localhost' version='1.0'
       xmlns='jabber:client' xmlns:stream='http://etherx.jabber.org/streams'>
S→C1  <stream:features><mechanisms xmlns='urn:ietf:params:xml:ns:xmpp-sasl'>
         <mechanism>PLAIN</mechanism></mechanisms></stream:features>
C1→S  <auth xmlns='urn:ietf:params:xml:ns:xmpp-sasl' mechanism='PLAIN'>AGFsaWNlAHMzY3JldA==</auth>
                                               ; base64("\0alice\0s3cret")
S→C1  <success xmlns='urn:ietf:params:xml:ns:xmpp-sasl'/>
C1→S  （重新发流头，同上）
S→C1  （新流头 + id）+ <stream:features><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></stream:features>
C1→S  <iq type='set' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/></iq>
S→C1  <iq type='result' id='bind1'><bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'>
         <jid>alice@localhost/<uuid></jid></bind></iq>
C2→S  （bob 同样流程：base64("\0bob\0hunter2")，得到 bob@localhost/<uuid>）
C1→S  <message to='bob@localhost' type='chat' id='m1'><body>hello bob</body></message>
S→C2  <message from='alice@localhost/<uuid>' to='bob@localhost/<uuid>'
        type='chat' id='m1'><body>hello bob</body></message>
C2→S  <message to='alice@localhost' type='chat' id='m2'><body>hi alice</body></message>
S→C1  <message from='bob@localhost/<uuid>' to='alice@localhost/<uuid>'
        type='chat' id='m2'><body>hi alice</body></message>
C1→S  </stream:stream>
S→C1  </stream:stream> 然后排空出站队列并关闭 socket
```

**断言映射**：

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-001 | E | I1 | T-E2E-001 | 上述环境变量 | 启动 serve，轮询 `/healthz` 与 TCP 52220 | `/healthz` 200 且 body `{"status":"ok"}`；TCP connect 成功；`/readyz` 200 `ready` |
| TC-E2E-002 | E | I1 | T-CONN-002, T-E2E-001 | 无 | C1 发流头 | 收到 `stream:stream` 与 `id`（UUID v7 格式）、`from='localhost'`、`version='1.0'`；features 只含 `mechanisms` 且唯一 `PLAIN` |
| TC-E2E-003 | E | I1 | T-XMPP-007, T-E2E-001 | alice 已建号 | C1 发 `AGFsaWNlAHMzY3JldA==` | 收到 `<success xmlns='urn:ietf:params:xml:ns:xmpp-sasl'/>`；重发流头后 features 含 `<bind xmlns='urn:ietf:params:xml:ns:xmpp-bind'/>` 且不再含 `mechanisms` |
| TC-E2E-004 | E | I1 | T-XMPP-008, T-E2E-001 | 认证成功 | C1 发 `id='bind1'` 的 bind IQ，不带 resource | result 的 `id='bind1'`，`<jid>` 匹配 `^alice@localhost/[0-9a-f-]{36}$`（UUID v7 文本） |
| TC-E2E-005 | E | I1 | T-SESS-001, T-E2E-001 | alice 已绑定 | bob 完成同样流程 | registry 中 `alice@localhost` 与 `bob@localhost` 各 1 个资源；两个 full JID 不同 |
| TC-E2E-006 | E | I1 | T-MSG-001, T-E2E-001 | 两人都在线 | C1 发 `id='m1'` 的 chat message | S→C2 的 `<body>` 文本恰为 `hello bob`；`type='chat'`；`id='m1'` |
| TC-E2E-007 | E | I1 | T-MSG-001, T-E2E-001 | 上一步 | C2 发 `id='m2'` 回复 | S→C1 的 `<body>` 恰为 `hi alice`；`id='m2'` |
| TC-E2E-008 | E | I1 | T-MSG-001, T-E2E-001 | 上一步 | 检查四条 message 的 `from`/`to` | 服务端强制 `from` 为发送者 full JID；`to` 被重写为接收者 full JID；客户端伪造 `from` 被覆盖 |
| TC-E2E-009 | E | I1 | T-XMPP-001, T-E2E-001 | 两人都在线 | C1 发 `<body>你好，Bob 👋</body>` | C2 收到完全相同的 UTF-8 字节，无转义/乱码 |
| TC-E2E-010 | E | I1 | T-CONN-003, T-E2E-001 | 新 TCP 连接 | 未完成认证就发 `<message/>` | 流错误 `not-authorized`（类型 `auth`）并断开，不进入路由 |
| TC-E2E-011 | E | I1 | T-AUTH-001, T-E2E-001 | 无 | 用错误口令 `wrong` 认证 | `<failure xmlns='urn:ietf:params:xml:ns:xmpp-sasl'><not-authorized/></failure>`；不断开其它会话 |
| TC-E2E-012 | E | I1 | T-MSG-001, T-E2E-001 | alice 在线 | 发给 `carol@localhost`（未建号/离线） | 返回 `recipient-unavailable`（类型 `wait`），I1 不写离线表 |
| TC-E2E-013 | E | I1 | T-XMPP-001, T-E2E-001 | 已认证 | 依次发 `<!DOCTYPE x>`、深度 33  stanza、65 KiB stanza、`0xFF` | 分别抛 `dtd-forbidden`/`depth-limit`/`stanza-too-large`/`invalid-utf8`；连接被断开且服务端进程存活 |
| TC-E2E-014 | E | I1 | T-TELE-011, T-TELE-001, T-E2E-001 | 全流程日志 | 检查 serve 日志与 `/metrics` | 不出现 `hello bob`、`hi alice`、`s3cret`、`hunter2`；`/metrics` 含 `xmpp_connections` 与 `xmpp_stanzas_total` |
| TC-E2E-015 | E | I1 | T-CONN-003, T-E2E-001 | alice 在线 | C1 发 `</stream:stream>` 后用同一账号重连 | 收到 `</stream:stream>`；registry 中旧资源消失；重连得到新 full JID；bob 发消息只投新会话 |

### SCN-I1-02..06 负例组（与 `TC-E2E-010..015` 一一对应）

| 场景 | 覆盖用例 | 负例内容 |
| --- | --- | --- |
| `SCN-I1-02` | TC-E2E-011 | 错误口令 → `<failure><not-authorized/></failure>` |
| `SCN-I1-03` | TC-E2E-012 | 发往不存在/离线本地 JID → `recipient-unavailable` |
| `SCN-I1-04` | TC-E2E-010 | 未认证先发 stanza → 流错误 `not-authorized` |
| `SCN-I1-05` | TC-E2E-013 | DTD / 超深 / 超大 / 非法 UTF-8 → 四类流错误且服务存活 |
| `SCN-I1-06` | TC-E2E-015 | 流关闭后重连，旧会话不残留 |

> 场景编号用于 transcript 分组与门禁报告，**不另设重复用例**；`EXECUTION-PLAN.md` §5.1 门禁第 4 条即指这 5 个场景全部通过。

### I1 脚本的参数化回归（I2 / I4）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-016 | E | I4 | T-E2E-004 | PG 服务容器 | `MESSAGES_DB_DRIVER=postgresql` 跑 SCN-I1-01 | TC-E2E-001..009 全部断言照常通过，版本表 17 行（I4 已发布到 0017） |
| TC-E2E-017 | E | I2 | T-E2E-011 | I1 脚本 | `sh scripts/two-user-demo.sh --tls` | 走 STARTTLS 后 TC-E2E-006/007 的正文断言不变 |
| TC-E2E-018 | E | I4 | T-E2E-004 | I1 脚本 | `sh scripts/two-user-demo.sh --driver postgresql` | 同上，且 `store-version` 与 SQLite 相同 |
| TC-E2E-019 | E | I2 | T-CONN-009, T-E2E-011 | `--tls` 模式 | 客户端不发 `<starttls/>` 直接 `<auth/>` | 流错误 `policy-violation`，认证不发生，明文分支已移除 |

### I1 退出命令

```sh
sh scripts/check.sh                 # npl pkg check && npl build --lib && npl test
npl run messages doctor              # 全 [OK]
sh scripts/two-user-demo.sh           # 打印 transcript 与 "two-user demo passed"
```

---

## I2 / v0.2.0「安全与离线」

### SCN-I2-01 TLS 登录收发（`scripts/tls-offline-demo.sh`）

字节流增量：流头 → `<stream:features><starttls xmlns='urn:ietf:params:xml:ns:xmpp-tls'><required/></starttls></stream:features>` → `<starttls/>` → `<proceed/>` → TLS 握手 → 新流头 → `mechanisms` 含 `SCRAM-SHA-256-PLUS` 优先 → 4 步 SCRAM → `<success/>` → 新流头 → bind → 消息。

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-020 | E | I2 | T-CONN-004, T-E2E-002 | 自签证书 | `openssl s_client -starttls xmpp -connect 127.0.0.1:52220` | 握手成功，协议 TLS1.2+；服务端 features 含 `<required/>` |
| TC-E2E-021 | E | I2 | T-XMPP-014, T-E2E-002 | RFC 5802 向量 | 走 SCRAM-SHA-256-PLUS 全流程 | `<success/>` 且 `v=` 与 `(npl crypto)` 计算的 ServerSignature 一致 |
| TC-E2E-022 | E | I2 | T-CONN-009, T-E2E-002 | 明文客户端 | 不发 STARTTLS 直接 SASL | 流错误 `policy-violation`；连接关闭 |
| TC-E2E-023 | E | I2 | T-MSG-004, T-E2E-002 | bob 离线 | alice 连发 `id='o1'..'o3'` | `offline_messages` 3 行，按 created_at 升序 |
| TC-E2E-024 | E | I2 | T-MSG-004, T-E2E-002 | 上一步 | bob 上线 | 按 `o1,o2,o3` 顺序收到，每条带 `jabber:x:delay` 的 `<delay stamp=.../>`；投递后表清空 |
| TC-E2E-025 | E | I2 | T-MSG-005, T-E2E-002 | 上一步 | `<iq type='set' id='m1'><query xmlns='urn:xmpp:mam:2' queryid='q1'/></iq>` | `<fin complete='true' queryid='q1'/>`，3 条 `<result>` 且 queryid 回显 |
| TC-E2E-026 | E | I2 | T-SESS-003, T-E2E-002 | alice 两资源 priority 5/1 | bob 发给 `alice@localhost` | 只投 priority=5 的资源；full JID 指定时只投该资源 |
| TC-E2E-027 | E | I2 | T-E2E-002 | 离线 3 条 | 杀 serve 进程、重启、bob 上线 | 3 条仍按序送达（持久化而非内存态） |
| TC-E2E-028 | E | I2 | T-JOBS-002, T-E2E-002 | worker 认领后不 ack | 等租约 30s 过期（fake clock 加速） | 任务重回 pending，被另一 worker 认领，只处理一次 |
| TC-E2E-029 | E | I2 | T-ROOT-009, T-E2E-002 | 证书过期/缺失 | `npl run messages doctor` | 证书项 `[FAIL]` 并打印原因；退出码非 0 |

### SCN-I2-02 离线→上线补投、SCN-I2-03 重启补投
由 TC-E2E-023..027 覆盖（分场景打印不同 transcript 头）。

---

## I3 / v0.3.0「完整 IM」（`scripts/im-demo.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-030 | E | I3 | T-PRES-002, T-E2E-003 | alice/bob 在线 | alice 加 bob 并发 `<presence type='subscribe'/>` | bob 收到 subscribe；`roster_items` 中 alice→bob 为 `none`+`ask=subscribe` |
| TC-E2E-031 | E | I3 | T-PRES-002, T-E2E-003 | 上一步 | bob `subscribed` / `subscribe` | 双方 `subscription=both`；`roster_versions` 版本号各自递增 |
| TC-E2E-032 | E | I3 | T-PRES-003, T-E2E-003 | 双方 both | alice 发 `<presence><priority>3</priority></presence>` | bob 收到 presence；多资源聚合后优先级为 3 |
| TC-E2E-033 | E | I3 | T-MSG-007, T-E2E-003 | 上一步 | alice 发带 `<request/>` 的消息 | 收到 `<received id=.../>`；`<composing/>` 被正确转发 |
| TC-E2E-034 | E | I3 | T-XEP-023, T-E2E-003 | alice 两资源 | 一端开启 Carbons，另一端发消息 | 另一端收到 `<sent xmlns='urn:xmpp:carbons:2'>` 包裹副本；带 `<no-copy/>` 不复制；副本不再触发副本 |
| TC-E2E-035 | E | I3 | T-XMPP-016, T-E2E-003 | 开启 SM 后断开 | 断网期间 2 条消息，重连发 `<resume h='...'/>` | `<resumed h='...'/>`，2 条按序补发，序号连续 |
| TC-E2E-036 | E | I3 | T-MSG-008, T-E2E-003 | 一条已归档消息 | 发 `<replace id='...'/>` 更正 | MAM 查询返回原文 + 更正记录；跨用户更正返回 `forbidden` |
| TC-E2E-037 | E | I3 | T-XEP-009, T-E2E-003 | alice 屏蔽 bob | bob 发消息与 presence | alice 不收到；`<iq type='set'><block><item .../></block></iq>` 后有屏蔽推送；取消后恢复 |
| TC-E2E-038 | E | I3 | T-E2E-003 | 20 条归档 | MAM 查询带 `<max>5</max>` 与 `<before/>` | 每页 5 条，`<fin>` 的 `<set>` 含正确 `first`/`last`/`count=20` |
| TC-E2E-039 | E | I3 | T-PRES-005, T-E2E-003 | 无 | `<iq type='get'><query xmlns='http://jabber.org/protocol/disco#info'/></iq>` | 含 RFC 6120 必需 feature 与 I2/I3 新增 feature；不存在节点返回 `item-not-found` |

---

## I4 / v0.4.0「互通与双后端」（`scripts/interop-c2s.sh` + CI 双后端矩阵）

I4 的退出门禁不由 `TC-E2E-*` 承担，而是由**互通层 + CI 层 + 基准层**用例承担；映射如下（避免"门禁无对应用例"）：

| 门禁要素 | 承担用例 | 说明 |
| --- | --- | --- |
| `scripts/interop-c2s.sh`（slixmpp / Conversations 真实客户端） | TC-X-001..005, TC-X-009 | 登录、加好友、收发、断网重连、Carbons/MAM |
| XEP-0479 合规基线 | TC-X-006, TC-X-010, TC-XMPP-087, TC-XEP-067 | 核心 + IM 配置 feature 清单 |
| 双后端（SQLite / PostgreSQL） | TC-E2E-016, TC-E2E-018, TC-STOR-041..060, TC-PG-001..020, TC-PG-022, TC-STOR-090, TC-CI-005 | 同一套仓储/迁移/事务/租约用例跑两遍；`store-version=17` |
| 千级并发与基准回归 | TC-PERF-001..007, TC-L-001..007, TC-CI-013 | `docs/benchmarks/i4.md`；劣化 ≥20% 使 CI 失败 |
| 安全作业可独立触发 | TC-S-023..028, TC-CI-011, TC-X-016..018 | 慢速攻击、fuzz、golden 快照 |
| 多平台构建与分支保护 | TC-X-014, TC-X-019, TC-X-020, TC-CI-012..014 | macOS/Linux、门禁失败阻止合并 |

---

## I5 / v0.5.0「XMPP S2S 联邦」（`scripts/interop-s2s.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-040 | E | I5 | T-S2S-001, T-E2E-005 | 第二域容器 | 解析 `_xmpp-server._tcp.remote.example` | 按优先级/权重选中目标；无 SRV 回退 5269 |
| TC-E2E-041 | E | I5 | T-S2S-006, T-E2E-005 | 双域在线 | `alice@localhost` 发 `bob@remote.example` | 目标域收到 `jabber:server` 消息，body 与 id 一致 |
| TC-E2E-042 | E | I5 | T-S2S-006, T-E2E-005 | 上一步 | `bob@remote.example` 回复 | alice 收到，`from` 域校验通过 |
| TC-E2E-043 | E | I5 | T-S2S-004, T-E2E-005 | Dialback 对端 | 走 XEP-0220 流程 | `<db:result type='valid'/>`；非法 key → `invalid` |
| TC-E2E-044 | E | I5 | T-S2S-005, T-E2E-005 | 证书 CN/SAN | SASL EXTERNAL | 证书域与流 `from` 一致才通过；不匹配返回 `not-authorized` |
| TC-E2E-045 | E | I5 | T-CONN-011, T-E2E-005 | 5270 | 直连 TLS 连接 | 握手成功并校验证书身份 |
| TC-E2E-046 | E | I5 | T-S2S-008, T-E2E-005 | 支持 Bidi 对端 | 发 `<bidi/>` | `<bidi/>` 被接受，双向流复用 |
| TC-E2E-047 | E | I5 | T-S2S-009, T-E2E-005 | 域策略限速 | 超限发送 | 返回 `policy-violation` 或域级退避，无放大 |
| TC-E2E-048 | E | I5 | T-S2S-006, T-E2E-005 | 对端不可达 | 连续发送 | 退避序列 1s/2s/4s…，最终进死信且不丢本地归档 |
| TC-E2E-049 | E | I5 | T-CONN-011, T-E2E-005 | 伪造 `from=other.org` 入站 | 发入站流头 | 拒绝并记录安全事件，不路由任何 stanza |

---

## I6 / v0.6.0「ActivityPub 身份与端点」（`scripts/ap-actor-demo.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-050 | E | I6 | T-FED-002, T-E2E-006 | 服务启动 | `GET /.well-known/webfinger?resource=acct:alice@localhost` | 200 `application/jrd+json`，`links` 含 `rel='self'` `type='application/activity+json'` `href='https://localhost/users/alice'` |
| TC-E2E-051 | E | I6 | T-FED-001, T-E2E-006 | 上一步 | `GET /users/alice` 带 `Accept: application/activity+json` | 200，`type='Person'`，`id/preferredUsername/inbox/outbox/followers/following/publicKey` 齐全 |
| TC-E2E-052 | E | I6 | T-AP-004, T-E2E-006 | 无 | `GET /.well-known/nodeinfo` 与 `/nodeinfo/2.1` | 2.1 结构，`software.name='npl-messages'`，`protocols` 含 `activitypub` |
| TC-E2E-053 | E | I6 | T-FED-003, T-E2E-006 | 测试对端签名 | `POST /users/alice/inbox` 合法 `Follow` | 201/202；`ap_activities` 1 行；生成 `Accept` 并入投递队列 |
| TC-E2E-054 | E | I6 | T-FED-003, T-E2E-006 | 上一步活动 id | 重放同一 `Follow` | 不产生第二条 `ap_activities`，不重复 `Accept` |
| TC-E2E-055 | E | I6 | T-FED-003, T-E2E-006 | 篡改 body | 改一个字节后重签旧签名 | 401/400，且 `ap_activities` 无新增 |
| TC-E2E-056 | E | I6 | T-FED-003, T-E2E-006 | Date 偏移 600s | 发送 | 拒绝（时间窗 300s） |
| TC-E2E-057 | E | I6 | T-FED-005, T-E2E-006 | 3 个 follower | `GET /users/alice/followers` 与 `?page=1` | `totalItems=3`，`first/next/last/prev` 正确 |
| TC-E2E-058 | E | I6 | T-FED-006, T-E2E-006 | 远端 Actor | 首次取键后再次请求 | 命中 `remote_actors` 缓存，第二次无出站抓取（fake fetch 计数 1） |
| TC-E2E-059 | E | I6 | T-WEB-005, T-E2E-006 | HTTPS 端口 | 访问 I1 起就存在的 4 个旧端点 | 全部仍 200/404 且与 I1 断言一致（旧端点不回归） |

---

## I7 / v0.7.0「微博桥接与联邦投递」（`scripts/bridge-demo.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-060 | E | I7 | T-BRDG-002, T-E2E-007 | alice 在线 | 通过 PEP 发 XEP-0277 Atom 条目 | `posts` 1 行；`id_map` 建立 XMPP↔AP 映射 |
| TC-E2E-061 | E | I7 | T-FED-008, T-E2E-007 | 上一步 | 查 outbox 与投递队列 | 生成 `Create(Note)`，`to` 含 `as:Public`，按域聚合 1 条投递任务 |
| TC-E2E-062 | E | I7 | T-BRDG-005, T-E2E-007 | 本地生成的 AP 活动 | 观察本地 XMPP 会话 | 不产生本地 XMPP 回灌消息（防回环计数 +1） |
| TC-E2E-063 | E | I7 | T-E2E-007 | Mastodon 远端回复 | inbox 收 `Create(Note{inReplyTo})` | 验签通过→落 `remote_objects`→时间线出现回复→alice 收到 XMPP 消息 |
| TC-E2E-064 | E | I7 | T-FED-008, T-E2E-007 | 429 + `Retry-After: 30` | 触发投递 | 下次 run_at ≥ now+30s（fake clock），不立即重试 |
| TC-E2E-065 | E | I7 | T-JOBS-011, T-E2E-007 | 410 Gone | 触发投递 | 远端 Actor 标记失效，任务进死信，`messages admin dead-letter list` 可见 |
| TC-E2E-066 | E | I7 | T-BRDG-004, T-E2E-007 | 同软件远端域 | AP `Follow`→`Accept` | `follows` 规范数据更新，双方 roster `subscription=both` |
| TC-E2E-067 | E | I7 | T-BRDG-004, T-E2E-007 | 纯 AP 远端用户 | 关注 | 只作微博联系人，无任何 s2s 尝试（连接计数 0） |
| TC-E2E-068 | E | I7 | T-BLOG-001, T-E2E-007 | 3 种可见性帖子 | 以非关注者查 home/local/federated | 仅公开帖出现在 federated/local；仅关注者帖对非关注者不可见 |
| TC-E2E-069 | E | I7 | T-E2E-007 | 私网 `to`/附件 URL | 触发媒体代理/出站抓取 | 拒绝并记录安全事件，无出站连接到私网地址 |

---

## I8 / v0.8.0「群聊与发布订阅」（`scripts/muc-pubsub-demo.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-070 | E | I8 | T-MUC-001, T-E2E-008 | 无 | 创建 `room@conference.localhost` 并 disco#items | 房间可见，配置默认值与 `muc_room_config` 一致 |
| TC-E2E-071 | E | I8 | T-MUC-002, T-E2E-008 | 3 个用户 | 依次加入 | 每人收到其它人 presence 占位符；历史按配置回放 N 条 |
| TC-E2E-072 | E | I8 | T-MUC-003, T-E2E-008 | visitor 角色 | 发 groupchat 消息 | 返回 `forbidden`；moderator 提升后可发 |
| TC-E2E-073 | E | I8 | T-PSUB-001, T-E2E-008 | 无 | 创建节点并订阅 | 订阅确认回执；`pubsub_subscriptions` 1 行 |
| TC-E2E-074 | E | I8 | T-PSUB-003, T-E2E-008 | 2 订阅者 + 1 非订阅者 | 发布条目 | 仅 2 个订阅者收到通知；`items-query` 可查到该条目 |
| TC-E2E-075 | E | I8 | T-PSUB-004, T-E2E-008 | 首次 PEP 发布 | 发布到不存在的 PEP 节点 | 自动建节点；只对 presence 可见联系人通知 |
| TC-E2E-076 | E | I8 | T-MUC-007, T-E2E-008 | moderator 与普通成员 | 普通成员发 XEP-0425 审核删除 | `forbidden`；moderator 删除成功并附 tombstone |
| TC-E2E-077 | E | I8 | T-MSG-011, T-E2E-008 | 房间 20 条历史 | MUC-MAM 查询 | 成员可查、非成员 `forbidden`，RSM 分页正确 |
| TC-E2E-078 | E | I8 | T-PSUB-007, T-E2E-008 | 5 种访问模型 | 分别发布/订阅 | 权限矩阵逐格与 `TC-PSUB-029..032` 一致 |
| TC-E2E-079 | E | I8 | T-MUC-008, T-E2E-008 | 销毁房间 | 再查 disco#items 与历史 | 房间不可见，占位符/历史/订阅清理干净 |

---

## I9 / v0.9.0「上传 / WebSocket / Bot」（`scripts/ws-upload-demo.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-080 | E | I9 | T-CONN-012, T-E2E-009 | 浏览器式客户端 | `GET /xmpp-websocket` 升级 | 101 升级成功，帧→XML 流互转 |
| TC-E2E-081 | E | I9 | T-CONN-012, T-E2E-009 | WS 与 TCP 两会话 | 同一账号两资源分别走 WS/TCP | 会话状态一致，消息投递与路由优先级一致 |
| TC-E2E-082 | E | I9 | T-WEB-018, T-E2E-009 | 无 | XEP-0363 `<request filename='a.png' size='123' content-type='image/png'/>` | 返回 `<slot><put/><get/></slot>`，`uploads` 1 行 |
| TC-E2E-083 | E | I9 | T-WEB-018, T-E2E-009 | 上一步 | PUT 到 put URL | 200；blob_key 存在；第二次 PUT 同槽位 404（一次性） |
| TC-E2E-084 | E | I9 | T-WEB-018, T-E2E-009 | 过期槽位 | 等待过期后 PUT / GET | 404，配额未被扣减 |
| TC-E2E-085 | E | I9 | T-BOT-001, T-E2E-009 | echo bot 注册 | alice 发消息给 bot | bot 收到事件并回复，动作有审计记录 |
| TC-E2E-086 | E | I9 | T-BOT-002, T-E2E-009 | 无权限 bot | 尝试发帖/关注 | 返回权限拒绝，无副作用 |
| TC-E2E-087 | E | I9 | T-BOT-003, T-E2E-009 | 组件端口 | XEP-0114 握手 | 握手成功，组件与用户命名空间隔离 |
| TC-E2E-088 | E | I9 | T-XEP-030, T-E2E-009 | 离线账号 + 推送节点 | 发消息 | 触发 push 节点；在线时不触发 |
| TC-E2E-089 | E | I9 | T-WEB-017, T-E2E-009 | 分片/控制/超长帧 | 发各种 WS 帧 | 合法帧正确重组；非法 opcode 与超长帧断开且服务存活 |

---

## I10 / v1.0.0「生产加固」（`scripts/production-check.sh`）

| 用例 | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-E2E-090 | E | I10 | T-CI-015, T-E2E-010 | 干净机器 | 跑全量发布门禁 | I1–I9 全部演示脚本与 `npl test` 全绿，退出 0 |
| TC-E2E-091 | E | I10 | T-OPS-005, T-E2E-010 | 运行中的 DB | 备份→删数据→恢复 | 恢复后 `doctor` 全 OK，消息/归档/时间线行数与备份前一致 |
| TC-E2E-092 | E | I10 | T-SCHEMA-054, T-E2E-010 | v0.9.x 备份 | 升级到 v1.0.0 → `migrate` → 全量回归 | 版本表连续、`doctor` OK、旧配置可启动、回归脚本全过 |
| TC-E2E-093 | E | I10 | T-OPS-006, T-E2E-010 | 升级后 | 回滚=恢复备份 + v0.9.x 二进制 | 服务可用且 `doctor` 版本匹配 v0.9.x，无半迁移状态 |
| TC-E2E-094 | E | I10 | T-PERF-006, T-E2E-010 | 7 天 soak | 持续连接/消息/投递 | 内存无泄漏趋势，错误率 < 阈值，报告已生成 |
| TC-E2E-095 | E | I10 | T-PERF-007, T-E2E-010 | chaos | 杀 worker / 断 DB / 断网 | 租约自动重回 pending，恢复后消息至少一次送达且不重复副作用 |
| TC-E2E-096 | E | I10 | T-SESS-006, T-E2E-010 | 两节点 | 节点 A 的用户发消息给节点 B 的用户 | PG NOTIFY 跨节点路由成功，SM 状态跨节点可恢复 |
| TC-E2E-097 | E | I10 | T-TELE-009, T-E2E-010 | 全流程日志 | 全文搜索正文/口令/token/私钥 | 0 命中；审计记录仍可查管理动作 |
| TC-E2E-098 | E | I10 | T-DOC-004, T-E2E-010 | 无 | 检查 `protocol-matrix.md` | 全表状态为 `done`/明确已知限制，每行有用例路径与目标迭代 |
| TC-E2E-099 | E | I10 | T-OPS-012, T-E2E-010 | 干净机器 | 按 `docs/ops.md` 从零部署 | `/readyz` 200；`scripts/production-check.sh` 通过 |
