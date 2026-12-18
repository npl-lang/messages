# 测试用例库 · 互通、安全、负载与运维

> 本文是 `docs/EXECUTION-PLAN.md` 所述文档集的一部分，给出 `TC-X-*`（互通）、`TC-S-*`（安全攻击面）、`TC-L-*`（负载长稳）、`TC-OPS-*`、`TC-DOC-*`、`TC-PERF-*` 的用例全集。
> 图例：`U` 单元、`I` 集成、`E` 端到端、`X` 互通、`S` 安全、`L` 负载长稳；迭代 `I1`…`I10`。
> 每条用例的「关联任务」指向 `docs/tasks/` 中绑定它的 `T-*`；期望结果一律为精确值、状态码、计数、错误条件或阈值。

## X — 真实对端互通

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-X-001 | X | I4 | T-TEST-009 | Docker 夹具启动 | `sh tests/interop/c2s-slixmpp.sh` | 退出 0，slixmpp 完成 STARTTLS + SCRAM-SHA-256 登录 |
| TC-X-002 | X | I4 | T-TEST-009 | 上一步 | slixmpp 加好友 | roster 双向 `both`，版本号各 +1 |
| TC-X-003 | X | I4 | T-TEST-009 | 两个 slixmpp 客户端 | 互发 10 条消息 | 10 条全部到达，body/id 一致，顺序一致 |
| TC-X-004 | X | I4 | T-TEST-009 | 会话 | 断网重连 | SM resume 成功，未确认消息补发且不重复 |
| TC-X-005 | X | I4 | T-TEST-009 | Conversations 客户端 | `sh tests/interop/c2s-conversations.sh` | 退出 0；STARTTLS、SCRAM、MAM、Carbons 四项断言全通过 |
| TC-X-006 | X | I4 | T-CI-007 | XEP-0479 套件 | `sh tests/interop/compliance-0479.sh` | 核心配置全部 `PASS`，IM 配置全部 `PASS`，0 个 `FAIL` |
| TC-X-007 | X | I4 | T-PG-011 | PG 服务容器 | 跑完整集成用例集 | SQLite 与 PG 结果逐条相同，版本表 17 行 |
| TC-X-008 | X | I4 | T-STOR-022 | 双后端夹具 | 事务/迁移/并发租约用例 | 两套后端退出码均 0，行数与顺序一致 |
| TC-X-009 | X | I4 | T-CI-007 | `tests/interop/` 全部脚本 | 逐个执行 | 全部退出 0，日志无 `FAIL` |
| TC-X-010 | X | I4 | T-XMPP-017 | 真实客户端 disco#info | 查 feature 清单 | 与 `T-XEP-035` 声明完全一致 |
| TC-X-011 | X | I4 | T-TEST-010 | 互通断言库 | 故意断言失败 | 打印精确 diff 并以非 0 退出 |
| TC-X-012 | X | I4 | T-CI-008 | golden 夹具 | 修改一处输出 | CI 失败并打印差异，未修改时通过 |
| TC-X-013 | X | I4 | T-CI-006 | CI 双后端矩阵 | 触发一次流水线 | 两个 job 全绿，耗时登记 |
| TC-X-014 | X | I4 | T-CI-012 | macOS/Linux | `npl build --lib` | 两平台退出 0，产物一致 |
| TC-X-015 | X | I4 | T-PERF-005, T-CI-010 | 基准结果 | 与上次对比 | 劣化 < 20% 时通过，≥20% 时 CI 失败 |
| TC-X-016 | X | I4 | T-SEC-009 | slowloris 容器 | 跑安全作业 | 慢速连接被清理，服务存活 |
| TC-X-017 | X | I4 | T-TEST-011 | 固定种子 fuzz | 回放 1000 条 | 全部有确定结果，0 个未捕获异常 |
| TC-X-018 | X | I4 | T-CI-011 | `TC-S-*` 作业 | 独立触发 | 全部安全用例通过，报告生成 |
| TC-X-019 | X | I4 | T-CI-014 | 分支保护规则 | 模拟门禁失败 PR | 合并被阻止，原因精确 |
| TC-X-020 | X | I4 | T-CI-013 | 超时/缓存 | 触发作业 | 缓存命中，超时上限生效，日志保留 |
| TC-X-021 | X | I5 | T-E2E-005 | Prosody 容器 | `sh tests/interop/s2s-prosody.sh` | 退出 0；双向 s2s STARTTLS 与 Dialback 成功 |
| TC-X-022 | X | I5 | T-E2E-005 | ejabberd 容器 | `sh tests/interop/s2s-ejabberd.sh` | 退出 0；双向消息 10/10 到达 |
| TC-X-023 | X | I5 | T-S2S-001 | 真实 DNS SRV | 解析 `_xmpp-server._tcp` | 优先级/权重与配置一致，端口 5269 |
| TC-X-024 | X | I5 | T-S2S-004 | Prosody | XEP-0220 完整流程 | `<db:result type='valid'/>` |
| TC-X-025 | X | I5 | T-S2S-005 | 有效证书 | SASL EXTERNAL | `<success/>`，`from` 域与 SAN 一致 |
| TC-X-026 | X | I5 | T-S2S-008 | 支持 Bidi 对端 | 发 `<bidi/>` | 双向流建立并复用连接 |
| TC-X-027 | X | I5 | T-ENC-005 | 过期/错名证书 | 连接 | 拒绝，错误含 `cert-expired`/`hostname-mismatch` |
| TC-X-028 | X | I5 | T-CONN-011 | 5270 直连 TLS | `openssl s_client` | 握手成功，ALPN/SNI 正确 |
| TC-X-029 | X | I5 | T-S2S-006 | 对端不可达 | 连续发送 | 退避序列与死信条数精确 |
| TC-X-030 | X | I5 | T-E2E-005 | 双域容器 | `sh scripts/interop-s2s.sh` | 退出 0，transcript 双向各 10 条 |
| TC-X-031 | X | I6 | T-TEST-013 | Mastodon 容器 | WebFinger 查询 `@alice@localhost` | 返回 Actor 链接，Mastodon 可发现该账号 |
| TC-X-032 | X | I6 | T-FED-004 | Mastodon 用户关注 alice | 观察 inbox | 收到签名 `Follow`，回 `Accept` 后 followers +1 |
| TC-X-033 | X | I7 | T-BRDG-002 | alice 通过 XMPP 发公开帖 | 查 Mastodon 时间线 | 帖子出现，正文/时间一致，仅 1 条 |
| TC-X-034 | X | I7 | T-E2E-007 | Mastodon 用户回复 | 查本地 | 验签通过、去重、时间线出现回复、alice 收到 XMPP 消息 |
| TC-X-035 | X | I6 | T-FED-004 | Mastodon 点赞/转发 | 查本地 | `likes`/`announces` 各 1 行，计数正确 |
| TC-X-036 | X | I6 | T-FED-004 | Mastodon 删除帖 | 查本地 | tombstone 生效，时间线不再返回 |
| TC-X-037 | X | I6 | T-FED-007 | 共享 inbox 投递 | 观察 | 一次投递覆盖多用户，不重复 |
| TC-X-038 | X | I6 | T-FED-005 | followers/outbox 集合 | 分页查询 | `first/next/last/prev` 与 Mastodon 解析一致 |
| TC-X-039 | X | I6 | T-AP-002 | Mastodon 签名请求 | 验签 | `#t`，`Digest`/`Date`/`Signature` 全部有效 |
| TC-X-040 | X | I7 | T-FED-009 | 本地出站签名 | Mastodon 收 | Mastodon 接受（非 401），活动入库 |
| TC-X-041 | X | I7 | T-FED-012 | 远端媒体 | Mastodon 拉图 | 200 且 magic bytes 与 `Content-Type` 一致 |
| TC-X-042 | X | I7 | T-FED-008 | 429/5xx 对端模拟 | 投递 | 尊重 `Retry-After` / 指数退避，恢复后成功 |
| TC-X-043 | X | I6 | T-TEST-013 | 对端签名篡改/重放 | 投递 | 全部拒绝，本地无副作用 |
| TC-X-044 | X | I7 | T-E2E-007 | Mastodon 全套 | `sh scripts/bridge-demo.sh` | 退出 0，关注/发帖/回复/点赞/转发/删除 6 项全过 |
| TC-X-045 | X | I7 | T-BRDG-005 | 双向同步 3 轮 | 检查 | 无回环消息，对象数不放大 |
| TC-X-046 | X | I8 | T-E2E-008 | 标准客户端 | `sh tests/interop/muc.sh` | 退出 0；加入/历史/角色/MAM 四项通过 |
| TC-X-047 | X | I8 | T-E2E-008 | 标准客户端 | `sh tests/interop/pubsub.sh` | 退出 0；节点/订阅/PEP/分页四项通过 |
| TC-X-048 | X | I8 | T-XEP-027 | 客户端 disco | 查 pubsub feature | 与实现声明一致，无缺失项 |
| TC-X-049 | X | I8 | T-XEP-028 | 客户端 MUC join | 检查 status code | 110/201/307 语义与客户端显示一致 |
| TC-X-050 | X | I8 | T-PSUB-004 | Gajim/Conversations PEP | 发布头像/书签 | 客户端收到通知并正确渲染 |
| TC-X-051 | X | I8 | T-MUC-003 | 客户端踢人/封禁 | 操作 | 与真实客户端行为一致，重入被拒 |
| TC-X-052 | X | I8 | T-MSG-011 | 多客户端房间 | 10 条消息 | 各客户端 10/10 到达，顺序一致 |
| TC-X-053 | X | I8 | T-E2E-008 | 标准客户端 | `sh scripts/muc-pubsub-demo.sh` | 退出 0 |
| TC-X-054 | X | I8 | T-E2E-008 | 客户端 XEP-0277 发帖 | 观察 AP | 生成 `Create(Note)` 且正文一致 |
| TC-X-055 | X | I8 | T-PSUB-007 | 5 种访问模型 | 真实客户端订阅 | 权限矩阵逐格一致 |
| TC-X-056 | X | I9 | T-WEB-017 | 浏览器客户端 | WS 登录收发 | 101 升级，10 条消息全部到达 |
| TC-X-057 | X | I9 | T-WEB-018 | 客户端 XEP-0363 | 上传 1 个文件 | 槽位 PUT 200，GET 返回相同字节 |
| TC-X-058 | X | I9 | T-BOT-003 | 外部组件 | XEP-0114 握手 | 握手成功，stanza 正常路由 |
| TC-X-059 | X | I9 | T-E2E-009 | 浏览器 + 上传 | `sh scripts/ws-upload-demo.sh` | 退出 0 |
| TC-X-060 | X | I9 | T-XEP-026 | 支持 SASL2 的客户端 | 登录 | 机制列表/Bind2/FAST 与客户端协商成功 |

