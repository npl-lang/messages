# npl-messages 完整实现清单（自包含穷尽版）

> 本文把 `docs/PLAN.md` 展开为：**每个文件写什么、每个函数做什么、用什么用例验证**。
> 本文自包含：XMPP 全部细节内联在 §9，不依赖其他文档。
> 状态：`TESTED` 单测通过；`BUILT` 编译通过未端到端验证；`STUB` 桩；`TODO` 未实现。
> 完成判定见 §24。**没有用例或期望值的条目不合格。**
> 执行顺序与编号化拆分见 `docs/EXECUTION-PLAN.md` / `docs/tasks/`；逐条用例与期望值见 `docs/tests/`；完成状态账本见 `docs/TRACEABILITY.md`。

---

## 0. 通用约定

- 语言：NPL（R7RS-small 基础，但 NPL 支持的所有构造都可用：`(npl match)`、`(npl record)`、`(npl format)`、`(npl keyword)` 等）。
- 金额/精确值：精确整数或有理数或 `(npl decimal)`，禁止 inexact 参与精确语义。
- 时间：UTC epoch 毫秒整数。ID：`(npl uuid)` v7 文本。布尔落库 `0/1`。
- XML：禁 DTD/注释/PI；stanza 默认上限 64 KiB、深度 32、属性 64。
- 错误 stanza 类型：`cancel`/`continue`/`modify`/`auth`。
- 每个条目必须给出：函数签名 → 作用 → 用例（输入 → 期望输出）。

---

## 1. 根包 `messages/*`

### 1.1 `lib/messages/config.sld` — `TESTED`
- `config? obj` → 是否配置记录。
- `default-config` → 默认配置：`domain=localhost`、`data-dir=./data`、`db-driver=sqlite3`、`db-dsn=./data/messages.db`、`log-level=info`、`xmpp-port=5222`、`xmpp-host=127.0.0.1`、`allow-plaintext=#f`、`http-host=127.0.0.1`、`http-port=8080`（共 10 项）。
- `config-from-alist al` → 规范化 S 表达式配置为内部点对 alist；支持 `(db (driver X) (dsn Y))`、`(xmpp (port N) (host H) (allow-plaintext #t/#f))`、`(http (host H) (port P))`。
- `load-config path` → 读文件；`path=#f` 或文件不存在时用默认；应用环境变量覆盖。
- `config-ref cfg key [default]` → 通用取值。
- `config-domain/data-dir/driver/dsn/log-level/xmpp-port/xmpp-host/allow-plaintext/http-host/http-port cfg` → 字段访问器。
- `config->alist cfg` → 内部 alist（10 项）。
- `config-valid? cfg` → 域名非空、driver∈{sqlite3,postgresql}、端口 1..65535，且 `allow-plaintext` 仅在 `xmpp-host` 为回环（localhost/::1/127.0.0.0/8）时为真（I1 偏离，EXECUTION-PLAN §5.7）。
- 环境变量：`MESSAGES_DOMAIN`、`MESSAGES_DATA_DIR`、`MESSAGES_DB_DRIVER`、`MESSAGES_DB_DSN`、`MESSAGES_LOG_LEVEL`、`MESSAGES_XMPP_PORT`、`MESSAGES_XMPP_HOST`、`MESSAGES_ALLOW_PLAINTEXT`（`1`/`true`/`#t`/`yes`→#t）、`MESSAGES_HTTP_HOST`、`MESSAGES_HTTP_PORT`。
- 用例（`tests/config.scm`，TC-ROOT-001..006）：10 字段默认值与 10 项 alist；嵌套 db/xmpp 解析与缺省回退；嵌套/扁平 http 输入；5 项环境变量覆盖 + 新增 2 项；4 类非法值精确 `#f` + 端口边界与明文回环校验；三种 `load-config` 路径。实测（2026-12-21）：`npl test --all` → 18 passed（子包全量） / 0 failed，输出无 `FAIL`。

### 1.2b `lib/messages/context.sld` — `TESTED`（T-ROOT-004）
- 新增 `context-registry`/`set-registry!`（连同 storage/jobs/now）；实测 `npl test --all` 36 passed。
- `make-context config hooks` → 组装 ctx（now 过程、logger、storage/jobs 占位）。
- `context-domain ctx` → config 里的域名。
- `context-now ctx` → 当前 UTC epoch 毫秒。
- `context-log ctx severity message . fields` → 级别过滤后输出。
- `make-default-logger level` → 生成 logger。
- `context-config/hooks/storage/set-storage!/jobs/set-jobs!` → 访问器。
- 用例（`tests/smoke.scm`）：domain=`localhost`；`context-now > 0`。

### 1.3 `lib/messages/hooks.sld` — `TESTED`
- `make-hooks` → 空总线（sync/after-commit 两张表）。
- `hook-register! hooks phase event proc` → phase∈{`sync`,`after-commit`}，按注册顺序追加。
- `hook-emit! hooks phase event . args` → 顺序调用，返回结果列表。
- `hook-count hooks phase event` → 订阅数。
- `hook-clear! hooks` → 清空。
- 用例（`tests/hooks.scm`）：两个 sync hook 顺序与返回值；after-commit 隔离；未知事件返回 `()`；清空后计数 0。

### 1.4 `lib/messages/lifecycle.sld` — `TESTED`
- `make-supervisor` → 空 supervisor。
- `supervisor-register! sup name start-thunk stop-thunk` → 注册组件。
- `supervisor-start! sup` → 顺序启动；异常回滚已启动组件并置 `failed`。
- `supervisor-stop! sup` → 逆序停止，单个异常吞掉。
- `supervisor-state/components` → 访问器。
- 用例（`tests/smoke.scm`）：启动顺序 `(b a)`；停止顺序 `(stop-a stop-b b a)`；状态 `running→stopped`。

### 1.5 `lib/messages/bridge.sld` — `BUILT`
- `bridge-rules` → 规则 alist：
  `follow-remote-same-software→roster-subscription-both`、
  `follow-remote-pure-ap→microblog-contact-only`、
  `follow-remote-pure-xmpp→roster-only`、
  `post-public→create-note-as-public`、
  `post-followers-only→create-note-to-followers`、
  `reply→create-note-in-reply-to`、`like→like`、`announce→announce`、
  `retract→delete-tombstone`、`edit→update-note`、`media→document-attachment`。
- `bridge-translate . args` → `TODO`，P3 实现：XMPP↔AP 事件翻译、ID 映射、防回环。
- 用例（`tests/smoke.scm`）：规则首项；P3 补 ID 映射与防回环用例。

### 1.6 `lib/messages/cli.sld` — `TESTED`
- `parse-cli args` → 识别 `--config PATH`、`--config=PATH`、`-v/--verbose`、`-h/--help`、`-V/--version`、`--`；首个非选项为命令，其余为 `rest`。
- `cli-command/config-path/verbose?/help?/version?/rest cli` → 访问器。
- `cli-usage` → 帮助文本。
- 用例（`tests/cli.scm`，TC-ROOT-011..013）：两种 `--config` 形式；`--` 后首参为命令、其余为 rest；-h/-V/空参数；未知选项与 `--config` 无参报错；`admin add-user ... --password` 进 rest。实测（2026-12-21）：`npl test --all` 24 passed / 0 failed，断言总数 276。

### 1.7 `lib/messages/app.sld` — `TESTED`
- `run-app cli` → 配置校验后分发 `doctor`/`migrate`/`serve`/`worker`/`admin`。
- `cmd-doctor cfg` → 检查配置、域名、crypto、TLS、SQLite、DB 连接、迁移版本；输出 `[OK]/[FAIL]`。
- `cmd-migrate cfg` → 执行迁移并打印版本。
- `cmd-serve cfg` → 迁移、建指标/健康、启动 `http-serve`。
- `make-handler cfg metrics health st` → 路由 `GET /`、`/healthz`、`/readyz`、`/metrics`；404 兜底；包 `security-headers`。
- `request-path req` → 去掉 query。
- `text-response status reason body type` → 构造响应。
- `cmd-not-ready cmd phase` → 未实现命令提示。
- 用例（`scripts/run-server-test.sh` 实测）：`/` 200 含 `npl-messages P0`；`/healthz` 200 且 body `{"status":"ok"}`；`/readyz` 200 `ready`；`/metrics` 200 含 `http_requests_total`；`/nope` 404；响应头含三个安全头。

### 1.8 `src/main.scm` — `BUILT`
- 入口：解析参数；`--help`/`--version` 短路；`run-app` 返回值决定退出码。
- 用例：`npl run messages doctor` 退出 0；未知命令非 0（`TODO`）。

### 1.9 `tests/*.scm`
- `tests/config.scm` — `TESTED`，见 §1.1。
- `tests/hooks.scm` — `TESTED`，见 §1.3。
- `tests/smoke.scm` — `TESTED`，见 §1.2/§1.4/§1.5。
- `tests/cli.scm` — `TODO`，见 §1.6。

