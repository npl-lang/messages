# 任务库 · 底座（ROOT / STOR / JOBS / TEST / TELE / DNS / WEB / PG / SCHEMA / CI）

> 图例与全局 DoD 见 `docs/tasks/README.md`；用例见 `docs/tests/01-foundation.md`；迭代定义见 `docs/EXECUTION-PLAN.md` §5/§6。
> 每行「交付 / 行为」中的 `IMPL §x` 指 `docs/IMPLEMENTATION.md` 对应章节，`XD §x` 指 `docs/XMPP-DETAIL.md`，`PLAN §x` 指 `docs/PLAN.md`。

## ROOT — 根组装层 `messages/*`、`src/main.scm`、`tests/*.scm`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-ROOT-001 | I1 | 配置扩展 | `lib/messages/config.sld` 增 `xmpp-port`(5222)、`xmpp-host`(127.0.0.1)、`allow-plaintext`(#f)、访问器与 `MESSAGES_XMPP_HOST`/`MESSAGES_XMPP_PORT`/`MESSAGES_ALLOW_PLAINTEXT` 覆盖；`config-valid?` 加"allow-plaintext 仅当 host 为 loopback" | — | TC-ROOT-001..006 |
| T-ROOT-002 | I1 | serve 组装 | `lib/messages/app.sld` `cmd-serve` 用 `lifecycle` supervisor 同时注册 HTTP 与 c2s 监听器；启动顺序 HTTP→c2s，失败回滚 | T-CONN-002 | TC-ROOT-010, TC-ROOT-014..015, TC-TEST-021 |
| T-ROOT-003 | I1 | hooks 接线 | `lib/messages/app.sld` 注册 `connection-stanza`→`messaging/router`、`session-closed`→registry 清理；只用 hook，不 import 兄弟服务 | T-ROOT-002, T-MSG-001 | TC-ROOT-008..009 |
| T-ROOT-004 | I1 | context 扩展 | `lib/messages/context.sld` 增 `context-registry/set-registry!`、`context-storage/set-storage!`、`context-jobs/set-jobs!` 的实际装配；`context-now` UTC epoch ms | — | TC-ROOT-007, TC-ROOT-016 |
| T-ROOT-005 | I1 | 优雅停机 | `lib/messages/lifecycle.sld` 补 `supervisor-stop!` 对在途连接排空（先停 accept，再排空出站队列再断链） | T-ROOT-002 | TC-ROOT-017 |
| T-ROOT-006 | I1 | CLI admin 子命令 | `lib/messages/cli.sld` `parse-cli` 支持 `admin add-user/disable-user/change-password` 与 `--password`；`tests/cli.scm` 落地（IMPL §1.6 的 TODO） | — | TC-ROOT-011..013 |
| T-ROOT-007 | I2 | CLI worker 与命令分发 | `app.sld` 的 `worker` 从 `cmd-not-ready` 改为真实 `jobs/worker` 启动；`admin` 分发到 `auth/account`；未知命令退出非零 | T-JOBS-001 | TC-ROOT-018 |
| T-ROOT-008 | I2 | TLS 配置项 | config 增 `tls-cert-file`/`tls-key-file`/`tls-min-version`/`tls-ca-file` 与环境变量；缺省时 `doctor` 给出明确提示 | T-ROOT-001 | TC-ROOT-019 |
| T-ROOT-009 | I2 | doctor 扩展 | `cmd-doctor` 增证书可读/有效期、迁移版本期望值、加密主密钥、c2s 端口可绑定检查；输出 `[OK]/[FAIL]` | T-ENC-001 | TC-E2E-029, TC-ROOT-020, TC-TELE-025 |
| T-ROOT-010 | I2 | main.scm 退出码 | `src/main.scm` 把 `run-app` 的 #f 映射为退出码 1；`--help`/`--version` 短路返回 0 | T-ROOT-006 | TC-ROOT-021 |
| T-ROOT-011 | I2 | after-commit → jobs | `hooks.sld` 的 `after-commit` 与 `jobs/enqueue!` 在事务提交后的唯一装配点 | T-JOBS-007 | TC-ROOT-022 |
| T-ROOT-012 | I4 | 旧配置兼容矩阵 | 逐版累积的配置回归测试：v0.1.0 的配置文件在 v0.4.0 可直接启动 | T-ROOT-001 | TC-ROOT-023 |
| T-ROOT-013 | I10 | 节点标识与多节点配置 | config 增 `node-id`/`cluster-notify-channel`；ctx 携带节点标识 | T-ROOT-001 | TC-ROOT-024, TC-TELE-022 |
| T-ROOT-014 | I10 | 连接排空升级 | `lifecycle.sld` 增 `drain!`：停止 accept、等待在途 stanza 落库、再退出 | T-ROOT-005 | TC-ROOT-025 |
| T-ROOT-015 | I4 | CLI 错误与用法 | `cli.sld` 未知选项报错文本、`cli-usage` 与命令列表一致、退出码语义 | T-ROOT-006 | TC-ROOT-026 |