## S — 安全攻击面

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-S-001 | S | I1 | T-SEC-001 | `<!DOCTYPE x [<!ENTITY a "b">]>` | `feed!` | `dtd-forbidden`，0 个 stanza 产出 |
| TC-S-002 | S | I1 | T-SEC-001 | 十亿笑式实体展开 | `feed!` | 拒绝，未展开实体 |
| TC-S-003 | S | I1 | T-SEC-001 | 注释/PI | `feed!` | `comment-forbidden`/`pi-forbidden` |
| TC-S-004 | S | I1 | T-SEC-001 | 深度 33 / 属性 65 | `feed!` | `depth-limit`/`attr-limit` |
| TC-S-005 | S | I1 | T-SEC-001 | 65 KiB stanza | `feed!` | `stanza-too-large` |
| TC-S-006 | S | I1 | T-SEC-001 | `0xFF`、截断 UTF-8 | `feed!` | `invalid-utf8` |
| TC-S-007 | S | I1 | T-SEC-001 | 1000 条畸形流（固定种子） | 回放 | 0 个未捕获异常，服务进程存活 |
| TC-S-008 | S | I1 | T-TELE-011, T-SEC-001 | 上述攻击日志 | 检查 | 不记录消息正文与口令，安全事件计数精确 |
| TC-S-009 | S | I2 | T-SEC-003 | 非 TLS 连接 | 发 `<auth/>` | `policy-violation`，认证不发生 |
| TC-S-010 | S | I2 | T-SEC-003 | RFC 5802 错误 proof | 认证 | `not-authorized`，验证子不变 |
| TC-S-011 | S | I2 | T-SEC-003 | 重放 nonce | 认证 | 拒绝，错误 `nonce-replay` |
| TC-S-012 | S | I2 | T-SEC-003 | 未知用户名 vs 错误口令各 100 次 | 计时 | 平均耗时差 < 10% |
| TC-S-013 | S | I2 | T-SEC-003 | 同账号+IP 6 次失败 | 第 6 次 | 节流返回 `#f`，错误 `resource-constraint/wait` |
| TC-S-014 | S | I2 | T-SEC-003 | TLS 下 PLAIN 被禁用 | 检查 mechanisms | 不含 `PLAIN` |
| TC-S-015 | S | I2 | T-SEC-004, T-SEC-003 | TLS1.0/1.1 ClientHello | 握手 | 拒绝，错误 `tls-version-too-low` |
| TC-S-016 | S | I2 | T-SEC-004, T-SEC-003 | 弱密码套件 | 握手 | 拒绝，`cipher-policy` 不含该套件 |
| TC-S-017 | S | I2 | T-SEC-004 | 过期证书 | 握手 | 拒绝，`cert-expired` |
| TC-S-018 | S | I5 | T-ENC-005 | s2s 对端证书主机名不匹配 | 握手 | 拒绝，`hostname-mismatch` |
| TC-S-019 | S | I2 | T-SEC-004 | 0644 私钥文件 | 加载 | `insecure-cert-file` |
| TC-S-020 | S | I2 | T-SEC-004 | 证书热重载 | 新连接 | 使用新证书指纹，旧连接不受影响 |
| TC-S-021 | S | I2 | T-SEC-004 | 伪造通道绑定值 | SCRAM-PLUS | `#f` |
| TC-S-022 | S | I2 | T-SEC-004 | 篡改信封密文 | `unseal` | `auth-failed` |
| TC-S-023 | S | I4 | T-SEC-009 | slowloris 100 连接 | 空闲超时 | 全部在窗口内清理，fd 数回落 |
| TC-S-024 | S | I4 | T-SEC-009 | 慢速 HTTP 请求体 | 请求 | 超时 413/408，服务存活 |
| TC-S-025 | S | I4 | T-SEC-009 | 500 半开连接 | 清理 | 0 残留，连接数回落 |
| TC-S-026 | S | I2 | T-CONN-006 | stanza 速率 1000/s | 限额 | 超限 `resource-constraint/wait`，无崩溃 |
| TC-S-027 | S | I4 | T-CONN-010, T-SEC-009 | 连接数上限 | 第 1001 个 | 拒绝且已有连接不受影响 |
| TC-S-028 | S | I4 | T-SEC-002 | 安全作业报告 | 检查 | 含每项用例名/结果/耗时，0 漏项 |
| TC-S-029 | S | I5 | T-SEC-005 | 入站伪造 `from` | 校验 | 0 条 stanza 被路由，审计 1 行 |
| TC-S-030 | S | I5 | T-SEC-005 | 非法 Dialback key | 校验 | `type='invalid'`，后续被拒 |
| TC-S-031 | S | I5 | T-SEC-005 | 单入站放大 100 出站 | 防放大 | 出站 ≤ 阈值 |
| TC-S-032 | S | I5 | T-SEC-005 | 未认证入站 stanza | 校验 | 拒绝并断开 |
| TC-S-033 | S | I5 | T-SEC-005 | 证书域与 `from` 不一致 | SASL EXTERNAL | `not-authorized` |
| TC-S-034 | S | I5 | T-SEC-005 | 域黑名单/限速 | 调用 | 全部拒绝，计数精确 |
| TC-S-035 | S | I6 | T-SEC-006 | 篡改签名 body | 验签 | 401 `bad-digest` |
| TC-S-036 | S | I6 | T-SEC-006 | 重放同一活动 id | 第二次 POST | 去重丢弃，0 新副作用 |
| TC-S-037 | S | I6 | T-SEC-006 | Date 偏移 600s | 验签 | 401 `date-out-of-window` |
| TC-S-038 | S | I6 | T-SEC-006 | `keyId` 域与 `actor` 域不一致 | 验签 | 401 `domain-mismatch` |
| TC-S-039 | S | I6 | T-SEC-006 | 取键 URL 指向 127.0.0.1 | 抓取 | 拒绝，无出站连接 |
| TC-S-040 | S | I6 | T-SEC-007 | `10.0.0.1`/`192.168.1.1`/`172.16.0.1`/`169.254.1.1` | `safe-url?` | 4 个全部 `#f` |
| TC-S-041 | S | I6 | T-SEC-007 | `::1`/IPv6-mapped IPv4/userinfo | `safe-url?` | 3 个全部 `#f` |
| TC-S-042 | S | I6 | T-SEC-007 | `ftp://`/无 scheme | `safe-url?` | 2 个全部 `#f` |
| TC-S-043 | S | I6 | T-SEC-007 | 重定向逐跳到私网 | `safe-fetch` | 断开并拒绝，出站连接仅到第一跳 |
| TC-S-044 | S | I6 | T-SEC-007 | DNS rebinding（二次解析变私网） | 抓取 | 拒绝，绑定 IP 前后一致 |
| TC-S-045 | S | I6 | T-SEC-007 | 超大响应 / 超时 | 抓取 | 分别在大小/时间上限处终止 |
| TC-S-046 | S | I6 | T-SEC-007 | `<script>`/事件属性 | `sanitize-html` | 输出无脚本与事件属性 |
| TC-S-047 | S | I6 | T-SEC-007 | 伪装扩展名媒体 | magic bytes | 拒绝 |
| TC-S-048 | S | I6 | T-SEC-007 | inbox 100 次/秒 | 限流 | 429 且含 `Retry-After` |
| TC-S-049 | S | I9 | T-SEC-008 | `../../etc/passwd` 文件名 | `issue-slot` | 拒绝，blob 路径在工作目录内 |
| TC-S-050 | S | I9 | T-SEC-008 | 伪装 magic bytes | `validate-upload` | 拒绝，`uploads` 0 行 |
| TC-S-051 | S | I9 | T-SEC-008 | 槽位用两次/过期 | PUT | 404，配额仅扣 1 次 |
| TC-S-052 | S | I9 | T-SEC-008 | 超配额上传 | 请求 | 413，配额不超支 |
| TC-S-053 | S | I9 | T-SEC-008 | 非法 WS opcode/超长帧 | 解析 | 断开该连接，服务存活 |
| TC-S-054 | S | I9 | T-SEC-008 | bot 越权/伪造身份 | 动作 | `forbidden`，0 副作用 |
| TC-S-055 | S | I10 | T-SEC-010 | 日志/指标/审计/错误响应全文搜索 | 搜索 | 正文、口令、token、私钥均 0 命中 |
| TC-S-056 | S | I10 | T-SEC-011 | 注册策略/举报/域黑名单 | 调用 | 各自生效且计数精确 |
| TC-S-057 | S | I10 | T-SEC-011 | 连接/stanza/HTTP 限流 | 压测 | 超限精确拒绝，无雪崩 |
| TC-S-058 | S | I10 | T-SEC-011 | 审核动作 | 检查 | 状态收敛且审计可查 |
| TC-S-059 | S | I10 | T-SEC-012 | TLS 扫描 | 扫描 | 无 TLS<1.2、无弱套件、证书链完整 |
| TC-S-060 | S | I10 | T-SEC-012 | fuzz 报告/依赖与权限复核 | 检查 | 0 高危项，残留项写入已知限制 |