---

## 2. `pkgs/storage/`

### 2.1 `lib/storage/dialect.sld` — `TESTED`
- `dialect-sqlite` / `dialect-postgresql` → 方言记录。
- `dialect-by-name name` → `sqlite|sqlite3|postgresql|postgres` → 方言。
- `placeholder d` → sqlite `?`，PG `$`。
- `rewrite-placeholders d sql` → PG 把 `?` 改写为 `$n`，跳过字符串字面量中的 `?`。
- `upsert-clause conflict-cols update-cols` → `ON CONFLICT (...) DO UPDATE SET ...`。
- `bool->int b` / `int->bool n` → 布尔与整数互转。
- `now-ms` → UTC epoch 毫秒。
- `sqlite-pragmas` → WAL/foreign_keys/synchronous/busy_timeout 语句列表。
- 用例（`tests/dialect.scm`）：`?→$1,$2` 且跳过 `'a?b'`；upsert 字符串；布尔往返。

### 2.2 `lib/storage/migration-data.sld` — `BUILT`（生成物）
- `migration-records` → `(version name sql)` 列表，由 `scripts/gen-migrations.scm` 生成。
- 用例：生成幂等（`TODO`）。

### 2.3 `lib/storage/migrations.sld` — `TESTED`
- `migration?`、`migration-version/name/sql m`。
- `migration-list` → 全部迁移记录。
- `migrations-up-to n` → 版本 ≤ n 的迁移。
- 用例（`tests/migrations.scm`）：版本 5 存在（生成物与 5 个 SQL 源一致）；`migrations-up-to 2` 返回 2 条。

### 2.4 `lib/storage/db.sld` — `TESTED`
- `open-storage driver dsn` → SQLite 应用 pragmas；PG 调 `dbi-open 'postgresql`（需先注册驱动）。
- `close-storage st`。
- `migrate! st` → 事务内按版本执行迁移并写 `schema_migrations`。
- `store-version st` → 当前最大版本。
- `db-health st` → `SELECT 1` 是否成功。
- 内部 `migration-applied? conn v`。
- 用例（`tests/migrations.scm`）：版本 5；重复迁移幂等；health 真；accounts/account_credentials 表存在；版本表 5 行；setup/teardown（临时文件库关闭重开、删库重建）。

### 2.5 `migrations/0001..0004.sql` — `TESTED`
- `0001_schema_migrations.sql`：版本表。
- `0002_accounts.sql`：accounts（domain+username 唯一）。
- `0003_jobs.sql`：jobs + `jobs_ready_idx`。
- `0004_audit_log.sql`：audit_log。
- 用例：见 §2.4；登记表 `docs/schema-migrations.md`。

### 2.6 `scripts/gen-migrations.scm` / `(storage gen-migrations)` — `TESTED`
- 库 `lib/storage/gen-migrations.sld`：`migrations-dir`、`output-path`、`ends-with? s suffix`、`sql-files`、`entry-from-file f`、`version<?`、`insert-sorted`、`sort-entries`、`generate!`。
- 脚本 `scripts/gen-migrations.scm` 为薄入口（import 库后 `generate!`）；命令 `npl run scripts/gen-migrations.scm`（`npli` 不读 package.meta，无法解析项目库，故文档命令统一为 `npl run`）。
- 用例（`pkgs/storage/tests/gen-migrations.scm` + `pkgs/storage/tests/migrations.scm`，TC-STOR-001..003/013..015）：
  - TC-STOR-015：`ends-with?`、`sql-files`（5 个）、`version<?`、`sort-entries` 乱序排序 `(1 2 3 4 5)`；
  - TC-STOR-014：连续两次 `generate!` 字节完全相同、生成物非空、`migration-records` 长度 5 = SQL 源数、无遗漏；
  - TC-STOR-001..003/013：迁移幂等、版本 5、5 行版本表、各表/索引存在、`migration-list` 版本/名称序列、`migration-data.sld` 与 SQL 源一致。
- 实测（2026-12-21）：`npl test --all` → 19 passed / 0 failed，断言总数 177（本任务新增 10 条生成脚本断言）；`npl run scripts/gen-migrations.scm` 连续运行后 `migration-data.sld` 无 diff（幂等）。

### 2.6b `lib/storage/repository.sld` — `TESTED`（T-STOR-002）
- `repo-insert!`/`repo-update!`/`repo-one`/`repo-list`：统一占位符改写（调 `storage dialect`）、布尔 0/1、JSON 以 TEXT 存、UTC ms 主键 UUID v7；写入缺省自动补 `id`/`created_at`；`repo-list` 分页校验（page=999 空、page-size<0 报错 `invalid page size`）。
- 用例（`pkgs/storage/tests/repository.scm` + `pkgs/storage/tests/dialect.scm`，TC-STOR-004..012/035/037..040）：方言名/占位符/upsert/布尔往返/now-ms/pragmas/打开关闭/未知驱动；仓储 CRUD、JSON 往返、1 MiB 载荷、1000 次写入无重复 id、分页边界。
- 实测（2026-12-21）：`npl test --all` → 20 passed / 0 failed，断言总数 214（本任务新增 37 条：dialect 现有 7→扩到约束覆盖、repository 新增 16 条）。
- 工具链事实：本 NPL 版本编译器对 `quasiquote` 中 `unquote` 变量后紧跟 `#f` 的字节对会报 `bad datum: _datum_false_tag_`（已实测最小复现）；测试中改用 `(list (cons ...) ...)` 规避。

### 2.6c `lib/storage/accounts.sld` — `TESTED`（T-STOR-003）
- `account-create!`/`account-by-username`/`account-disable!`：复用通用仓储助手，domain+username 唯一；缺省 `kind="human"`、`status="active"`；重复插入抛 `dbi-error`（SQLSTATE `23505`、constraint 非空）。
- 用例（`pkgs/storage/tests/accounts.scm`，TC-STOR-030..031）：新建返回 UUID v7 文本、查询命中 1 行且 kind/status/created_at 正确、禁用改状态；重复插入抛 dbi-error 且行数仍 1；额外验证不同 domain 同名账号允许。
- 实测（2026-12-21）：`npl test --all` → 21 passed / 0 failed，断言总数 226（本任务新增 12 条）。

### 2.6d `lib/storage/archive.sld` — `TESTED`（T-STOR-009）
- `archive-append! st owner peer direction ts stanza-text [stanza-id [source]]`：写 `archive_messages`，`id` 与缺省 `stanza_id` 均由**服务端生成 UUID v7 文本**（XEP-0359 稳定 ID 的服务端锚点，不与客户端 `id` 混用）；`stanza` 原始 XML 文本按无损回放列保存，不解析不重写；重复 `stanza_id` 由 `(npl dbi)` 抛 `<dbi-error>` 结构化唯一约束错误，**不吞异常**。
- `archive-query st owner [opts]` → `((rows . ...) (first . sid|#f) (last . sid|#f) (count . n))`；opts 支持 `peer`/`from`/`to`（ts 时间窗口）、`max`/`before`/`after`/`index`（RSM 分页），`<before>` 倒序取紧邻锚点之前的 `max` 条再反转为正序；`count` 只受过滤条件影响，不受 before/after/max/index 影响。`index` 缺 `max` 时明确报错而非静默忽略。
- 用例（`pkgs/storage/tests/archive.scm`，TC-STOR-080）：20 条归档 / 2 个 peer / 3 个时间窗口，逐条断言 peer 过滤、窗口内外、RSM 的每页条数与 `first`/`last`/`count`、重复 `stanza_id` 抛错且行数不变、缺省 sid 为 UUID v7。
- 实测（2026-12-23）：`npl test --all` → 48 passed / 0 failed，`sh scripts/check.sh` 退出 0（输出扫描无 `FAIL`），`doc-consistency` 9 项通过。
- 工具链事实：`(npl dbi)` 抛的是 `<dbi-error>` record 条件，不是 R7RS `error-object?`；断言需 `dbi-error?` + `dbi-error-constraint`。
- 口径说明：本任务只交付**归档仓储层**。`T-XEP-020`(rsm.sld) / `T-XEP-021`、`T-MSG-005`（mam.sld 的 `mam-query`/`mam-result-page`/`mam-finish`）以及 c2s 侧"客户端 id 与服务端 stanza_id 分离 + `guard` 留痕"仍待后续任务收口；§26.4/§26.6 中"U 层与 E 层行为已覆盖"的旧口径与该实现状态不一致，已在任务报告中登记。