## STOR — `pkgs/storage/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-STOR-001 | I1 | 迁移生成幂等 | `scripts/gen-migrations.scm` 与 `migration-data.sld` 一致性测试：新增 SQL 后生成物与源一致（IMPL §2.6 TODO） | — | TC-STOR-001..003, TC-STOR-013..015 |
| T-STOR-002 | I1 | 通用仓储助手 | `lib/storage/repository.sld`：`repo-insert!`/`repo-update!`/`repo-one`/`repo-list`，统一占位符改写（调用 `storage dialect`）、JSON TEXT 序列化、UTC ms 与 UUID v7；**同时固化既有方言/打开关闭契约的回归**：`dialect-by-name`/`placeholder`/`upsert-clause`/`bool->int`/`int->bool`/`now-ms`/`sqlite-pragmas`、`open-storage`/`close-storage`/未知 driver 报错、`repo-list` 分页参数校验（`page=999` 空表、`page-size=-1` 报错） | T-STOR-001 | TC-STOR-004..012, TC-STOR-035, TC-STOR-037..040 |
| T-STOR-003 | I1 | 账户仓储 | `lib/storage/accounts.sld`：`account-create!`/`account-by-username`/`account-disable!`，domain+username 唯一 | T-STOR-002, T-SCHEMA-001 | TC-STOR-030..031 |
| T-STOR-004 | I2 | 连接池 | `lib/storage/pool.sld`：`make-pool`/`pool-acquire`/`pool-release`/`pool-close-all`，上限、借还、断线重连（IMPL §2.7） | T-STOR-002 | TC-STOR-016..019 |
| T-STOR-005 | I2 | 事务重试 | `lib/storage/retry.sld`：`with-retry`/`retryable?` 按 `dbi-error-transient?`/SQLSTATE 40001 重试，23505 不重试 | T-STOR-004 | TC-STOR-020..024 |
| T-STOR-006 | I2 | Blob 抽象 | `lib/storage/blob.sld`：`blob-put`/`blob-get`/`blob-delete`，内容哈希分桶、去重、删除（IMPL §2.7） | T-STOR-002 | TC-STOR-025..029 |
| T-STOR-007 | I2 | JSON 列助手 | `lib/storage/json.sld`：写用 `(npl json)` 紧凑序列化，读回 `(npl json)` 解析；JSON 以 TEXT 存（PLAN §6.3） | T-STOR-002 | TC-STOR-036 |
| T-STOR-008 | I2 | 离线仓储 | `lib/storage/offline.sld`：`offline-insert!`/`offline-for`/`offline-delete!`，按 created_at 有序 | T-SCHEMA-003 | TC-STOR-079 |
| T-STOR-009 | I2 | 归档仓储 | `lib/storage/archive.sld`：`archive-append!`/`archive-query`（peer/时间窗口/RSM），`stanza_id` 唯一 | T-SCHEMA-004 | TC-STOR-080 |
| T-STOR-010 | I2 | 凭据仓储 | `lib/storage/credentials.sld`：argon2 哈希与 SCRAM 验证子读写，`scram-credentials` 按 mechanism 唯一 | T-SCHEMA-002 | TC-STOR-081 |
| T-STOR-011 | I2 | 事务 + after-commit 助手 | `lib/storage/transaction.sld`：`with-tx` 内收集 hook 参数、提交后统一 `hook-emit! 'after-commit` | T-STOR-005 | TC-STOR-033, TC-STOR-089 |
| T-STOR-012 | I2 | 审计仓储 | `lib/storage/audit.sld`：写 `audit_log`（actor/action/target/ts/correlation-id），只记管理动作 | T-STOR-002 | TC-STOR-032, TC-STOR-034 |
| T-STOR-013 | I3 | roster 仓储 | `lib/storage/roster.sld`：`roster-get/set/remove!`、`roster-version`，subscription/ask/groups | T-SCHEMA-006, T-SCHEMA-007 | TC-STOR-082 |
| T-STOR-014 | I3 | presence 仓储 | `lib/storage/presence.sld`：订阅状态机持久化与 probe 结果缓存 | T-SCHEMA-008 | TC-STOR-083 |
| T-STOR-015 | I3 | 屏蔽仓储 | `lib/storage/blocks.sld`：`block-add/remove/list`、`is-blocked?` | T-SCHEMA-009 | TC-STOR-084 |
| T-STOR-016 | I3 | SM 状态仓储 | `lib/storage/sm.sld`：`sm-state-get/put!`、TTL 过期清理 | T-SCHEMA-005 | TC-STOR-085 |
| T-STOR-017 | I3 | vCard/头像仓储 | `lib/storage/vcard.sld`：`vcard-get/set!`、avatar 数据与 hash | T-SCHEMA-010, T-SCHEMA-011 | TC-STOR-086 |
| T-STOR-018 | I3 | Caps 缓存仓储 | `lib/storage/caps.sld`：`caps-cache-get/put!` | T-SCHEMA-012 | TC-STOR-087 |
| T-STOR-019 | I3 | 表情回应仓储 | `lib/storage/reactions.sld`：`reactions-toggle!`、按用户唯一约束 | T-SCHEMA-013 | TC-STOR-088 |
| T-STOR-020 | I4 | 方言扩展 | `dialect.sld` 增 `RETURNING` 变体、批量分块、全文检索差异开关（差异只在 dialect） | T-STOR-002 | TC-STOR-049 |
| T-STOR-021 | I4 | PG 连接池 / prepared cache | `pool.sld` PG 分支：连接池上限、prepared statement 缓存、健康检查 | T-PG-006 | TC-PG-019, TC-STOR-090 |
| T-STOR-022 | I4 | 双后端契约套件 | `tests/contract/*.scm`：同一套仓储/迁移/事务用例跑 SQLite 与 PG | T-PG-011 | TC-STOR-041..046, TC-STOR-048, TC-STOR-050..060, TC-X-008 |
| T-STOR-023 | I4 | doctor 版本校验库 | `lib/storage/migrate-check.sld`：期望版本、缺失版本、乱序版本、失败回滚报告 | T-STOR-001 | TC-STOR-061 |
| T-STOR-024 | I5 | 域策略仓储 | `lib/storage/domain.sld`：`domain_policies`/`domain_blocks` 读写、优先级 | T-SCHEMA-014, T-SCHEMA-015 | TC-STOR-062 |
| T-STOR-025 | I6 | Actor 仓储 | `lib/storage/actors.sld`：本地/远端 actor、密钥 ID 与公钥缓存 | T-SCHEMA-016..018 | TC-STOR-063 |
| T-STOR-026 | I6 | 活动仓储 | `lib/storage/activities.sld`：`ap_activities` 按活动 id 唯一去重入库 | T-SCHEMA-019 | TC-STOR-064 |
| T-STOR-027 | I6 | 关注图仓储 | `lib/storage/follows.sld`：`follows` 作为 AP 联邦规范数据（PLAN §3.2） | T-SCHEMA-020 | TC-STOR-065 |
| T-STOR-028 | I7 | 帖子仓储 | `lib/storage/posts.sld`：`posts`/`post_media`/`post_tags`/`post_mentions` | T-SCHEMA-023..026 | TC-STOR-066 |
| T-STOR-029 | I7 | 时间线仓储 | `lib/storage/timelines.sld`：home/local/federated 投影与游标分页 | T-SCHEMA-029 | TC-STOR-067 |
| T-STOR-030 | I7 | ID 映射仓储 | `lib/storage/id-map.sld`：XMPP stanza/Atom id ↔ AP object id 双向唯一映射 | T-SCHEMA-031 | TC-STOR-068 |
| T-STOR-031 | I8 | PubSub 仓储 | `lib/storage/pubsub.sld`：nodes/affiliations/subscriptions/items/config | T-SCHEMA-033..037 | TC-STOR-069 |
| T-STOR-032 | I8 | MUC 仓储 | `lib/storage/muc.sld`：rooms/affiliations/config/history/invites | T-SCHEMA-038..042 | TC-STOR-070 |
| T-STOR-033 | I9 | 上传仓储 | `lib/storage/uploads.sld`：`uploads` 槽位状态、配额扣减、过期清理 | T-SCHEMA-044 | TC-STOR-071 |
| T-STOR-034 | I9 | OAuth 仓储 | `lib/storage/oauth.sld`：`oauth_clients/codes/tokens`，token 只存哈希 | T-SCHEMA-046..048 | TC-STOR-072 |
| T-STOR-035 | I10 | NOTIFY 封装 | `lib/storage/notify.sld`：PG `LISTEN/NOTIFY` 节点间路由消息（PLAN §6.2） | T-PG-008 | TC-STOR-073 |
| T-STOR-036 | I10 | 对象存储后端 | `blob.sld` 可选 S3 兼容后端，接口不变 | T-STOR-006 | TC-STOR-074 |
| T-STOR-037 | I10 | 备份助手 | `lib/storage/backup.sld`：SQLite `VACUUM INTO`、PG 备份命令封装、校验和 | T-STOR-002 | TC-CI-017, TC-STOR-075 |
| T-STOR-038 | I10 | 跨节点租约 | `lib/storage/lock.sld`：节点租约与心跳，防双写 | T-STOR-035 | TC-STOR-076 |
| T-STOR-039 | I10 | 全文检索可选 | `lib/storage/fts.sld`：`archive_messages`/`posts` 检索，差异集中在 dialect | T-STOR-020 | TC-STOR-077 |
| T-STOR-040 | I10 | 池/重试指标 | 池等待、重试次数、慢查询计数接入 telemetry | T-TELE-008 | TC-STOR-078 |