## L — 负载、长稳、故障注入

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-L-001 | L | I4 | T-PERF-001 | 单连接 | 1000 次 stanza 往返 | p99 延迟 < 5ms，内存 < 2 MiB/连接 |
| TC-L-002 | L | I4 | T-PERF-002 | 1000 并发 c2s | 建立并保持 5 分钟 | 1000 个连接全部存活，峰值内存 < 512 MiB，GC 暂停 < 100ms |
| TC-L-003 | L | I4 | T-PERF-002 | 上一步 | 每连接发 10 条 | 10000 条全部送达，0 丢失，p99 < 50ms |
| TC-L-004 | L | I4 | T-PERF-002 | 断开全部 | 检查 | 会话/队列/fd 全部释放，内存回落至基线 ±10% |
| TC-L-005 | L | I4 | T-PERF-003 | 1 对 100 联系人扇出 | 发 100 条 | 10000 次投递全部完成，背压计数可断言 |
| TC-L-006 | L | I4 | T-PERF-004 | 1 万条作业队列积压（I4 用 `kind="noop"`，I7 换 AP 投递负载） | worker 处理 | 吞吐 ≥ 100 条/秒，队列深度单调下降 |
| TC-L-007 | L | I4 | T-PERF-005 | 基准结果 | 与基线对比 | 劣化 ≥20% 使 CI 失败 |
| TC-L-008 | L | I10 | T-PERF-006 | 7 天 soak | 持续连接/消息/投递 | 内存无上升趋势，错误率 < 0.01%，报告生成 |
| TC-L-009 | L | I10 | T-PERF-006 | soak 期间 | 每分钟采样 | 连接数/队列深度/延迟分位数序列完整 |
| TC-L-010 | L | I10 | T-PERF-006 | 长稳结束 | 检查 | 无泄漏、无 fd 泄漏、无死信暴增 |
| TC-L-011 | L | I10 | T-PERF-007 | 杀 worker | 故障注入 | 租约超时后任务重回 pending 并完成，仅处理一次 |
| TC-L-012 | L | I10 | T-PERF-007 | 断 DB | 故障注入 | 事务重试成功，外部副作用无重复 |
| TC-L-013 | L | I10 | T-PERF-007 | 断网 | 故障注入 | 退避重试后消息至少一次送达 |
| TC-L-014 | L | I10 | T-PERF-007 | 慢响应对端 | 故障注入 | 超时与熔断生效，恢复探测后解除 |
| TC-L-015 | L | I10 | T-PERF-008 | 两节点 | 1 万条消息 | 跨节点路由吞吐 ≥ 单节点 80%，一致性 100% |
| TC-L-016 | L | I10 | T-PERF-009 | 100 万行基线库 | 跑全部迁移 | 每步耗时登记，总耗时 < 上限，无锁表超时 |
| TC-L-017 | L | I10 | T-PERF-010 | 容量报告 | 检查 | 含 p50/p95/p99、内存、队列深度、已知瓶颈 |
| TC-L-018 | L | I10 | T-TEST-015 | chaos 报告 | 检查 | 每个注入场景有恢复时间与数据一致性结论 |
| TC-L-019 | L | I10 | T-CI-016 | nightly | 触发 | 长稳/互通/fuzz/迁移演练作业全绿 |
| TC-L-020 | L | I10 | T-CI-019 | 隔离环境 chaos | 执行 | 报告生成且不影响生产配置 |