### 2.7 待补文件
| 文件 | 函数 → 作用 | 用例 |
| --- | --- | --- |
| `lib/storage/pool.sld` | `make-pool` 建池；`pool-acquire`/`pool-release` 借还；`pool-close-all` 关闭 | 并发借还、上限、断线重连 |
| `lib/storage/retry.sld` | `with-retry` 包装事务；`retryable? err` 按 SQLSTATE 判断 | 40001 重试、23505 不重试 |
| `lib/storage/blob.sld` | `blob-put` 写文件；`blob-get`；`blob-delete` | 哈希分桶、去重、删除 |
| `tests/pool.scm` / `tests/retry.scm` / `tests/blob.scm` | — | 各自用例 |

---

## 3. `pkgs/jobs/`

### 3.1 `lib/jobs/queue.sld` — `TESTED`
- `enqueue! st queue kind payload [opts]` → 写 jobs 行（id=uuid v7、state=pending、run_at、max_attempts）。
- `claim! st worker queue` → 事务内取最早 `pending AND run_at<=now`，置 running + 30s 租约，返回 id。
- `ack! st id` → 置 done、清锁。
- `fail! st id error-msg` → attempts+1；达 max 进 dead，否则回 pending 并设退避 run_at。
- `backoff-ms attempts` → 1s 起指数退避，封顶 1h。
- `job-count st state` → 指定状态数量。
- 用例（`tests/queue.scm`）：入队 2 → pending=2；认领 → running=1；ack → done=1；fail → pending=1；`backoff-ms 2=2000`。

### 3.2 待补文件
| 文件 | 函数 → 作用 | 用例 |
| --- | --- | --- |
| `lib/jobs/worker.sld` | `make-worker`；`worker-start!`/`worker-stop!`；`poll-loop` | 启停、优雅退出 |
| `lib/jobs/lease.sld` | `expire-leases!`；`requeue-expired` | 租约超时重回 pending |
| `lib/jobs/dead-letter.sld` | `dead-letter-list`；`retry-dead` | 死信列表与重试 |
| `tests/worker.scm` / `tests/lease.scm` | — | 端到端处理、租约竞争 |

---

## 4. `pkgs/testkit/`

- `lib/testkit/clock.sld` — `TESTED`：`real-now-ms`、`clock-now c`、`make-fake-clock [t]`、`fake-clock?`、`fake-clock-now/set!/advance!`。用例 `tests/clock.scm`：初始 1000；+250→1250；set 5000；real>0。
- `lib/testkit/db.sld` — `TESTED`：`make-test-db`（内存 SQLite+迁移）、`with-test-db proc`。用例 `tests/db.scm`：health 真、版本 5、版本表 5 行。
- `lib/testkit/fixtures.sld` — `BUILT`：`fixture-root`（参数）、`fixture-path name`、`fixture-string name`。用例 `tests/fixtures.scm` `TODO`。
- `lib/testkit/xmpp-client.sld` — `TESTED`（T-TEST-001）：脚本化客户端连接/流头/PLAIN 认证/bind/发收 stanza/关闭；实测 `sh scripts/test-xmpp-client.sh` 通过（TC-TEST-006/016）。
- `tests/fixtures/{stream-valid.xml,stream-bad-dtd.xml,stanza-message.xml}` — `TESTED`（T-TEST-002）：`fixtures.sld` 防路径穿越，实测 `pkgs/testkit/tests/fixtures.scm`（TC-TEST-004/007/008/017/020）。
- `tests/e2e/harness.sld` — `TESTED`（T-TEST-003）：起停 serve、临时端口/DSN、40×0.5s 就绪轮询、清理与 transcript；实测 `sh scripts/test-harness.sh`（TC-TEST-022）。
- 待补：`lib/testkit/fake-dns.sld`、`lib/testkit/fake-tls.sld`（I2）。

---

## 5. `pkgs/telemetry/`

- `lib/telemetry/metrics.sld` — `TESTED`：`make-metrics`、`metric-register! reg name type help`、`metric-inc!`、`metric-set!`、`metric-get`、`metrics->alist`、`metrics->prometheus`。用例 `tests/metrics.scm`：gauge=12、counter=5、alist 顺序、Prometheus 文本非空。
- `lib/telemetry/health.sld` — `TESTED`：`make-health`、`health-set! h name ok? detail`、`health-get`、`health-ok?`、`health->alist`、`health-failures`。用例 `tests/health.scm`：空健康；设置失败项；恢复。
- `lib/telemetry/log.sld` — `BUILT`：`make-logger level [port]`、`log! logger sev msg . fields`、`logger-level`。用例 `tests/log.scm` `TODO`：JSON 字段、级别过滤。
- 待补：`lib/telemetry/audit.sld`（`audit-record!`、`audit-query`）、`lib/telemetry/trace.sld`（`with-correlation-id`）、`tests/audit.scm`。

---

## 6. `pkgs/dns/`

- `lib/dns/wire.sld` — `TESTED`：`type-a/ns/cname/txt/aaaa/srv`、`class-in`、`encode-query name qtype [id]`、`parse-name bv offset`→`(values name next)`（压缩指针）、`decode-response bv`→`(values id flags answers)`、`ip4->string`、`ip6->string`、`a/aaaa-rdata->string`、`txt-rdata->strings`、`srv-rdata->record`。用例 `tests/wire.scm`：查询 id/flags；合成响应 1 条 A 记录；IP/TXT 转换。
- `lib/dns/resolver.sld` — `TESTED`：`default-servers`（读 resolv.conf，回退 8.8.8.8）、`make-resolver [opts]`、`resolver-resolve res name type`（缓存→UDP 查询→解析→缓存）、`resolver-cache-get/put!/clear!`、`query-once`。用例 `tests/resolver.scm`：缓存命中/未命中/清空；真实查询 `tests/resolver-live.scm` `TODO`。

---

## 7. `pkgs/web/`

- `lib/web/router.sld` — `BUILT`：`make-router`、`router-add! r method pattern handler`（`{name}` 捕获）、`router-match r method path`→`(values handler params)`、`router-routes`。用例 `tests/router.scm`：`/users/{name}` 匹配 GET/POST、params、DELETE 不匹配、路由数 2。
- `lib/web/middleware.sld` — `BUILT`：`wrap-middleware handler middlewares`、`body-limit max`（超限 413）、`rate-limit max per-key`（超限 429）、`security-headers [extra]`（加三个安全头）。用例 `tests/middleware.scm`：直通 200；限流第二次 429；CSP 头存在。
- `lib/web/fetch.sld` — `BUILT`：`private-host? host`、`safe-url? url`（仅 http/https、无 userinfo、非私网）、`safe-fetch url [opts]`（禁自动重定向）、`fetch-json resp`。用例 `tests/fetch.scm`：公网允许、localhost/127/192.168/10/userinfo/ftp 拒绝。
- `lib/web/sse.sld` — `BUILT`：`parse-sse-events text`→事件 alist 列表。用例 `tests/sse.scm`：两事件、字段值、注释忽略。
- 待补：`lib/web/server.sld`（`start-server`/`stop-server`/`make-app`）、`lib/web/multipart.sld`（`parse-multipart`/`validate-part`）、`lib/web/sanitize.sld`（`sanitize-html`）、`lib/web/websocket.sld`（`ws-upgrade`/`ws-frame->bytes`）、`lib/web/upload.sld`（`issue-slot`/`validate-upload`）、`tests/sanitize.scm`。

---

## 8. `pkgs/dbi-postgresql/`

- `lib/dbi-postgresql/driver.sld` — `STUB`：`postgresql-available?`、`register-postgresql-driver!`；DBI 操作抛「未接入 libpq」。
- `src/postgres_bridge.c` — `STUB`：`npl_pg_available`、`npl_pg_open`。
- `CMakeLists.txt` — `BUILT`：`find_package(PostgreSQL QUIET)`；无 libpq 构建桩库。
- 待补：`npl_pg_close/exec/prepare/bind/step/colnames/changes/lastid/error_info`；`dbi-driver-set-error-info!` SQLSTATE 映射；`tests/postgres.scm`（双后端契约）。

---

## 9. `pkgs/xmpp/` — 全部细节（内联）

### 9.1 `lib/xmpp/xmlstream.sld` — `TESTED`（T-XMPP-001）
- `make-stream-parser limits` → parser；limits：`max-stanza-bytes=65536`、`max-depth=32`、`max-attrs=64`。
- `feed! parser bv` → 增量解析，返回新 stanza 列表。
- `next-stanza parser` → SXML 结构。
- `stream-open attrs` → 校验 `to`/`version='1.0'`/命名空间；错误 `host-unknown`/`invalid-from`/`bad-format`。
- `stream-close` / `reset-parser! parser`（STARTTLS 后重置）。
- `serialize-stanza sxml` → bytevector，转义 `&<>"'`。
- 用例 `tests/xmlstream.scm`：合法流头；逐字节喂入等价整块；DTD/注释/深度 33/65 KiB/非法 UTF-8 拒绝；序列化往返。