## JOBS — `pkgs/jobs/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-JOBS-001 | I2 | worker | `lib/jobs/worker.sld`：`make-worker`/`worker-start!`/`worker-stop!`/`poll-loop`，按队列并发 | T-STOR-005 | TC-JOBS-011..012 |
| T-JOBS-002 | I2 | 租约过期 | `lib/jobs/lease.sld`：`expire-leases!`/`requeue-expired`，超时重回 pending | T-JOBS-001 | TC-E2E-028, TC-JOBS-013..015 |
| T-JOBS-003 | I2 | 死信 | `lib/jobs/dead-letter.sld`：`dead-letter-list`/`retry-dead` | T-JOBS-001 | TC-JOBS-016..017 |
| T-JOBS-004 | I2 | handler 注册表 | `lib/jobs/handlers.sld`：kind→proc 注册、未知 kind 记死信而非崩溃 | T-JOBS-001 | TC-JOBS-031 |
| T-JOBS-005 | I2 | 队列限速 | 按队列并发上限与令牌速率；SQLite 单写者串行轮询 | T-JOBS-001 | TC-JOBS-020 |
| T-JOBS-006 | I2 | worker 优雅停机 | 收到 stop 后不再认领新任务，在途任务 ack/fail 完毕再退出 | T-JOBS-001 | TC-JOBS-032 |
| T-JOBS-007 | I2 | outbox 入队助手 | `lib/jobs/outbox.sld`：业务事务内写 outbox 行，提交后由 worker 认领（PLAN §6.2） | T-STOR-011 | TC-JOBS-037 |
| T-JOBS-008 | I4 | PG SKIP LOCKED | `claim!` PG 分支用 `FOR UPDATE SKIP LOCKED`；SQLite 保持单写者 | T-PG-006 | TC-STOR-047 |
| T-JOBS-009 | I7 | AP 投递 worker | `lib/jobs/delivery.sld`：按目标域聚合、同一目标顺序、不同目标并行 | T-JOBS-007 | TC-JOBS-021..023, TC-JOBS-026 |
| T-JOBS-010 | I7 | 429 / Retry-After | 尊重 `Retry-After` 设置 run_at；5xx 指数退避+抖动 | T-JOBS-009 | TC-JOBS-024, TC-JOBS-027 |
| T-JOBS-011 | I7 | 熔断与死信 | 404/410 标记远端失效，永久 4xx 记死信，连续失败域熔断 | T-JOBS-009 | TC-E2E-065, TC-JOBS-028 |
| T-JOBS-012 | I7 | 死信恢复 CLI | `messages admin dead-letter list / retry` | T-JOBS-003 | TC-JOBS-025, TC-JOBS-036 |
| T-JOBS-013 | I10 | 队列指标 | 积压、租约超时、死信数接入 `/metrics` | T-TELE-008 | TC-JOBS-033 |
| T-JOBS-014 | I10 | 多节点租约竞争 | 两 worker 同时 claim 同一任务只有一个成功 | T-STOR-038 | TC-JOBS-034 |
| T-JOBS-015 | I10 | 定时任务 | 周期性作业（过期清理、缓存刷新、证书重载检查）注册 | T-JOBS-001 | TC-JOBS-035 |
| T-JOBS-016 | I2 | P0 队列基线回归固化 | `pkgs/jobs` 现有 `queue.sld` 行为固化为回归：入队/认领/ack/fail、`backoff-ms` 退避表、`max-attempts` 转死信、`run_at` 定时、队列隔离、不存在 id 的幂等；本任务只补测试与断言，不改实现。**归属 I2 的理由**：I1 的任务都不改动 `pkgs/jobs`（`serve` 在 I1 不接 worker），队列代码首次被改动是 I2 的 `T-JOBS-001`，基线在其之前固化即可；与 I1 固化的 `T-TELE-012`/`T-TEST-016`（对应包在 I1 即被改动）同理 | — | TC-JOBS-001..010, TC-JOBS-018..019 |