## OPS — 运维验收

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-OPS-001 | E | I10 | T-OPS-001 | 干净机器 | `systemctl start messages` | 服务 active，`/readyz` 200，重启策略生效 |
| TC-OPS-002 | E | I10 | T-OPS-002 | `deploy/docker-compose.yml` | `docker compose up -d` | 服务+PG+反代全部 healthy，`/readyz` 200 |
| TC-OPS-003 | E | I10 | T-OPS-003 | nginx/caddy 配置 | 走反代访问 | TLS 终止成功，WS 升级路径可达，安全头齐全 |
| TC-OPS-004 | E | I10 | T-OPS-004 | `docs/ops.md` | 按文档检查章节 | 部署/配置/监控/告警/故障/容量 6 节齐全 |
| TC-OPS-005 | E | I10 | T-OPS-005 | 运行中的 DB | 备份 | 生成备份文件与校验和，退出 0 |
| TC-OPS-006 | E | I10 | T-OPS-005 | 上一步 | 删数据→恢复 | 行数/归档/时间线与备份前完全一致 |
| TC-OPS-007 | E | I10 | T-OPS-005 | 损坏备份 | 恢复 | 校验和失败并拒绝恢复，原数据不受损 |
| TC-OPS-008 | E | I10 | T-OPS-006 | v0.9.x 备份 | 升级→migrate→回归 | 版本表连续、`doctor` OK、回归全过 |
| TC-OPS-009 | E | I10 | T-OPS-006 | 升级后 | 回滚 | 恢复备份 + v0.9.x 二进制后服务可用 |
| TC-OPS-010 | E | I10 | T-OPS-006 | 手册 | 检查 | 含版本兼容表与"无向下迁移 SQL"声明 |
| TC-OPS-011 | E | I10 | T-OPS-007 | 证书到期前 | 热重载 | 新连接用新证书；到期告警触发 |
| TC-OPS-012 | E | I10 | T-OPS-008 | 日志轮转 | 检查 | 轮转生效、保留期正确、脱敏无正文 |
| TC-OPS-013 | E | I10 | T-OPS-009 | 容量文档 | 检查 | 连接数/配额/保留期推荐值与默认值一致 |
| TC-OPS-014 | E | I10 | T-OPS-010 | DB 断连 | 按 runbook 处置 | 恢复步骤可复现，`/healthz` 回到 ok |
| TC-OPS-015 | E | I10 | T-OPS-010 | worker 卡死/证书过期/队列积压 | 按 runbook | 3 个场景各有明确恢复命令与验证点 |
| TC-OPS-016 | E | I10 | T-OPS-010 | runbook 脚本 | 执行 | 全部退出 0，无手工猜测步骤 |
| TC-OPS-017 | E | I10 | T-OPS-011 | `docs/known-limitations.md` | 检查 | 未实现/实验性/生态差异三类齐全且公开 |
| TC-OPS-018 | E | I10 | T-OPS-012 | 干净机器 | 从零部署 | `/readyz` 200 |
| TC-OPS-019 | E | I10 | T-OPS-012 | 上一步 | `scripts/production-check.sh` | 退出 0 |
| TC-OPS-020 | E | I10 | T-OPS-012 | 部署演练日志 | 检查 | 每步耗时与结果可核对 |