### 9.1b `lib/xmpp/serializer.sld` — `TESTED`（T-XMPP-002）
- `serialize-stanza`/`stream-header`/`stream-close`：SXML→bytevector（UTF-8 无 BOM），属性顺序 from,to,type,id,xml:lang，转义 &<>"'，单引号属性；流头含 UUID v7 id 与 xmlns:stream。
- 用例（`pkgs/xmpp/tests/serializer.scm`，TC-XMPP-013..017）：属性顺序、转义、序列化→解析往返、流头/尾、确定性。实测：`npl test --all` 26 passed / 0 failed。
- 工具链事实：`let-values` 绑定 2 变量时，产生方必须恒返回 2 值（不能按需返回裸 `#f`），否则报 `value context: expected 2, got 1`。

### 9.2 `lib/xmpp/jid.sld` — `TESTED`（T-XMPP-003 / T-XMPP-009）
- `string->jid s`（localpart `UsernameCaseMapped`、resource `OpaqueString`、domain IDNA2008）、`jid->string`、`jid-bare/full/domain/localpart/resource`、`jid=?`、`valid-jid?`、`valid-domain?`、`precis-prepare profile s`、`idna-to-ascii domain`。
- 用例（`pkgs/xmpp/tests/jid.scm`，TC-XMPP-018..023）：ASCII 大小写归一、resource 大小写保留、各访问器、空格/空 label/256 字节域名拒绝、jid=? 归一相等。I1 子集仅 ASCII；`straße.de`→`xn--strae-oqa.de`、同形字符属 I2（T-XMPP-009）。实测：`npl test --all` 27 passed / 0 failed。

### 9.3 `lib/xmpp/stanza.sld` — `TESTED`（T-XMPP-004）
- `make-message/iq/presence` + 访问器 + `validate-stanza`：位置属性 (from to type id [lang])，IQ type 白名单，非法顶层元素 #f。实测：`npl test --all` 28 passed。
### 9.4 `lib/xmpp/sasl.sld` + `scram.sld` — `TESTED`（T-XMPP-013 / T-XMPP-014）
### 9.5b `lib/xmpp/errors.sld` — `TESTED`（T-XMPP-005）
- `stanza-error`/`stream-error`/`condition->http-like`：6 个 I1 条件类型映射 + 未知归一 undefined-condition + text 转义。实测同上。
- `make-message/make-iq/make-presence attrs children`、`stanza-type/id/from/to/lang`、`validate-stanza s`、`stanza-error original condition type`、`stream-error condition`。
- 用例 `tests/stanza.scm`：三种 stanza 合法/非法；错误类型映射；`id`/`from`/`to` 保留。

### 9.4 `lib/xmpp/sasl.sld` + `scram.sld` — `TESTED`（T-XMPP-013 / T-XMPP-014）
- `advertise-sasl ctx`、`sasl-select offered`、`sasl-step session data`→`(values continue? response)`。
- `scram-client-first user nonce gs2`、`scram-server-first stored nonce salt iters gs2`、`scram-client-final`、`scram-server-final`、`scram-verify stored auth-message proof`、`scram-username-escape/unescape`。
- `channel-binding tls-session`→`tls-server-end-point` 或 `tls-exporter`；`plain-allowed? ctx`。
- 机制优先级：`SCRAM-SHA-256-PLUS > SCRAM-SHA-1-PLUS > SCRAM-SHA-256 > SCRAM-SHA-1 > EXTERNAL > PLAIN`。
- 用例 `tests/scram.scm`：RFC 5802 向量（user/pencil/nonce `fyko+d2lbbFgONRv9qkxdawL`/salt `QSXCR+Q6sek8bf92`/i=4096）；RFC 7677 向量；PLUS 的 `c=base64(gs2+cbind)`；重放 nonce/错误 proof 拒绝；PLAIN 非 TLS 拒绝；未知用户耗时相近。

### 9.5 `lib/xmpp/bind.sld` — `TODO`
- `bind-request resource`、`bind-result full-jid`、`bind-error conflict|bad-request`、`choose-resource policy`。
- 用例：客户端给/不给 resource；`reject`→`conflict`；`override`；绑定后 full JID 写 session。

### 9.6 `lib/xmpp/sm.sld` — `TODO`
- `sm-enable`/`sm-enabled`/`sm-handle`/`sm-ack h`/`sm-request`/`sm-resume`/`sm-failed`。
- 状态：`accepted→running→resume→resumed / failed`。
- 用例：序号递增、ack 丢包恢复、非法 h 拒绝、resume TTL 过期 `sm-failed`。

### 9.7 `lib/xmpp/errors.sld` — `TODO`
- stanza 条件→类型全表：`bad-request/modify`、`conflict/cancel`、`feature-not-implemented/cancel`、`forbidden/auth`、`gone/cancel`、`internal-server-error/cancel`、`item-not-found/cancel`、`jid-malformed/modify`、`not-acceptable/modify`、`not-allowed/cancel`、`not-authorized/auth`、`payment-required/auth`、`recipient-unavailable/wait`、`redirect/modify`、`registration-required/auth`、`remote-server-not-found/cancel`、`remote-server-timeout/wait`、`resource-constraint/wait`、`service-unavailable/cancel`、`subscription-required/auth`、`undefined-condition/cancel`、`unexpected-request/wait`。
- 流错误条件全表：`bad-format`、`bad-namespace-prefix`、`conflict`、`connection-timeout`、`host-gone`、`host-unknown`、`improper-stream-header`、`invalid-from`、`invalid-namespace`、`invalid-xml`、`not-authorized`、`policy-violation`、`remote-connection-failed`、`reset`、`resource-constraint`、`restricted-xml`、`see-other-host`、`system-shutdown`、`undefined-condition`、`unsupported-encoding`、`unsupported-feature`、`unsupported-stanza-type`、`unsupported-version`。
- `stanza-error original condition type [text]`、`stream-error condition [text]`、`condition->http-like code`。
- 用例 `tests/errors.scm`：上表逐条往返；未知条件→`undefined-condition`。

### 9.8 `lib/xmpp/stream-features.sld` — `TESTED`（T-XMPP-006）
- `features-for ctx phase`：pre-tls=mechanisms(PLAIN)、post-sasl=bind、post-bind=空；未知 phase 抛 error。实测：`npl test --all` 29 passed。
### 9.4b `lib/xmpp/sasl.sld` — `TESTED`（T-XMPP-007 / T-XMPP-013）
- `advertise-sasl`/`sasl-select`/`sasl-step`/`plain-allowed?`/`sasl-mechanisms`/`sasl-priority`：优先级 `SCRAM-SHA-256-PLUS > SCRAM-SHA-1-PLUS > SCRAM-SHA-256 > SCRAM-SHA-1 > EXTERNAL > PLAIN`；无 cb 不广播 `-PLUS`，非 TLS 不广播 PLAIN，TLS+配置开启 PLAIN 排最后；PLAIN base64(\0user\0pass) 编解码，verify 回调，成功/失败 SXML。
- 用例：`pkgs/xmpp/tests/features-sasl-bind.scm`（TC-XMPP-040..046）、`pkgs/xmpp/tests/sasl-mechanisms.scm`（TC-XMPP-070..073）。
### 9.5c `lib/xmpp/bind.sld` — `TESTED`（T-XMPP-008）
- `bind-request`/`bind-result`/`bind-error`/`choose-resource`：UUID v7 资源、reject/override、空 resource bad-request。实测同上。
- `features-for ctx phase` → 按 `pre-tls`/`post-tls`/`post-sasl`/`post-bind` 返回 features（STARTTLS、SASL、bind、SM、disco）。
- 用例：阶段顺序；TLS 后不再广播 STARTTLS。