## TEST — `pkgs/testkit/`、`tests/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-TEST-001 | I1 | 脚本化 XMPP 客户端 | `lib/testkit/xmpp-client.sld`：连接/流头/认证/bind/发 stanza/收 stanza/断言/关闭 | T-CONN-002 | TC-TEST-006, TC-TEST-016 |
| T-TEST-002 | I1 | 协议夹具 | `tests/fixtures/stream-valid.xml`、`stream-bad-dtd.xml`、`stanza-message.xml` 等（XD §7） | T-XMPP-001 | TC-TEST-004, TC-TEST-007..008, TC-TEST-017, TC-TEST-020 |
| T-TEST-003 | I1 | E2E harness | `tests/e2e/harness.sld`：起停服务进程、临时端口/DSN、超时与清理、transcript 记录 | T-TEST-001 | TC-TEST-022 |
| T-TEST-004 | I2 | golden 对比 | `lib/testkit/golden.sld`：确定性 XML/JSON 属性顺序快照对比 | T-TEST-002 | TC-TEST-011 |
| T-TEST-005 | I2 | 假 TLS | `lib/testkit/fake-tls.sld`：可控证书/握手失败/通道绑定值 | T-ENC-002 | TC-TEST-010 |
| T-TEST-006 | I2 | 假 DNS | `lib/testkit/fake-dns.sld`：`make-fake-resolver`、SRV/TXT 记录注入 | T-DNS-002 | TC-TEST-009 |
| T-TEST-007 | I2 | fake clock 增强 | `clock.sld` 增单调推进/定时器模拟，供租约与 SM TTL 用例使用 | — | TC-TEST-014 |
| T-TEST-008 | I3 | 夹具工厂 | `lib/testkit/factory.sld`：造账号/roster/消息/帖子，隔离每个用例 | T-STOR-002 | TC-TEST-023 |
| T-TEST-009 | I4 | Docker 互通夹具 | `tests/interop/docker-compose.yml` 与 Prosody/ejabberd/Mastodon 配置 | T-CI-005 | TC-X-001..005 |
| T-TEST-010 | I4 | 互通断言库 | `tests/interop/assert.sld`：XML/状态码/时间窗口断言封装 | T-TEST-009 | TC-X-011 |
| T-TEST-011 | I4 | fuzz 生成器 | `lib/testkit/fuzz.sld`：畸形 XML/超长属性/随机字节流可重放种子 | T-TEST-004 | TC-X-017 |
| T-TEST-012 | I4 | 压测客户端 | `tests/load/client.sld`：N 并发 c2s、消息扇出、延迟直方图 | T-TEST-001 | TC-TEST-024 |
| T-TEST-013 | I6 | AP 对端模拟器 | `lib/testkit/ap-peer.sld`：签名/验签/重放/篡改可配置的测试对端 | T-AP-002 | TC-X-031, TC-X-043 |
| T-TEST-014 | I4 | 双后端夹具 | `lib/testkit/dual-db.sld`：同一用例在 SQLite/PG 各跑一次 | T-PG-011 | TC-TEST-019 |
| T-TEST-015 | I10 | 故障注入器 | `lib/testkit/chaos.sld`：杀 worker、断 DB、断网、慢响应 | T-TEST-003 | TC-L-018 |
| T-TEST-016 | I1 | P0 testkit 基线回归固化 | `pkgs/testkit` 现有 `clock.sld`/`db.sld`/`fixtures.sld` 行为固化为回归：fake clock 取值/推进/设定、`with-test-db` 隔离与自动关闭、`fixture-path`/`fixture-string` 与越界拒绝、`(npl test)` 断言计数与失败退出码；本任务只补测试与断言，不改实现 | — | TC-TEST-001..003, TC-TEST-005, TC-TEST-012..013, TC-TEST-015, TC-TEST-018 |

## TELE — `pkgs/telemetry/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-TELE-001 | I1 | c2s 指标 | `metrics.sld` 注册 `xmpp_connections`/`xmpp_stanzas_total`，`/metrics` 输出 | T-ROOT-002 | TC-E2E-014, TC-TELE-026 |
| T-TELE-002 | I2 | 结构化日志 | `log.sld` 落地 `IMPL §5 TODO`：JSON 字段、级别过滤、默认不记录正文/口令 | — | TC-TELE-004..006, TC-TELE-018 |
| T-TELE-003 | I2 | 审计 | `lib/telemetry/audit.sld`：`audit-record!`/`audit-query` | T-STOR-012 | TC-TELE-008..009, TC-TELE-017, TC-TELE-023 |
| T-TELE-004 | I2 | 关联 ID | `lib/telemetry/trace.sld`：`with-correlation-id`，日志与审计贯穿 | T-TELE-002 | TC-TELE-007 |
| T-TELE-005 | I2 | health 汇总 | `/healthz` 汇总 DB/TLS/证书/worker；`/readyz` 增加迁移版本与监听器检查 | T-ROOT-009 | TC-TELE-032 |
| T-TELE-006 | I3 | stanza 速率指标 | 每连接速率、错误 stanza 计数、限流命中数 | T-TELE-001 | TC-TELE-027 |
| T-TELE-007 | I7 | 队列积压指标 | 投递队列深度、重试次数、死信计数 | T-JOBS-009 | TC-TELE-028 |
| T-TELE-008 | I10 | 告警钩子 | 死信/证书过期/租约超时的 hook → 告警通道（接口级） | T-TELE-005 | TC-TELE-029 |
| T-TELE-009 | I10 | 日志脱敏回归 | 断言消息正文、口令、token 不以任何级别出现在日志 | T-TELE-002 | TC-E2E-097, TC-TELE-030 |
| T-TELE-010 | I10 | 仪表盘与 runbook | `deploy/grafana-dashboard.json` 与指标说明文档 | T-TELE-005 | TC-TELE-024, TC-TELE-031 |
| T-TELE-011 | I1 | 日志脱敏基线 | 在 c2s 连接建立/关闭、认证失败、stanza 路由计数、`admin` 命令四处接入 `telemetry/log.sld`；**默认不记录消息正文、口令、token**（只记 JID、stanza id、类型、计数）；I1 复用现有 `make-logger`/`log!`，字段名规范化为 `ts`/`level`/`msg`（现实现输出 `severity`/`message`），级别过滤沿用现有 `rank` | T-TELE-001 | TC-E2E-014, TC-S-008 |
| T-TELE-012 | I1 | P0 遥测基线回归固化 | `pkgs/telemetry` 现有 `metrics.sld`/`health.sld` 行为固化为回归：注册/取值/自增/覆盖、Prometheus 文本、`/metrics` 的 `http_requests_total`、健康表与 `/healthz` 的 ok/degraded、非法指标名拒绝；本任务只补测试与断言，不改实现 | — | TC-TELE-001..003, TC-TELE-010..016, TC-TELE-019..020 |