## DOC — 文档与账本验收

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-DOC-001 | E | I1 | T-DOC-001 | I1 完成 | 检查三处账本 | `IMPLEMENTATION.md` 对应条目 `TESTED`；`protocol-matrix.md` 5 项 `done` 且有用例路径；`TRACEABILITY.md` I1 勾选 |
| TC-DOC-002 | E | I2 | T-DOC-002 | I2 完成 | 检查 | I2 的 XEP 条目与迁移登记同步，状态一致 |
| TC-DOC-003 | E | I4 | T-DOC-003 | 完成度脚本 | 生成报告 | 按迭代/包/协议的完成度表数值与实际勾选数一致 |
| TC-DOC-004 | E | I10 | T-DOC-004 | 协议矩阵 | 检查 | 全表 `done` 或明确已知限制，每行有用例路径与目标迭代 |
| TC-DOC-005 | E | I10 | T-DOC-005 | ADR 目录 | 检查 | 桥接语义/AP 签名过渡/多节点路由 3 篇 ADR 存在 |
| TC-DOC-006 | I | I1 | T-DOC-006 | 当前仓库文档 | 执行 `sh scripts/doc-consistency.sh` | 退出 0；随后逐项注入 9 类破坏（删一条用例引用、造一个悬空 TC、改一个用例迭代使其早于任务、造一个依赖环、把任务「用例」列改成与用例侧不一致、改 `tasks/README.md` 的计数、删 `TRACEABILITY.md` 账本里一个任务、删 `protocol-matrix.md` 一行、把版本 pin 改成错值）——9 次均非 0 退出且错误信息精确指出文件与条目 |
| TC-DOC-007 | E | I10 | T-DOC-007 | 客户端指南 | 检查 | 支持客户端列表、配置示例、FAQ 齐全 |
| TC-DOC-008 | E | I10 | T-DOC-008 | CHANGELOG | 检查 | I1–I10 版本号与 `package.meta` 对应 |
| TC-DOC-009 | E | I10 | T-DOC-009 | `AGENTS.md`/`PLAN.md` | 检查 | 阶段状态与新文档索引已回写，无冲突描述 |
| TC-DOC-010 | E | I10 | T-DOC-010 | LICENSE | 检查 | 依赖与规范引用清单存在 |