### 9.9 `lib/xmpp/xep/*.sld` — `TODO`（每个统一导出 `encode-<xep>`/`decode-<xep>`/`feature-ns`/`disco-features`）
逐项（NS → 函数 → 用例）：
1. `ping.sld` — `urn:xmpp:ping` → `encode-ping`/`decode-ping`/`handle-ping` → ping 回 result；`type=set` 拒绝。
2. `disco.sld` — `http://jabber.org/protocol/disco#info|items` → `encode-disco-info`/`disco-info-for`/`disco-items-page` → 必需 feature；节点不存在 `item-not-found`；分页。
3. `csi.sld` — `urn:xmpp:csi:0` → `csi-active`/`csi-inactive` → inactive 压制非关键 presence。
4. `last-activity.sld` — `jabber:iq:last` → `last-activity-for` → 在线 0、离线秒数。
5. `time.sld` — `urn:xmpp:time` → `entity-time-response` → `<tzo>+00:00</tzo>`/`<utc>`。
6. `version.sld` — `jabber:iq:version` → `version-response` → 产品名/版本。
7. `ibbr.sld` — `jabber:iq:register` → `register-form`/`handle-register` → 关闭时 `service-unavailable`。
8. `blocking.sld` — `urn:xmpp:blocking` → `block-add/remove`/`block-list`/`is-blocked?` → 屏蔽后不投递。
9. `caps.sld` — `http://jabber.org/protocol/caps` → `caps-ver features`=base64(SHA-1(排序 feature 拼接))、`caps-parse`/`caps-cache-get/put` → 规范示例一致。
10. `receipts.sld` — `urn:xmpp:receipts` → `receipt-request`/`receipt-response` → 回执送达。
11. `chatstate.sld` — `http://jabber.org/protocol/chatstates` → `chatstate-parse`/`validate` → 五状态合法、非法拒绝。
12. `correction.sld` — `urn:xmpp:message-correct:0` → `correction-validate`/`apply-correction` → replace 指向存在 stanza。
13. `markers.sld` — `urn:xmpp:chat-markers:0` → `marker-parse`/`marker-validate` → 引用有效、幂等。
14. `ids.sld` — `urn:xmpp:sid:0` → `origin-id`/`stanza-id`/`sid-for` → MAM 结果携带 stanza-id。
15. `retraction.sld` — `urn:xmpp:retract:0` → `retract-message`/`apply-retraction` → 仅自己消息、超时拒绝。
16. `reactions.sld` — `urn:xmpp:reactions:0` → `reactions-parse`/`reactions-toggle` → 每用户一次、计数。
17. `reply.sld` — `urn:xmpp:reply:0` → `reply-to`/`validate-reply` → 指向有效消息、不循环。
18. `encryption-marker.sld` — `urn:xmpp:eme:0` → `encryption-marker?`/`strip-for-search` → 密文不索引。
19. `rsm.sld` — `http://jabber.org/protocol/rsm` → `rsm-parse`/`rsm-apply`/`rsm-result` → max/before/after/index。
20. `mam.sld` — `urn:xmpp:mam:2` → `mam-query`/`mam-result-page`/`mam-finish` → queryid 回显、权限、空结果。
21. `carbons.sld` — `urn:xmpp:carbons:2` → `carbons-enable/disable`/`wrap-sent/received`/`should-copy?` → `no-copy` 不复制、防环。
22. `upload.sld` — `urn:xmpp:http:upload:0` → `issue-slot`/`validate-upload` → 大小/类型、槽位一次性、过期。
23. `xep0277.sld` — `urn:xmpp:microblog:0` → `atom-entry->post`/`post->atom-entry`/`publish-to-pep` → 规范条目往返、与 AP 投影一致。
24. `sasl2.sld` / `bind2.sld` — `urn:xmpp:sasl:0`/`urn:xmpp:bind:0` → `sasl2-mechanisms`/`cb-type-capability`/`bind2-request`/`fast-handshake` → 机制列表、Bind2 多资源、FAST token 重用。

### 9.10 互通用例（Docker，`tests/interop/`）
| 脚本 | 对端 | 断言 |
| --- | --- | --- |
| `c2s-slixmpp.sh` | slixmpp | 登录、加好友、收发、重连 |
| `c2s-conversations.sh` | Conversations | STARTTLS、SCRAM、MAM、Carbons |
| `s2s-prosody.sh` | Prosody | 双向 s2s、Dialback |
| `s2s-ejabberd.sh` | ejabberd | 同上 |
| `muc.sh` | 标准客户端 | 加入/历史/角色/MAM |
| `pubsub.sh` | 标准客户端 | 节点/订阅/PEP |
| `compliance-0479.sh` | XEP-0479 套件 | 核心 + IM 配置 |

---

## 10. `pkgs/activity-pub/` — `TODO`
| 文件 | 函数 → 作用 | 用例 |
| --- | --- | --- |
| `lib/activity-pub/as2.sld` | `make-actor`/`make-note`/`activity?`/`validate-object`/`as2->json`/`json->as2` | AS2 样例往返、类型校验 |
| `lib/activity-pub/signature.sld` | `sign-request`/`verify-request`/`build-digest`/`headers-string` | draft-cavage 向量、篡改/时间窗拒绝 |
| `lib/activity-pub/webfinger.sld` | `webfinger-response`/`parse-resource` | RFC 7033 样例 |
| `lib/activity-pub/nodeinfo.sld` | `nodeinfo-21`/`well-known-nodeinfo` | 2.1 样例 |
| `lib/activity-pub/collections.sld` | `ordered-collection`/`collection-page` | first/next/last/prev |
| `lib/activity-pub/jsonld.sld` | `compact-context`/`expand-context` | 上下文样例 |
| `tests/as2.scm` / `tests/signature.scm` | — | 模型往返、签名向量 |

---

## 11. `pkgs/auth/` — `wip`
| 文件 | 函数 → 作用 | 用例 |
| --- | --- | --- |
| `lib/auth/argon2.sld` — `TESTED`（T-AUTH-001） | `hash-password`/`verify-password`/`parse-phc`：基于 `(npl crypto)` Argon2id，输出 PHC 串 `$argon2id$v=19$m=65536,t=3,p=1$<salt>$<hash>`，每次新 salt。实测：`npl test --all` 23 passed / 0 failed；向量与 crypto 一致、salt 各异、验证正确/错误口令分别 #t/#f、畸形 PHC 返回 #f。 | `tests/argon2.scm`（TC-AUTH-005） |
| `cmd-admin`（`lib/messages/app.sld`）— `TESTED`（T-AUTH-002） | `messages admin add-user/disable-user/change-password`；add-user 写两表（migrate! 后）、重复抛 dbi-error 报"用户已存在"退出非 0、口令不进日志。实测：`sh scripts/test-admin.sh` → 6 passed / 0 failed（真实进程 + 临时文件 DB）。 | `scripts/test-admin.sh`（TC-AUTH-006..008） |
| `lib/auth/account.sld` — `TESTED`（T-AUTH-001） | `create-account`/`account-by-username`/`verify-password`：组合 `storage/accounts`（身份）与 `account_credentials`（Argon2id 哈希），两表写入置于单事务；重复 domain+username 抛 dbi-error(23505)。实测同上。 | `tests/account.scm`（TC-AUTH-001..004） |
| `lib/auth/verify.sld` — `TESTED`（T-AUTH-011） | `verify-auth`/`verify-plain-credential`/`authzid-normalize`/`auth-error` | `pkgs/auth/tests/verify.scm`（TC-AUTH-031..033：机制分派、authzid 规范化、失败码统一） |
| `lib/auth/scram-store.sld` — `TESTED`（T-AUTH-010） | `scram-verifier-store/load`/`derive-keys`/`scram-mechanism->hash` | `pkgs/auth/tests/scram-store.scm`（TC-AUTH-027..030、TC-XMPP-075：RFC 5802/7677 向量、惰性派生、列齐全且无明文、两机制独立） |
| `lib/auth/token.sld` — `TODO`（I2/T-AUTH-007） | `issue-token`/`verify-token-hash`/`revoke-token` | 仅存哈希、过期 |
| `lib/auth/oauth.sld` — `TODO`（I9/T-AUTH-009） | `authorize`/`token-exchange`/`pkce-verify` | PKCE 向量 |
| `lib/auth/roles.sld` — `TODO`（I2/T-AUTH-005） | `grant-role`/`has-role?` | 权限拒绝 |
| `lib/auth/inband.sld` — `TODO`（I2/T-AUTH-006） | `register-form`/`handle-register` | 默认关闭 |
| `tests/scram.scm` — `TODO` | — | RFC 5802 向量 |

> 工具链事实：`nplc` 对 `quasiquote` 中 `unquote` 后紧跟 `#f` 的写法报 `bad datum: _datum_false_tag_`（已最小复现）；测试改用 `(list (cons ...) ...)` 规避。另 `parse-phc` 返回 list（非多值），避免单次/多值混用触发 `value context: expected 1 value: 5`。

---

## 12. `pkgs/encryption/` — `WIP`（通道绑定 `TESTED`）
| 文件 | 函数 → 作用 | 用例 |
| --- | --- | --- |
| `lib/encryption/master-key.sld` | `load-master-key`/`rotate-master-key!` | env/0600 文件、轮换 |
| `lib/encryption/envelope.sld` | `seal`/`unseal` | 篡改拒绝、轮换兼容 |
| `lib/encryption/tls-policy.sld` | `min-version`/`cipher-policy`/`reload-certs!` | 低版本拒绝 |
| `lib/encryption/channel-binding.sld` — `TESTED`（T-ENC-004） | `server-end-point`/`server-end-point-from-pem`/`exporter`/`tls-session-cb`/`scram-plus-cbind`/`cbind-matches?` | `pkgs/encryption/tests/channel-binding.scm`（TC-ENC-012..015）、`scripts/tls-login-demo.sh`（TLS 1.2 SCRAM-SHA-256-PLUS / `tls-server-end-point` 实连） |
| `lib/encryption/omemo.sld` | `store-device-list`/`route-bundle` | 不解密、仅路由 |
| `tests/envelope.scm` | — | 加解密往返 |