## DNS — `pkgs/dns/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-DNS-001 | I2 | wire 补全 | `wire.sld` 增 `srv-rdata->record` 权重/优先级、TXT 多串、压缩指针回环检测 | — | TC-DNS-001..006, TC-DNS-012..016 |
| T-DNS-002 | I2 | resolver 缓存 TTL | `resolver.sld` 缓存按 TTL 过期、`cache-get/put!/clear!` | T-DNS-001 | TC-DNS-007 |
| T-DNS-003 | I2 | 超时重试 | UDP 查询超时重试、可配置服务器与超时 | T-DNS-002 | TC-DNS-017..018 |
| T-DNS-004 | I2 | resolv.conf 解析 | `default-servers` 解析与 8.8.8.8 回退 | T-DNS-003 | TC-DNS-008 |
| T-DNS-005 | I5 | SRV 排序 | `_xmpp-server._tcp`/`_xmpps-server._tcp` 优先级/权重排序 | T-DNS-001, T-DNS-002 | TC-DNS-009 |
| T-DNS-006 | I5 | SRV 缓存策略 | SRV 结果与 TTL 缓存，过期重查 | T-DNS-002 | TC-DNS-011, TC-DNS-019..020 |
| T-DNS-007 | I5 | 无 SRV 回退 | 回退 A/AAAA + 端口 5269/5270 | T-DNS-005 | TC-DNS-010 |
| T-DNS-008 | I5 | live 解析测试 | `tests/resolver-live.scm` 标记为可选网络用例（CI 默认跳过） | T-DNS-004 | TC-DNS-021 |
| T-DNS-009 | I6 | 出站 IP 绑定 | 出站抓取先解析再校验再绑定 IP，防 DNS rebinding（PLAN §7.2） | T-DNS-002 | TC-DNS-022 |
| T-DNS-010 | I6 | 重绑定防护 | 每跳重定向重新做私网判定与 IP 绑定 | T-DNS-009 | TC-DNS-023 |

## WEB — `pkgs/web/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-WEB-001 | I6 | 路由扩展 | `router.sld` 支持路径参数、方法、404/405 分离与路由优先级 | — | TC-WEB-001..002, TC-WEB-023 |
| T-WEB-002 | I6 | 中间件链 | `middleware.sld`：`wrap-middleware`、`body-limit`(413)、`rate-limit`(429)、`security-headers` | T-WEB-001 | TC-WEB-003..006, TC-WEB-021 |
| T-WEB-003 | I6 | 安全抓取器 | `fetch.sld`：`private-host?`/`safe-url?`/`safe-fetch`（禁自动重定向）、`fetch-json` | T-DNS-009 | TC-WEB-007..010, TC-WEB-013, TC-WEB-025 |
| T-WEB-004 | I6 | SSE 流式解析 | `sse.sld`：`parse-sse-events` 与 chunked 增量回调队列 | — | TC-WEB-011, TC-WEB-036 |
| T-WEB-005 | I6 | HTTPS 服务 | `lib/web/server.sld`：`start-server`/`stop-server`/`make-app`，用 `(npl tls)` 服务端配置或反代终止 | T-WEB-001 | TC-E2E-059, TC-WEB-014..015, TC-WEB-019, TC-WEB-022, TC-WEB-024, TC-WEB-042 |
| T-WEB-006 | I6 | multipart 解析 | `lib/web/multipart.sld`：`parse-multipart`/`validate-part`，流式、大小上限 | T-WEB-005 | TC-WEB-017..018, TC-WEB-038 |
| T-WEB-007 | I6 | HTML 净化 | `lib/web/sanitize.sld`：`sanitize-html` 白名单标签/属性、去脚本 | — | TC-WEB-016, TC-WEB-034 |
| T-WEB-008 | I6 | 静态与媒体响应 | 静态资源、`/media/{id}` 范围请求与 content-type | T-WEB-005 | TC-WEB-020 |
| T-WEB-009 | I6 | 反代信任 | 仅信任配置内代理的 `X-Forwarded-*`，否则以连接地址为准 | T-WEB-005 | TC-WEB-046 |
| T-WEB-010 | I6 | 流式响应客户端 | 出站 chunked 增量回调、总大小/时间上限 | T-WEB-003 | TC-WEB-047 |
| T-WEB-011 | I6 | 请求关联 ID | 入站生成/透传 correlation-id 并交给 telemetry | T-TELE-004 | TC-WEB-048 |
| T-WEB-012 | I6 | 错误响应规范 | 404/405/413/429/500 统一结构与 `Retry-After` | T-WEB-002 | TC-WEB-049 |
| T-WEB-013 | I6 | 内容协商 | `Accept: application/activity+json` vs `text/html` 分支 | T-WEB-005 | TC-WEB-053 |
| T-WEB-014 | I6 | 重定向逐跳校验 | 出站重定向每跳重做 SSRF 校验与大小/时间上限 | T-WEB-003 | TC-WEB-012 |
| T-WEB-015 | I7 | magic bytes 校验 | `lib/web/media.sld`：媒体类型白名单 + 魔数校验 | T-WEB-010 | TC-WEB-050 |
| T-WEB-016 | I7 | 媒体代理 | 缓存远端媒体，大小上限、失效回源 | T-WEB-003 | TC-WEB-051 |
| T-WEB-017 | I9 | WebSocket 升级 | `lib/web/websocket.sld`：`ws-upgrade`、帧编解码、ping/pong 保活 | T-WEB-005 | TC-E2E-089, TC-WEB-026..028, TC-X-056 |
| T-WEB-018 | I9 | 上传槽位 | `lib/web/upload.sld`：`issue-slot`/`validate-upload`、一次性槽位、过期、配额 | T-STOR-033 | TC-E2E-082..084, TC-WEB-029..030, TC-WEB-033, TC-WEB-039, TC-WEB-043..044, TC-X-057 |
| T-WEB-019 | I9 | multipart 流式落盘 | 分块写 blob、中途断开不产生完整文件 | T-WEB-006, T-STOR-006 | TC-WEB-032 |
| T-WEB-020 | I9 | CORS/CSRF | 管理 API 的 CORS 白名单、CSRF token 校验 | T-WEB-002 | TC-WEB-052 |
| T-WEB-021 | I9 | WS 心跳与半开清理 | 心跳超时清理半开连接 | T-WEB-017 | TC-WEB-040 |
| T-WEB-022 | I9 | 上传配额 | 按账号配额扣减与超限 413 | T-WEB-018 | TC-WEB-031 |
| T-WEB-023 | I9 | WS 帧边界 | 分片帧、控制帧、超长帧、非法 opcode 拒绝 | T-WEB-017 | TC-WEB-037 |