## PERF — 基准报告值

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-PERF-001 | L | I4 | T-PERF-001 | 基准数据 | 生成报告 | 单连接 p99 延迟与内存值写入 `docs/benchmarks/i4.md` |
| TC-PERF-002 | L | I4 | T-PERF-002 | 1000 并发数据 | 检查 | 连接数/内存峰值/GC 暂停 3 项均有数值 |
| TC-PERF-003 | L | I4 | T-PERF-002 | 同上 | 检查 | 10000 条送达率 100%，p99 有数值 |
| TC-PERF-004 | L | I4 | T-PERF-002 | 断开后 | 检查 | 内存回落值记录且与基线差 < 10% |
| TC-PERF-005 | L | I4 | T-PERF-003 | 扇出数据 | 检查 | 吞吐与背压次数有数值 |
| TC-PERF-006 | L | I4 | T-PERF-004 | 队列数据（I4 用 `kind="noop"`，I7 换 AP 投递负载） | 检查 | 吞吐 ≥ 100 条/秒，队列深度曲线完整 |
| TC-PERF-007 | L | I4 | T-PERF-005, T-CI-010 | 两次基准 | 对比 | 劣化 ≥20% 时 CI 非 0 |
| TC-PERF-008 | L | I10 | T-PERF-006 | soak 数据 | 检查 | p50/p95/p99 延迟分位数齐全 |
| TC-PERF-009 | L | I10 | T-PERF-006 | soak 数据 | 检查 | 错误率与内存趋势有数值且达标 |
| TC-PERF-010 | L | I10 | T-PERF-006 | soak 数据 | 检查 | fd/队列/死信 3 项无异常趋势 |
| TC-PERF-011 | L | I10 | T-PERF-007 | chaos 数据 | 检查 | 每个注入场景恢复时间有数值 |
| TC-PERF-012 | L | I10 | T-PERF-007 | chaos 数据 | 检查 | 消息至少一次且副作用不重复的结论可断言 |
| TC-PERF-013 | L | I10 | T-PERF-007 | chaos 数据 | 检查 | 租约超时重回 pending 的次数与预期一致 |
| TC-PERF-014 | L | I10 | T-PERF-007 | chaos 数据 | 检查 | 熔断恢复探测次数与配置一致 |
| TC-PERF-015 | L | I10 | T-PERF-008 | 双节点数据 | 检查 | 吞吐 ≥ 单节点 80%，一致性 100% |
| TC-PERF-016 | L | I10 | T-PERF-009 | 迁移数据 | 检查 | 每版迁移耗时与总耗时均登记 |
| TC-PERF-017 | L | I10 | T-PERF-010 | 最终报告 | 检查 | `docs/benchmarks/final.md` 存在且含 4 类指标 |
| TC-PERF-018 | L | I10 | T-PERF-010 | 最终报告 | 检查 | 已知瓶颈逐条列出且无隐藏失败项 |
| TC-PERF-019 | L | I10 | T-PERF-010 | 最终报告 | 检查 | 与 `docs/known-limitations.md` 交叉引用一致 |
| TC-PERF-020 | L | I10 | T-CI-020 | 完成度报告 | 检查 | 任务/用例/协议矩阵完成度数值与账本一致 |