---

## 13. `pkgs/session/` — `wip`
- `lib/session/registry.sld` — `TESTED`（T-SESS-001）：`make-registry`/`register-session`/`unregister-session`/`sessions-for-bare`/`route-to-resource`，mutex 保护并发注册（100 虚拟线程无丢失）。
- `lib/session/outbound.sld` — `TESTED`（T-SESS-002）：有界出站队列，reject/drop-oldest 背压，FIFO。
- 用例（`pkgs/session/tests/registry.scm`，TC-SESS-001..010）：注册/路由/注销/并发、队列满/FIFO/drop-oldest/空队列。实测：`npl test --all` 30 passed / 0 failed。

## 14. `pkgs/connection/` — `wip`
- `lib/connection/transport.sld` — `TESTED`（T-CONN-001）：`transport-read!/write!/close!` 统一接口 + 明文 TCP 实现（`make-tcp-transport`/`tcp-transport-connect`/`tcp-transport-listen`/`tcp-transport-accept`/`tcp-transport-close-listener!`）；底层 socket 异常统一映射为 EOF 或 `transport-closed` 错误；预留 TLS/WS 替换点（ADR-0003）。
  - 用例（`pkgs/connection/tests/transport.scm`，TC-CONN-001..003）：字节逐字节往返、close 后 read 返回 EOF；mock 与真实传输共用同一上层逻辑（接口可替换）；对端提前关闭/本地关闭后 write 抛 `transport-closed`。实测（2026-12-21）：`cd pkgs/connection && npl test` → `1 passed, 0 failed`；全量 `npl test --all` → 18 passed，无 `FAIL` 输出。
- `lib/connection/wakeup.sld` — `TESTED`（T-CONN-014）：`make-wakeup`/`wakeup-attach!`/`wakeup-signal!`/`wakeup-close!`/`wakeup-wait!`，基于 poll-set+waker，单所有者约束（非所有者抛 single-owner）。实测：`npl test --all` 31 passed / 0 failed。
- `lib/connection/state.sld` — `TESTED`（T-CONN-003）：`await-header→await-auth→await-bind→bound` 状态机，非认证阶段 stanza 拒绝，bound 后未知 stanza 回错误但不断链。实测：`npl test --all` 32 passed / 0 failed。
- `lib/connection/c2s.sld` — `TESTED`（T-CONN-002）：`start-listener`/`handle-connection`，每连接一个所有者虚拟线程，完整流（流头→SASL PLAIN→bind→消息路由）；`make-c2s-context` 接收组装层传入的 `verify` 回调（接 `auth/account` 的 `verify-password`，不直接依赖 auth/storage）；`feed-error`/`fail!`/`finish!` 把流错误、未认证 stanza、路由错误回执、`</stream:stream>` 关闭都转成字节级响应并统一收尾（TC-E2E-010/012/013/015）。实测：`sh scripts/two-user-demo.sh` → passed（真实进程 + 两客户端双向互发消息，逐条打印收发字节；含 SCN-I1-01..06 全部负例）。**已知限制**：空闲接收方仍靠 100ms 出站队列轮询，`(connection wakeup)` 未接入 c2s；未知/未支持 stanza 的 E 层回执（TC-CONN-055）尚未从 `(connection state)` 状态机接入 c2s，两项均留 I2 与 `T-CONN-005` 一并接线。
- 用例：真实登录、STARTTLS 前后、队头阻塞回归、慢客户端断开、连接数上限。

## 15. `pkgs/s2s/` — `TODO`
- `resolver.sld`：`resolve-srv`/`srv-cache` → SRV 优先级/权重、缓存、无 SRV 回退 5269。
- `connect.sld`/`pool.sld`：`connect-domain`/`starttls-or-direct`/`pool-get/put` → 复用、上限。
- `dialback.sld`：`db-key`/`db-verify`/`db-result` → XEP-0220 流程。
- `identity.sld`：`verify-hostname` → CN/SAN/通配符/过期。
- `bidi.sld`：`bidi-request/accept` → XEP-0288 握手。

## 16. `pkgs/messaging/` — `wip`
- `lib/messaging/router.sld` — `TESTED`（T-MSG-001，I1 子集）：`route-message` 在线投递，from 强制改为发送者 full JID，to 重写，full JID 指定/不存在 `item-not-found`，离线 `recipient-unavailable`，缺 to `bad-request`，FIFO，背压。实测：`npl test --all` 33 passed / 0 failed。
- `offline.sld`：`store-offline`/`fetch-offline`/`expire-offline` → 延迟戳、保留期。
- `mam.sld`/`rsm.sld`/`carbons.sld`/`receipts.sld`/`chatstate.sld`/`correction.sld`/`markers.sld`/`ids.sld`/`retraction.sld`/`reactions.sld`/`reply.sld`/`encryption-marker.sld`/`push.sld` → 见 §9.9 对应 XEP。

## 17. `pkgs/presence/` — `TODO`
- `roster.sld`：`get-roster`/`set-roster-item`/`roster-version`/`handle-subscription`/`presence-probe` → 订阅状态机、版本。
- `broadcast.sld`：`broadcast-presence`/`aggregate-presence`/`priority-of` → 多资源聚合。
- `blocking.sld`/`caps.sld`/`vcard.sld`/`avatar.sld`/`last-activity.sld` → 各 XEP。

## 18. `pkgs/pubsub/` — `TODO`
- `nodes.sld`：`node-create/delete`/`node-config`/`affiliations`。
- `subscriptions.sld`：`subscribe/unsubscribe`。
- `items.sld`：`publish`/`items-query`。
- `pep.sld`：`pep-auto-create`/`pep-presence-filter`。
- `private.sld`/`bookmarks.sld`：XEP-0223/0402。
- 用例：访问模型 open/whitelist/presence/publishers/owners；仅订阅者收到；presence 过滤。

## 19. `pkgs/muc/` — `TODO`
- `rooms.sld`：`room-create/configure/destroy`/`occupant-join/leave`。
- `affiliations.sld`：`kick/ban`/`role-affiliation-transition`（角色 moderator/participant/visitor/none；归属 owner/admin/member/outcast/none）。
- `history.sld`/`invite.sld`/`anon.sld`/`moderation.sld`：历史、XEP-0249、XEP-0421、XEP-0425。
- 用例：密码房间、封禁重入拒绝、角色权限、MUC-MAM、审核删除。

## 20. `pkgs/microblog/` — `TODO`
- `posts.sld`：`create-post`/`edit-post`/`delete-post`/`visibility-filter`。
- `timeline.sld`：`home-timeline`/`local-timeline`/`federated-timeline`。
- `interactions.sld`：like/reply/announce。
- `xep0277.sld`：Atom 往返（见 §9.9）。
- 用例：公开/未列出/仅关注者过滤；与 AP 投影一致。

## 21. `pkgs/federation/` — `TODO`
- `actor.sld`/`webfinger-endpoint.sld`：Actor/WebFinger。
- `inbox.sld`：入站验签流水线（限流→取键→验签+Digest+时间窗→域一致性→去重→事务→入队）。
- `outbox.sld`：活动生成。
- `signature-verify.sld`：验签。
- `delivery.sld`：按域聚合投递、退避、429/410、熔断、死信。
- `remote-cache.sld`：远端 Actor/对象缓存。
- `moderation.sld`：举报/审核。
- 用例：Mastodon 互关注/发帖/回复/点赞/转发/删除；重放/篡改/SSRF/超大请求。

## 22. `pkgs/bot/` — `TODO`
- `events.sld`：事件订阅（消息/MUC/PubSub/AP 提及）。
- `actions.sld`：受限动作 API（发消息/发帖/回复/点赞/关注）。
- `component.sld`：XEP-0114 组件网关。
- 用例：事件到达、越权拒绝、组件握手。

---

## 23. User Journey 对应（摘要，详见 `docs/USER-JOURNEY.md`）

| Journey | 覆盖步骤 | 对应章节 |
| --- | --- | --- |
| J1 部署 | 配置→doctor→migrate→serve→端点 | §1.7、§2.4 |
| J2 登录 | 流头→STARTTLS→SASL→bind→上线 | §9.1/9.4/9.5、§14 |
| J3 好友 | roster→订阅→presence→屏蔽 | §17 |
| J4 消息 | 路由→离线→MAM→Carbons→SM | §16、§9.6/9.9 |
| J5 MUC | 加入→历史→角色→MAM→审核 | §19 |
| J6 PubSub | 节点→订阅→发布→PEP | §18 |
| J7 桥接 | XEP-0277→AP Create→防回环 | §1.5、§20、§21 |
| J8 上传/WS | 槽位→blob→WebSocket | §7、§9.9 |
| J9 S2S | SRV→TLS→Dialback→Bidi | §15 |
| J10 AP | WebFinger→Follow→收发→集合 | §10、§21 |
| J11 Bot | 订阅→动作→组件 | §22 |
| J12 恢复 | DB 重启→租约→死信→重试→SSRF | §2.7、§3.2、§21 |
| J13 运维 | metrics→health→审计→备份→升级 | §5 |