## PG — `pkgs/dbi-postgresql/`

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-PG-001 | I4 | 构建脚本 | `CMakeLists.txt` `find_package(PostgreSQL)` 真链接 libpq；无 libpq 时构建桩并明确报错 | — | TC-PG-004 |
| T-PG-002 | I4 | C bridge 基础 | `src/postgres_bridge.c`：`npl_pg_close/exec` | T-PG-001 | TC-PG-005..006 |
| T-PG-003 | I4 | 预处理 | `npl_pg_prepare/bind/step` | T-PG-002 | TC-PG-007, TC-PG-013, TC-PG-017 |
| T-PG-004 | I4 | 元数据 | `npl_pg_colnames/changes/lastid` | T-PG-003 | TC-PG-008 |
| T-PG-005 | I4 | 结构化错误 | `npl_pg_error_info` + `dbi-driver-set-error-info!` SQLSTATE 映射（40001/23505/23503） | T-PG-003 | TC-PG-009..011, TC-PG-016 |
| T-PG-006 | I4 | 驱动注册 | `lib/dbi-postgresql/driver.sld`：`postgresql-available?`/`register-postgresql-driver!`，全部 DBI 契约函数 | T-PG-005 | TC-PG-002, TC-PG-020 |
| T-PG-007 | I4 | 事务 | 事务开始/提交/回滚与 `dbi-with-transaction` 兼容 | T-PG-006 | TC-PG-014 |
| T-PG-008 | I10 | LISTEN/NOTIFY | `npl_pg_notify/listen` 与 `storage/notify.sld` 对接 | T-PG-006 | TC-PG-021 |
| T-PG-009 | I4 | 健康检查 | 连接探活与断线重连 | T-PG-006 | TC-PG-015 |
| T-PG-010 | I4 | prepared cache | 语句缓存键与失效 | T-PG-003 | TC-PG-022 |
| T-PG-011 | I4 | 契约测试 | `tests/postgres.scm`：双后端同套仓储/迁移/并发租约用例 | T-PG-006 | TC-PG-012, TC-PG-018, TC-X-007 |
| T-PG-012 | I4 | 不可用降级 | 无 libpq 时 `postgresql-available?`=#f、open 抛明确错误、`doctor` 明确 FAIL | T-PG-006 | TC-PG-001, TC-PG-003 |

## SCHEMA — `pkgs/storage/migrations/`（每任务 = 一个 SQL 源文件 + 生成 + 登记 + 断言）