## SEC — `TC-S-*` 与 `PLAN.md` §8 安全清单的对应

> `TC-S-001..060` 的逐条用例定义在本文件的 S 表中，并由 `docs/tasks/04-release.md` 的 `T-SEC-*` 行绑定；本节只登记「`PLAN.md` §8 清单 → 任务 → 用例区间」的反向追溯，不重复展开用例。

| `PLAN.md` §8 条目 | 任务 | 用例区间 |
| --- | --- | --- |
| 传输（TLS1.2+/热重载/c2s 强制/s2s 校验） | T-SEC-004, T-ENC-003, T-ENC-005, T-CONN-009 | TC-S-015..020（c2s 握手/套件/证书/私钥权限/热重载）, TC-S-018（I5 s2s 主机名）, TC-ENC-008..011, TC-CONN-021..029 |
| 认证与口令（SCRAM/节流/token 哈希） | T-SEC-003, T-AUTH-004, T-AUTH-007, T-AUTH-010 | TC-S-009..014（非 TLS 拒绝/错误 proof/重放/枚举计时/节流/PLAIN 禁用）, TC-AUTH-011..018, TC-AUTH-027..033 |
| 密钥管理（主密钥/AEAD/Actor 密钥轮换） | T-ENC-001, T-ENC-002, T-ENC-007, T-AUTH-008, T-AUTH-012 | TC-S-021..022（伪造通道绑定/篡改信封）, TC-ENC-001..007, TC-ENC-024, TC-AUTH-019..021, TC-AUTH-034 |
| 资源限制（stanza/速率/队列/HTTP/慢连接） | T-SEC-009, T-CONN-006, T-CONN-010, T-WEB-002 | TC-S-023..027（slowloris/慢速请求体/半开/stanza 速率/连接上限）, TC-CONN-034..043, TC-WEB-004..005, TC-WEB-021..022 |
| XMPP 防护（DTD/实体/JID 混淆/s2s 防放大/流头） | T-SEC-001, T-SEC-005, T-XMPP-009, T-XMPP-001 | TC-S-001..008（XML 攻击向量）, TC-S-029..034（s2s 伪造 from/非法 key/放大/未认证/证书域/黑名单）, TC-XMPP-053..062（JID 混淆）, TC-CONN-055（未支持 stanza） |
| 上传与出站抓取（路径穿越/类型/配额/SSRF） | T-SEC-008, T-SEC-007, T-WEB-018, T-WEB-003 | TC-S-039..054, TC-WEB-029..033, TC-WEB-039, TC-WEB-050 |
| 日志与隐私（不记正文/口令、关联 ID、审计、MAM 策略） | T-SEC-010, T-TELE-002, T-TELE-003, T-TELE-004, T-TELE-009, T-TELE-011, T-MSG-013 | TC-S-055（I10 全量搜索）, TC-E2E-014, TC-E2E-097, TC-TELE-006, TC-TELE-009, TC-TELE-030, TC-MSG-063 |
| 运维（`doctor`/优雅停机/备份/Prometheus） | T-OPS-*, T-ROOT-005, T-ROOT-009, T-TELE-005, T-TELE-012 | TC-OPS-001..020, TC-E2E-090..099, TC-ROOT-017, TC-ROOT-020, TC-TELE-025, TC-TELE-032 |
| 反滥用（限流/域策略/举报/审核/安全审计） | T-SEC-011, T-SEC-012, T-FED-013, T-S2S-009 | TC-S-056..060, TC-FED-054..057, TC-S2S-031..033, TC-BOT-015..017 |