**已实际验证**：J1 步骤 3–7（`scripts/run-server-test.sh` 实测五个端点）。其余为设计映射，未验证。

---

## 24. 完成判定

1. 每个条目有对应 `tests/*.scm` 或脚本，列出期望值。
2. `npl test --all` 全绿（含全部子包）。
3. 服务类功能实际启动进程并发真实请求。
4. 数据库功能在 SQLite 与 PostgreSQL 双后端跑同一套用例。
5. 改 `package.meta` 后 `npl pkg resolve` 与 `npl pkg check` 通过。
6. 完成后把状态改为 `TESTED` 并写实际执行结果；协议条目同步 `docs/protocol-matrix.md`。

---

## 25. 门禁与测试脚本（T-CI-001）

### 25.1 `scripts/check.sh` — `TESTED`
- 作用：`npl pkg check` → `npl build --lib` → `npl test --all` 顺序执行，任一步失败即退出非零（`set -eu`）；支持 `NPL_FLAGS="--locked"` 以锁定模式运行。
- 用例（`scripts/test-check.sh`，TC-CI-001..003 / TC-CI-014）：
  - TC-CI-001：`npl pkg check` 退出 0，输出不含 `lock out of date`；
  - TC-CI-002：`npl build --lib` 退出 0，无 `compile failed` / `error:`；
  - TC-CI-003：`npl test --all` 退出 0、输出无 `FAIL`，各 `package.meta` 的 `(tests ...)` 声明文件均存在；
  - TC-CI-014：`sh scripts/check.sh` 与 `NPL_FLAGS=--locked sh scripts/check.sh` 均退出 0 且输出 `check passed`。
- 实测（2026-12-18）：`sh scripts/test-check.sh` → `PASS=10 FAIL=0`，末行 `ci-check passed`；`sh scripts/check.sh` → `check passed`（退出 0）。
- 结构回归：`tests/ci.scm`（`npl test` 内断言 `scripts/check.sh` 含三条命令与 `NPL_FLAGS`）。

> 工具链事实：`npl test --all` 在断言失败时仍返回退出码 0（仅打印 `FAIL ...`），故 TC-CI-003 的「0 失败断言」由 `scripts/test-check.sh` 扫描输出断言，不依赖退出码。**门禁补强（T-CI-001 review 修复）**：`scripts/check.sh` 同样捕获并扫描 `npl test --all` 输出，出现 `FAIL` 即整体退出非零；该事实已写入 `docs/AGENT-RULES.md` §3 第 3 条与 §8 第 5 条，PR 门禁口径同步更新。

### 25.2 `scripts/doc-consistency.sh` — `TESTED`
- 作用：I1 起每次提交的文档一致性门禁，九项断言见 `docs/AGENT-RULES.md` §3 与 `docs/TRACEABILITY.md` §5：①任务↔用例双向绑定；②ID 唯一/无悬空/至少一引用；③迭代序；④依赖无环/无自依赖/无前向；⑤两个 README 计数；⑥§4 账本完整；⑦协议矩阵一致；⑧迁移源/生成物/登记一致；⑨版本 pin 一致。
- 用例（`scripts/test-doc-consistency.sh`，TC-DOC-006）：基线退出 0；逐项注入 9 类破坏（删用例引用、悬空 TC、用例迭代早于任务、依赖环、用例列不一致、README 计数、账本缺任务、协议矩阵缺行、版本 pin 错值），9 次均非 0 退出且错误信息含文件与条目。
- 实测（2026-12-21）：`sh scripts/doc-consistency.sh` → `PASS 9 checks, tasks=470, cases=1350`（退出 0）；`sh scripts/test-doc-consistency.sh` → `PASS=10 FAIL=0`，末行 `doc-consistency tests passed`。
- 已纳入 `scripts/check.sh`：在 `npl test --all` 输出扫描之后执行，失败即整体退出非零。

> 口径说明：`docs/AGENT-RULES.md` §6 第 7 条与 `TRACEABILITY.md` §5 称任务「用例」列与 §4 账本「由脚本生成」，但 `T-DOC-006` 任务行只要求校验九项；本脚本实现为**校验器**（不自动改写文档），避免与「不改任务/用例 ID」纪律冲突。该口径差异需在后续迭代统一。

---

## 26. I2 首个大步：STARTTLS、离线/MAM、常见 IQ（可见 demo）

### 26.1 `(connection tls-io)` — `TESTED`（T-CONN-004 / T-ENC-003）
- `tls-policy cert key`：用 `(npl tls)` 的 `make-tls-server-config` 建服务端配置（`min-version tls1.2`），缺证书/文件不可读时返回 #f 而不抛错。
- `tls-handshake-loop!` / `tls-drain-all!` / `tls-read-chunk` / `tls-write-all!`：基于异步 memory-BIO 会话 `make-tls-session`、`tls-session-feed!`/`handshake!`/`read!`/`write!`/`drain!`，每连接单所有者独占。
- 用例：`pkgs/connection/tests/tls.scm`（配置缺失返回 #f、有证书时 server-config 与 async session 可创建）、`scripts/tls-login-demo.sh` 的 `openssl s_client -starttls xmpp` 握手（TLSv1.3）与 Python `ssl` 客户端。

### 26.2 `lib/messages/config.sld` / `app.sld` — `TESTED`（T-ROOT-008）
- 新增 `config-tls-cert-file`/`config-tls-key-file`/`config-tls-min-version`/`config-tls-ca-file`，支持 `(tls (cert-file ...))` 嵌套与 `MESSAGES_TLS_*` 环境变量；TLS 选项放在 config 记录的独立字段，`config->alist` 仍保持 I1 的 10 项契约。
- `cmd-serve` 把 `tls-policy` 与 storage 句柄注入 `make-c2s-context`；`/readyz` 改为 `(length (migration-list))` 动态版本判定，不再硬编码。
- 用例：`tests/config.scm`（10 项 alist 契约）、`scripts/run-server-test.sh`（`/readyz` 200）。

### 26.3 `pkgs/connection/lib/connection/c2s.sld` — `TESTED`（I2 增量）
- `features-of` 按阶段广播：有 TLS 配置时 `pre-tls` 广播 `<starttls><required/></starttls>`；`<starttls/>` → `<proceed/>` → 异步 TLS 握手 → `reset-parser!` → 新流头 + mechanisms；TLS 建立前直接 SASL 回 `policy-violation`（T-CONN-009 / TC-CONN-040）。
- `out!`/`in!` 抽象在握手后切换到加解密通道；`respond!` 统一 SXML/字符串响应；`handle-mam!` 处理 `urn:xmpp:mam:2` 查询。
- **SCRAM + RFC 流顺序（本轮）**：`sasl-features` 走 `(xmpp sasl)` 优先级广播；`<auth>`/`<response>` 经 `(xmpp scram)` 有状态步骤机完成 SCRAM-SHA-256/SHA-1，`<challenge>`/`<success v=...>` 按 RFC 6120 以 base64 承载；STARTTLS/SASL 成功后 `reset-parser!` 并等客户端新流头（`stream-open-count`）再回服务端流头与 features；PLAIN 成功时惰性补生成 SCRAM 验证子，`admin add-user` 同时预生成两个机制的验证子。
- **SCRAM-PLUS 与流头回显（本轮）**：服务端由自身证书 PEM 计算 `tls-server-end-point` SHA-256(DER)，TLS 后广播 `SCRAM-SHA-256-PLUS`/`SCRAM-SHA-1-PLUS`；`(xmpp scram)` 校验 `gs2-header`/`c=` 并逐字节验证 `v=`；初始流头在客户端流头之后发出并回显客户端 `to`（不再硬编码 `localhost`）。`tls-login-demo.sh` 新增 TLS 1.2 标准库 PLUS 客户端实连（TC-XMPP-078 / TC-ENC-015）。
- **并发登录修复**：`(npl tls)` 异步引擎握手状态非跨虚拟线程并发安全，c2s 以 `with-tls-handshake!` 串行化握手，slixmpp 双客户端 3/3 稳定登录与互发。
- 用例：`scripts/tls-login-demo.sh`（明文拒绝、TLS 登录、加密互发）、`scripts/offline-mam-demo.sh`、`scripts/iq-features-demo.sh`。