> 统一流程：`AGENTS.md` §7.3 与 `docs/schema-migrations.md` §3；版本号连续，SQL 用可移植子集，`IF NOT EXISTS`，单事务执行，双后端（I4 起）通过才算完成。

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-SCHEMA-001 | I1 | 0005 凭据 | `0005_account_credentials.sql`：`account_credentials(account_id, argon2_hash, created_at)` | — | TC-SCHEMA-001 |
| T-SCHEMA-002 | I2 | 0006 SCRAM | `0006_scram_credentials.sql`：`scram_credentials(account_id, mechanism, salt, iterations, stored_key, server_key)` | T-SCHEMA-001 | TC-SCHEMA-002 |
| T-SCHEMA-003 | I2 | 0007 离线 | `0007_offline_messages.sql`：`offline_messages(id, owner, sender, stanza, created_at)` | T-SCHEMA-001 | TC-SCHEMA-003 |
| T-SCHEMA-004 | I2 | 0008 归档 | `0008_archive_messages.sql`：`archive_messages(id, owner, peer, direction, ts, stanza, stanza_id, source)` + 索引 | T-SCHEMA-003 | TC-SCHEMA-004 |
| T-SCHEMA-005 | I2 | 0009 SM | `0009_sm_states.sql`：`sm_states(id, h, node, expires_at)` | T-SCHEMA-003 | TC-SCHEMA-005 |
| T-SCHEMA-006 | I3 | 0010 roster | `0010_roster_items.sql`：`roster_items(owner, jid, subscription, ask, groups)` | T-SCHEMA-004 | TC-SCHEMA-006 |
| T-SCHEMA-007 | I3 | 0011 roster 版本 | `0011_roster_versions.sql`：`roster_versions(owner, version)` | T-SCHEMA-006 | TC-SCHEMA-007 |
| T-SCHEMA-008 | I3 | 0012 订阅 | `0012_presence_subscriptions.sql`：待处理订阅与 probe | T-SCHEMA-006 | TC-SCHEMA-008 |
| T-SCHEMA-009 | I3 | 0013 屏蔽 | `0013_blocks.sql`：`blocks(owner, jid, created_at)` | T-SCHEMA-006 | TC-SCHEMA-009 |
| T-SCHEMA-010 | I3 | 0014 vCard | `0014_vcards.sql`：`vcards(owner, xml, updated_at)` | T-SCHEMA-006 | TC-SCHEMA-010 |
| T-SCHEMA-011 | I3 | 0015 头像 | `0015_avatar_data.sql`：`avatar_data(owner, hash, data, type)` | T-SCHEMA-010 | TC-SCHEMA-011 |
| T-SCHEMA-012 | I3 | 0016 caps | `0016_caps_cache.sql`：`caps_cache(node, ver, features)` | T-SCHEMA-006 | TC-SCHEMA-012 |
| T-SCHEMA-013 | I3 | 0017 表情 | `0017_message_reactions.sql`：`message_reactions(stanza_id, actor, emoji, created_at)` 唯一约束 | T-SCHEMA-004 | TC-SCHEMA-013 |
| T-SCHEMA-014 | I5 | 0018 域策略 | `0018_domain_policies.sql`：`domain_policies(domain, policy, rate, updated_at)` | T-SCHEMA-009 | TC-SCHEMA-014 |
| T-SCHEMA-015 | I5 | 0019 域黑名单 | `0019_domain_blocks.sql`：`domain_blocks(domain, reason, created_at)` | T-SCHEMA-014 | TC-SCHEMA-015 |
| T-SCHEMA-016 | I6 | 0020 actors | `0020_actors.sql`：`actors(id, domain, username, type, ...)` | T-SCHEMA-004 | TC-SCHEMA-016 |
| T-SCHEMA-017 | I6 | 0021 actor 密钥 | `0021_actor_keys.sql`：`actor_keys(actor_id, key_id, public_pem, private_sealed, created_at)` | T-SCHEMA-016 | TC-SCHEMA-017 |
| T-SCHEMA-018 | I6 | 0022 远端 actor | `0022_remote_actors.sql`：`remote_actors(id, actor_uri, inbox, shared_inbox, public_key, fetched_at)` | T-SCHEMA-016 | TC-SCHEMA-018 |
| T-SCHEMA-019 | I6 | 0023 活动 | `0023_ap_activities.sql`：`ap_activities(id UNIQUE, type, actor, raw, received_at)` | T-SCHEMA-018 | TC-SCHEMA-019 |
| T-SCHEMA-020 | I6 | 0024 follows | `0024_follows.sql`：`follows(actor, target, state, created_at)` 作为 AP 联邦规范数据 | T-SCHEMA-019 | TC-SCHEMA-020 |
| T-SCHEMA-021 | I6 | 0025 投递 | `0025_ap_deliveries.sql`：`ap_deliveries(id, target_domain, activity_id, state, attempts, run_at)` | T-SCHEMA-019 | TC-SCHEMA-021 |
| T-SCHEMA-022 | I6 | 0026 媒体缓存 | `0026_media_fetch_cache.sql`：`media_fetch_cache(url, blob_key, type, fetched_at)` | T-SCHEMA-019 | TC-SCHEMA-022 |
| T-SCHEMA-023 | I7 | 0027 posts | `0027_posts.sql`：`posts(id, actor, content, visibility, in_reply_to, published, updated, ap_uri)` | T-SCHEMA-020 | TC-SCHEMA-023 |
| T-SCHEMA-024 | I7 | 0028 媒体 | `0028_post_media.sql`：`post_media(post_id, blob_key, type, alt)` | T-SCHEMA-023 | TC-SCHEMA-024 |
| T-SCHEMA-025 | I7 | 0029 话题 | `0029_post_tags.sql`：`post_tags(post_id, tag)` | T-SCHEMA-023 | TC-SCHEMA-025 |
| T-SCHEMA-026 | I7 | 0030 提及 | `0030_post_mentions.sql`：`post_mentions(post_id, actor)` | T-SCHEMA-023 | TC-SCHEMA-026 |
| T-SCHEMA-027 | I7 | 0031 点赞 | `0031_likes.sql`：`likes(actor, post_id, created_at)` 唯一约束 | T-SCHEMA-023 | TC-SCHEMA-027 |
| T-SCHEMA-028 | I7 | 0032 转发 | `0032_announces.sql`：`announces(actor, post_id, created_at)` | T-SCHEMA-023 | TC-SCHEMA-028 |
| T-SCHEMA-029 | I7 | 0033 时间线 | `0033_timelines.sql`：`timelines(owner, post_id, scope, ts)` + 索引 | T-SCHEMA-023 | TC-SCHEMA-029 |
| T-SCHEMA-030 | I7 | 0034 远端对象 | `0034_remote_objects.sql`：`remote_objects(uri, type, raw, fetched_at)` | T-SCHEMA-018 | TC-SCHEMA-030 |
| T-SCHEMA-031 | I7 | 0035 ID 映射 | `0035_id_map.sql`：`id_map(xmpp_id, ap_uri, direction, created_at)` 双向唯一 | T-SCHEMA-023 | TC-SCHEMA-031 |
| T-SCHEMA-032 | I7 | 0036 举报 | `0036_reports.sql`：`reports(id, reporter, target_uri, reason, state, created_at)` | T-SCHEMA-030 | TC-SCHEMA-032 |
| T-SCHEMA-033 | I8 | 0037 pubsub 节点 | `0037_pubsub_nodes.sql`：`pubsub_nodes(node, owner, access_model, created_at)` | T-SCHEMA-013 | TC-SCHEMA-033 |
| T-SCHEMA-034 | I8 | 0038 归属 | `0038_pubsub_affiliations.sql`：`pubsub_affiliations(node, jid, affiliation)` | T-SCHEMA-033 | TC-SCHEMA-034 |
| T-SCHEMA-035 | I8 | 0039 订阅 | `0039_pubsub_subscriptions.sql`：`pubsub_subscriptions(node, jid, state, options)` | T-SCHEMA-033 | TC-SCHEMA-035 |
| T-SCHEMA-036 | I8 | 0040 条目 | `0040_pubsub_items.sql`：`pubsub_items(node, item_id, payload, published)` + RSM 索引 | T-SCHEMA-033 | TC-SCHEMA-036 |
| T-SCHEMA-037 | I8 | 0041 节点配置 | `0041_pubsub_node_config.sql`：`pubsub_node_config(node, key, value)` | T-SCHEMA-033 | TC-SCHEMA-037 |
| T-SCHEMA-038 | I8 | 0042 MUC 房间 | `0042_muc_rooms.sql`：`muc_rooms(room_jid, config_json, created_at)` | T-SCHEMA-033 | TC-SCHEMA-038 |
| T-SCHEMA-039 | I8 | 0043 MUC 归属 | `0043_muc_affiliations.sql`：`muc_affiliations(room_jid, jid, affiliation)` | T-SCHEMA-038 | TC-SCHEMA-039 |
| T-SCHEMA-040 | I8 | 0044 MUC 配置 | `0044_muc_room_config.sql`：`muc_room_config(room_jid, key, value)` | T-SCHEMA-038 | TC-SCHEMA-040 |
| T-SCHEMA-041 | I8 | 0045 MUC 历史 | `0045_muc_history.sql`：`muc_history(id, room_jid, sender, stanza, ts, stanza_id)` | T-SCHEMA-038 | TC-SCHEMA-041 |
| T-SCHEMA-042 | I8 | 0046 邀请 | `0046_muc_invites.sql`：`muc_invites(room_jid, inviter, invitee, ts)` | T-SCHEMA-038 | TC-SCHEMA-042 |
| T-SCHEMA-043 | I8 | 0047 书签 | `0047_bookmarks.sql`：`bookmarks(owner, jid, name, autojoin)` | T-SCHEMA-037 | TC-SCHEMA-043 |
| T-SCHEMA-044 | I9 | 0048 上传 | `0048_uploads.sql`：`uploads(id, owner, type, size, sha256, blob_key, status, expires_at)` | T-SCHEMA-024 | TC-SCHEMA-044 |
| T-SCHEMA-045 | I9 | 0049 推送节点 | `0049_push_nodes.sql`：`push_nodes(owner, node, pubsub_service, state)` | T-SCHEMA-037 | TC-SCHEMA-045 |
| T-SCHEMA-046 | I9 | 0050 OAuth 客户端 | `0050_oauth_clients.sql`：`oauth_clients(id, secret_hash, redirect_uri, scopes)` | T-SCHEMA-032 | TC-SCHEMA-046 |
| T-SCHEMA-047 | I9 | 0051 授权码 | `0051_oauth_codes.sql`：`oauth_codes(code_hash, client_id, account, pkce, expires_at)` | T-SCHEMA-046 | TC-SCHEMA-047 |
| T-SCHEMA-048 | I9 | 0052 OAuth token | `0052_oauth_tokens.sql`：`oauth_tokens(token_hash, client_id, account, scopes, expires_at)` | T-SCHEMA-046 | TC-SCHEMA-048 |
| T-SCHEMA-049 | I10 | 0053 settings | `0053_settings.sql`：`settings(key, value, updated_at)` | T-SCHEMA-048 | TC-SCHEMA-049 |
| T-SCHEMA-050 | I10 | 0054 invites | `0054_invites.sql`：`invites(code_hash, uses, expires_at)` | T-SCHEMA-049 | TC-SCHEMA-050 |
| T-SCHEMA-051 | I10 | 0055 节点注册 | `0055_node_registry.sql`：`node_registry(node_id, last_seen, meta)` | T-SCHEMA-049 | TC-SCHEMA-051 |
| T-SCHEMA-052 | I10 | 0056 审计索引 | `0056_audit_log_index.sql`：`audit_log` 的 actor/时间索引（只增索引不改列） | T-SCHEMA-049 | TC-SCHEMA-052 |
| T-SCHEMA-053 | I4 | 迁移版本校验工具 | `scripts/check-migrations.sh`：版本连续、生成物与源一致、登记表行数一致 | T-STOR-023 | TC-CI-011..012, TC-SCHEMA-053 |
| T-SCHEMA-054 | I10 | 升级演练脚本 | `scripts/upgrade-rehearsal.sh`：从任意旧版本备份→migrate→doctor→全量回归 | T-STOR-023 | TC-E2E-092, TC-SCHEMA-054 |
| T-SCHEMA-055 | I10 | 迁移性能登记 | 每版迁移在 100 万行基线库上的耗时登记 | T-PERF-010 | TC-SCHEMA-055 |
| T-SCHEMA-056 | I10 | 版本登记表定稿 | `docs/schema-migrations.md` 全表补齐"涉及表/说明/对应迭代" | T-SCHEMA-001..052 | TC-SCHEMA-056 |