### 26.4 `(messaging offline)` / `(messaging mam)` — `TESTED`（T-MSG-004/005, T-XEP-020/021）
- 迁移 0006–0009：`scram_credentials`、`offline_messages`、`archive_messages`、`sm_states`；`archive_messages` 唯一键为 `(owner, stanza_id)`（同一 stanza 在收发双方各一条归档）。
- `archive-message!`/`store-offline!`/`fetch-offline!`/`mam-records`/`delay-stamp`/`with-delay-stamp`/`with-from-attr`；`mam-result-xml`/`mam-fin-xml`/`rsm-set-xml`。
- 用例：`pkgs/messaging/tests/offline.scm`（离线写入/顺序/清空、归档 peer 过滤、UTC 延迟戳、MAM XML）、`scripts/offline-mam-demo.sh`（离线投递带 `<delay>`、MAM `<result>` + `<fin complete='true'>` + RSM `<count>1</count>`）。

### 26.5 `(xmpp xep-iq)` — `TESTED`（T-XEP-001/002/004/005/006）
- `iq-response` 纯 SXML：ping → result；disco#info（identity + 7 个 feature）/disco#items；version；last（seconds=0）；time（`<tzo>+00:00</tzo>` + UTC）；未知 IQ → `feature-not-implemented`。
- 用例：`pkgs/xmpp/tests/xep-iq.scm`、`scripts/iq-features-demo.sh`（真实 TCP 逐条断言，含未知 IQ 后会话仍 bound）。

### 26.6 可见 demo（`scripts/demo-all.sh` 一键跑）
| 脚本 | 演示内容 |
| --- | --- |
| `scripts/two-user-demo.sh` | I1 永久回归：明文 loopback 两人互发 + 6 个负例 |
| `scripts/tls-login-demo.sh` | `openssl s_client -starttls xmpp`（TLSv1.3）+ 明文 SASL 被拒 + 两个 TLS 客户端加密互发 |
| `scripts/offline-mam-demo.sh` | bob 离线时 alice 发消息 → 上线按序收到 `<delay>` → MAM 查询出归档 |
| `scripts/iq-features-demo.sh` | ping / disco#info / version / last / time / 未知 IQ |
- 四个脚本均已纳入 `scripts/pr-gate.sh`；启动前检查端口空闲、结束时按 PID 与端口双重清理 `npl-driver` 子进程，无遗留进程。

> 口径说明：本大步把 I2 的部分 XEP 子库以共享 `(xmpp xep-iq)`、`(messaging mam)` 实现，未按 §9.9 为每个 XEP 单独建子库；`T-XEP-001..007/020..022` 的 U 层与 E 层行为已覆盖，若后续需要逐 XEP 子库拆分需按 `AGENT-RULES.md` §8 先报告。SCRAM、PRECIS/IDNA 全量、存储池/重试、jobs worker 等剩余 I2 任务仍未开始。

---

## 27. 优雅停机闭环（T-ROOT-005 接线 / shutdown 指令）

### 27.1 `lib/messages/app.sld` — `TESTED`
- `control-port cfg`：默认 `http-port + 1`，可用 `MESSAGES_CONTROL_PORT` 覆盖，仅绑定 `127.0.0.1`。
- `cmd-shutdown cfg`：向控制端口发 `shutdown\n`，读回 `ok\n` 后退出 0；连不上时打印明确原因并返回 #f。
- `cmd-serve` 改为组件化：`(messages lifecycle)` 的 `make-supervisor` 注册 `c2s`（`start-listener`/`stop-listener` + 占位 drain）与 `http`（`http-server-start` 保存句柄 / `http-server-stop`），`supervisor-start!` 顺序启动；控制监听器收到指令后 `supervisor-stop!` 逆序停组件 → `tcp-close` 控制端口 → `cmd-serve` 返回、进程退出。不再使用阻塞的 `http-serve`。
- `run-app` 增加 `shutdown` 分发，`cli-usage` 列出该命令。
- 用例：`scripts/test-shutdown.sh`（TC-ROOT-017：serve 就绪 → 发指令 → 2 秒内退出 → 三个端口释放 → 无新增 `npl-driver` 残留，5/5 PASS）、`scripts/pr-gate.sh`（纳入 PR 门禁）。

### 27.2 `scripts/with-server.sh` — `TESTED`
- 统一服务起停 helper：`--tls`（自签证书）/ `--port` / `--http` / `--control` / `--db`，启动前校验三个端口空闲、轮询 healthz 就绪、执行传入命令，退出时**优先发 `messages shutdown` 指令**，未响应再按 PID（`pkill -P` + `kill`）与端口（`lsof`）兜底清理。
- 四个 demo 脚本与 `scripts/test-shutdown.sh` 的 cleanup 已统一采用「shutdown 指令 → 兜底清理」两段式；`MESSAGES_CONTROL_PORT` 各自独立分配（18186/18190/18194/18195），避免与既有测试端口冲突。

> 根因记录：此前 `timeout 8 npl run messages serve 2>&1 | head -20` 使 ad-hoc 诊断命令挂 48 分钟——`timeout` 只杀 `npl` 包装进程，派生的 `npl-driver` 子进程 reparent 到 PID 1 且继承 stdout 管道，`head` 永远等不到 EOF；serve 是长驻进程，没有停止指令就一直跑。现在有正规指令与统一 helper，脚本侧不再出现该组合。
>
> 已知限制：c2s 组件的 drain 目前是占位（`#t`），**在途连接出站队列的真正排空**仍留 `T-ROOT-014`（I10 `drain!`）；停机时进程退出由 OS 关闭剩余 socket，端口与进程均无残留，但不保证在途 stanza 全部送达。

---

## 28. 通用 XMPP 客户端互通实测（I4 前置缺口盘点）

### 28.1 `pkgs/xmpp/lib/xmpp/bind.sld` — `TESTED`（id 回显修复）
- `bind-result` 增加可选 `id`，c2s 传入客户端 bind IQ 的 `id`。此前 bind 结果不带 `id`，通用客户端按 id 匹配 IQ 结果，会一直等不到 `session_start`。
- 用例：`pkgs/xmpp/tests/features-sasl-bind.scm`（`TC-XMPP-047 id echoed`）；实测 `slixmpp 1.18.0` 完整握手到 `session_start`。

### 28.2 实测结论（2026-12-22，slixmpp 1.18.0 + 自签证书 + STARTTLS）
| 行为 | 结果 |
| --- | --- |
| 流头 → `<starttls><required/>` → `<proceed/>` → TLSv1.3 握手 → mechanisms(PLAIN) | ✅ 通过 |
| `<auth mechanism='PLAIN'>` → `<success/>` → 新流头 → `<bind/>` → `<iq type='result' id=...><jid>` | ✅ 通过（`session_start`，boundjid 正确） |
| 登录后 `get_roster()` | ❌ `<iq type='error'><feature-not-implemented/></iq>`（I3 `T-PRES-001` 未做） |
| 初始 `<presence/>` | 服务端静默忽略，会话不断 |
| 发消息给离线 JID | ✅ 回 `<error type='wait'><recipient-unavailable/></error>` |
| 两个真实客户端并发登录并互发 | 一次成功、**多次复现超时**（并发/时序不稳定，见已知限制） |

### 28.3 `scripts/xmpp-client-demo.sh` — 实验性
- 两个 slixmpp 客户端经 STARTTLS 登录并互发消息；需 `python3 -m pip install slixmpp`，**不纳入 pr-gate**（外部依赖 + 并发不稳定）。
- 用法：`sh scripts/xmpp-client-demo.sh`。

### 28.4 已知限制（通向"通用客户端正式可用"的缺口，2026-12-23 更新）
1. ✅ **SASL SCRAM-SHA-256/SHA-1(-PLUS)** 已落地（T-AUTH-010/011、T-XMPP-013/014、T-ENC-004）：RFC 5802/7677 向量、ServerSignature `v=` 校验、`tls-server-end-point` CB 协商与伪造拒绝、惰性派生与 `admin add-user` 预生成；`tls-exporter` 类型已支持 U 层，TLS 1.3 下 slixmpp 回退非 PLUS。
2. **roster / 订阅状态机 / presence 广播** 未实现（I3 `T-PRES-*`），实测 `get_roster()` 报 `feature-not-implemented`。
3. **XEP-0198 SM / Carbons / 完整 MAM** 未实现，`TC-X-005` 要求 Conversations 四项全通过。
4. ✅ **RFC 顺序与流头 `to`** 已修正：初始/STARTTLS/SASL 后均等客户端新流头再回 features，服务端流头回显客户端 `to`。
5. **自签证书**：通用客户端默认拒绝不受信证书，需要 CA/信任配置（运维项）。
6. ✅ **并发登录** 已修复：串行化 `(npl tls)` 握手（`with-tls-handshake!`），`scripts/xmpp-client-demo.sh` 连续 3/3 双客户端登录并互发成功。
7. IQ result 未带 `from`/`to`；未知顶层 stanza 静默忽略；错误条件仅 8 个子集。