## CI — 脚本与流水线

| ID | 迭代 | 标题 | 交付 / 行为 | 依赖 | 用例 |
| --- | --- | --- | --- | --- | --- |
| T-CI-001 | I1 | 门禁脚本 | `scripts/check.sh`：`npl pkg check && npl build --lib && npl test` | — | TC-CI-001..003, TC-CI-014 |
| T-CI-002 | I1 | 全包测试清单 | 逐包核对 `package.meta` 的 `(tests ...)` 声明与新测试文件一致 | T-CI-001 | TC-CI-021 |
| T-CI-003 | I1 | pkg 纪律检查 | 改过 `package.meta` 时校验 `package.lock` 已更新、resolve 可复现 | T-CI-001 | TC-CI-004 |
| T-CI-004 | I1 | 演示脚本纳入 | `scripts/two-user-demo.sh` 作为 PR 必跑项 | T-E2E-001 | TC-CI-022 |
| T-CI-005 | I4 | CI 配置 | `scripts/ci.sh` + CI 工作流：`check.sh` → 单测 → 集成 → E2E → 双后端 | T-CI-001 | TC-CI-006 |
| T-CI-006 | I4 | 双后端矩阵 | CI 起 PG 服务容器，`TC-STOR-052..060` 与 `TC-PG-*` 全跑 | T-TEST-014 | TC-CI-005, TC-X-013 |
| T-CI-007 | I4 | 互通容器作业 | `tests/interop/` 脚本容器化，可单独触发 | T-TEST-009 | TC-CI-007..009, TC-X-006, TC-X-009 |
| T-CI-008 | I4 | golden 快照检查 | 夹具快照差异导致 CI 失败并打印 diff | T-TEST-004 | TC-X-012 |
| T-CI-009 | I4 | 覆盖率登记 | 按包/按迭代统计用例数与通过率，写入 `TRACEABILITY.md` | T-DOC-003 | TC-CI-023 |
| T-CI-010 | I4 | 基准回归 | 千级并发基准结果入库，劣化超过阈值失败 | T-PERF-002 | TC-PERF-007, TC-X-015 |
| T-CI-011 | I4 | 安全用例作业 | `TC-S-*` 作为独立可触发作业 | T-SEC-002 | TC-X-018 |
| T-CI-012 | I4 | 多平台构建 | macOS/Linux 两平台 `npl build --lib` | T-CI-005 | TC-X-014 |
| T-CI-013 | I4 | 缓存与超时 | 构建缓存键、作业超时、日志保留策略 | T-CI-005 | TC-X-020 |
| T-CI-014 | I4 | 分支保护规则 | 发布门禁脚本与分支保护文档 | T-CI-005 | TC-CI-010, TC-X-019 |
| T-CI-015 | I10 | 发布门禁 | 全量回归 + 互通 + 安全 + 负载 + 文档一致性一次跑完 | T-CI-005 | TC-CI-015, TC-E2E-090 |
| T-CI-016 | I10 | nightly | 长稳/互通/fuzz/迁移演练 nightly 作业 | T-CI-015 | TC-CI-016, TC-L-019 |
| T-CI-017 | I10 | 制品与版本号 | 版本号来自 `package.meta`，tag 与 `EXECUTION-PLAN.md` 版本对应 | T-CI-015 | TC-CI-019 |
| T-CI-018 | I10 | 升级演练作业 | `scripts/upgrade-rehearsal.sh` 在 CI 跑 | T-SCHEMA-054 | TC-CI-018 |
| T-CI-019 | I10 | 故障注入作业 | chaos 用例在隔离环境跑并出报告 | T-TEST-015 | TC-L-020 |
| T-CI-020 | I10 | 完成度报告 | 自动生成任务/用例/协议矩阵完成度报告 | T-DOC-003 | TC-PERF-020 |
