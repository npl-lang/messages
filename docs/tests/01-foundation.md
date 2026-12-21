# 测试用例库 · 底座

> 本文是 `docs/EXECUTION-PLAN.md` 所述文档集的一部分（`docs/tests/01-foundation.md`），给出 ROOT / STOR / JOBS / TEST / TELE / DNS / WEB / PG / SCHEMA / CI 十个域的 `TC-*` 用例全集。

**图例**

- 层级：`U`=单元、`I`=集成、`E`=端到端、`X`=互通、`S`=安全、`L`=负载；`U`/`I` 由 `npl test` 的 `(npl test)`（SRFI 64 兼容）执行。
- 迭代：`I1`…`I10`（对应 `v0.1.0`…`v1.0.0`）。
- 关联任务：`T-<域>-NNN`；用例 ID `TC-<域>-NNN`；每表 7 列，期望结果一律为精确值、字符串、计数或错误名。

## ROOT

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-ROOT-001 | U | I1 | T-ROOT-001 | `(default-config)` | 逐一调用 10 个字段访问器 | `config-domain="localhost"`；`config-data-dir="./data"`；`config-driver='sqlite3`；`config-dsn="./data/messages.db"`；`config-log-level="info"`；`config-xmpp-port=5222`；`config-xmpp-host="127.0.0.1"`；`config-allow-plaintext=#f`；`config-http-host="127.0.0.1"`；`config-http-port=8080` |
| TC-ROOT-002 | U | I1 | T-ROOT-001 | `'((domain "example.org") (data-dir "/srv/messages") (db (driver sqlite3) (dsn "/srv/messages/m.db")) (xmpp (port 5223)))` | `config-from-alist` 后取 3 个访问器 | `config-domain="example.org"`；`config-dsn="/srv/messages/m.db"`；`config-xmpp-port=5223`；`config-driver='sqlite3`；未给出的 `xmpp-host`/`allow-plaintext` 取默认值 |
| TC-ROOT-003 | U | I1 | T-ROOT-001 | 嵌套 `(http (host "0.0.0.0") (port 9090))` 与扁平键 `(http-port 8081)` 两种输入 | `config-from-alist` 后比较 `config-http-host`/`config-http-port` | 嵌套输入得 `"0.0.0.0"` 与 `9090`；仅扁平键时得 `"127.0.0.1"` 与 `8081`；`config->alist` 恰含 10 项 |
| TC-ROOT-004 | U | I1 | T-ROOT-001 | 环境变量 `MESSAGES_DOMAIN=example.net`、`MESSAGES_XMPP_PORT=52220`、`MESSAGES_HTTP_PORT=8088`、`MESSAGES_DB_DSN=:memory:`、`MESSAGES_LOG_LEVEL=debug` | `load-config #f` 后取值 | 依次为 `"example.net"`、`52220`、`8088`、`:memory:`、`"debug"`；`config-valid?` 为 `#t` |
| TC-ROOT-005 | S | I1 | T-ROOT-001 | `default-config` 分别改成 `domain=""`、`driver='mysql`、`xmpp-port=0`、`http-port=65536` | 对 4 个配置调用 `config-valid?` | 4 次结果全部为 `#f`（精确返回 `#f` 而非异常）；`xmpp-port=1` 与 `65535` 时为 `#t` |
| TC-ROOT-006 | S | I1 | T-ROOT-001 | `load-config #f`、`load-config "/不存在的路径/config.scm"`、`--config` 指向含 `((domain "d.example"))` 的临时文件 | 三次 `load-config` 并比较域名 | 前两次 `config-domain="localhost"`；第三次 `"d.example"`；三次 `config-valid?` 均为 `#t` |
| TC-ROOT-007 | U | I1 | T-ROOT-004 | `default-config` + `make-hooks` → `make-context` | 调用 `context-domain`、`context-now`、`context-log`、`bridge-rules` 首项 | `context-domain="localhost"`；`context-now > 0`；`bridge-rules` 首项为 `(follow-remote-same-software . roster-subscription-both)`；`context-config` 与输入同一对象 |
| TC-ROOT-008 | I | I1 | T-ROOT-003 | `make-hooks` 注册 2 个 `sync 'ping` hook（返回 `n` 与 `(* n 2)`） | `hook-count` 后 `hook-emit! h 'sync 'ping 10` | `hook-count=2`；返回值精确为 `'(10 20)`；调用顺序日志为 `'((a 10) (b 10))`（按注册顺序追加） |
| TC-ROOT-009 | I | I1 | T-ROOT-003 | 同上，另注册 1 个 `after-commit 'ping` hook | `hook-emit!` 两个 phase；发未知事件；`hook-clear!` | `after-commit` 计数 `1`、返回值 `'(after)`；sync 阶段触发不影响 after-commit 阶段（隔离）；未知事件返回 `'()`；清空后 `hook-count` 全部为 `0` |
| TC-ROOT-010 | I | I1 | T-ROOT-002 | `make-supervisor`，注册组件 `"a"`、`"b"` 及各自 start/stop thunk | `supervisor-start!` → `supervisor-state` → `supervisor-stop!` → `supervisor-state` | 启动后 `'running`、启动顺序 `'(b a)`；停止后 `'stopped`、完整日志 `'(stop-a stop-b b a)`（逆序停止）；`supervisor-components` 含 2 项；某 start thunk 抛错时状态为 `'failed` 且已启动组件被回滚 |
| TC-ROOT-011 | U | I1 | T-ROOT-006 | 参数 `'("--config" "/tmp/c.scm" "-v" "doctor")` 与 `'("--config=/tmp/c.scm" "--verbose" "doctor")` | `parse-cli` 并读取各访问器 | 两种形式均得 `cli-command="doctor"`、`cli-config-path="/tmp/c.scm"`、`cli-verbose?=#t`、`cli-help?=#f`、`cli-version?=#f` |
| TC-ROOT-012 | U | I1 | T-ROOT-006 | `'("--config" "/tmp/c.scm" "--" "serve" "extra")`、`'("-h")`、`'("-V")`、无参数 `'()` | 逐次 `parse-cli` 并检查 `cli-rest`/`cli-command`/`cli-usage` | 首例 `cli-command="serve"` 且 `cli-rest='("extra")`；`-h` 得 `cli-help?=#t`；`-V` 得 `cli-version?=#t`；空参数得 `cli-command="help"`；`cli-usage` 含精确串 `"用法: messages [选项] <命令> [参数]"` |
| TC-ROOT-013 | S | I1 | T-ROOT-006 | `'("--bogus")` 与 `'("--config")` 后无路径 | `parse-cli`（`test-error` 捕获） | 两次均抛 `error`，错误名/消息分别精确含 `"未知选项: --bogus"` 与 `"--config 需要一个路径参数"`；退出码非 `0` |
| TC-ROOT-014 | E | I1 | T-ROOT-002 | `messages serve`，默认端口 `8080`，先执行 `migrate!` | 依次发 `GET /`、`/healthz`、`/readyz`、`/metrics` | 状态均 `200`；body 分别为 `"npl-messages P0\n"`、`"{""status"":""ok""}\n"`、`"ready\n"`；`/metrics` 文本含 `http_requests_total` 且 `Content-Type="text/plain; version=0.0.4"` |
| TC-ROOT-015 | E | I1 | T-ROOT-002 | 同上进程，另发 `GET /nope`；`npl run messages doctor` | 读取响应头、再次取 `/metrics`、`request-path` 去 query、跑 doctor | `/nope` 为 `404` 且 body `"Not Found\n"`；每响应精确含 3 个安全头 `X-Content-Type-Options: nosniff`、`X-Frame-Options: DENY`、`Content-Security-Policy: default-src 'self'`；两次请求后 `http_requests_total` 递增 `2`；`request-path "/readyz?x=1"` 为 `"/readyz"`；doctor 输出 `"doctor: 全部通过"` 且退出码 `0` |
| TC-ROOT-016 | U | I1 | T-ROOT-004 | `make-context` + 内存 registry | `context-registry`/`set-registry!`/`context-now` | `context-registry` 与传入对象同一；`context-now` 为 UTC epoch ms 整数且 > 0；`context-storage`/`set-storage!` 往返一致 |
| TC-ROOT-017 | I | I1 | T-ROOT-005 | supervisor 下有 2 个在途连接 | `supervisor-stop!` | 先停 accept 再排空出站队列再断链；顺序日志精确为 `'(stop-accept drain-c1 drain-c2 close-c1 close-c2)`；状态 `'stopped` |
| TC-ROOT-018 | E | I2 | T-ROOT-007 | 空 DB | `npl run messages worker` 与 `admin add-user` | worker 启动后能认领任务；admin 命令退出 0；未知命令退出码 `1` 且提示 `"未知命令"` |
| TC-ROOT-019 | U | I2 | T-ROOT-008 | `MESSAGES_TLS_CERT_FILE`/`MESSAGES_TLS_KEY_FILE`/`MESSAGES_TLS_MIN_VERSION` | `load-config` 后取值 | 三项依次为文件路径、文件路径、`"1.2"`；未设置时 `doctor` 输出含 `"证书未配置"` |
| TC-ROOT-020 | E | I2 | T-ROOT-009 | 有效证书/过期证书/缺主密钥/迁移落后 | 4 次 `npl run messages doctor` | 分别输出证书 `[OK]`、证书 `[FAIL]` 且含原因、主密钥 `[FAIL]`、迁移版本 `[FAIL]`；4 次中仅第 1 次退出码 `0` |
| TC-ROOT-021 | E | I2 | T-ROOT-010 | `npl run messages --help` / `--version` / 未知命令 | 三次执行 | 前两次退出码 `0`，`--version` 输出含 `"0.2.0"`（与 `package.meta` 的 `version` 一致）；未知命令退出码 `1` |
| TC-ROOT-022 | I | I2 | T-ROOT-011 | `with-tx` 内注册 `after-commit` hook | 事务提交 / 事务回滚 | 提交后 `jobs` 恰 1 行；回滚后 `jobs` 0 行且 hook 未触发 |
| TC-ROOT-023 | I | I4 | T-ROOT-012 | v0.1.0 配置文件（无 TLS 项） | 在 v0.4.0 启动 serve | 退出码 `0`；`/healthz` 200 `{"status":"ok"}`；新增配置项取默认值 |
| TC-ROOT-024 | U | I10 | T-ROOT-013 | `MESSAGES_NODE_ID=n1`、`MESSAGES_CLUSTER_NOTIFY=messages_events` | `load-config` | ctx 携带 `node-id="n1"` 与通道名，缺省 `node-id` 为 36 字符 UUID v7 |
| TC-ROOT-025 | E | I10 | T-ROOT-014 | 10 个在途 stanza 的连接 | `drain!` 后退出 | 10 条全部落库/送达后才退出；退出码 `0`；无截断 stanza |
| TC-ROOT-026 | U | I4 | T-ROOT-015 | `'("--bogus")`、`'("--config")` 无路径、无参数 | `parse-cli` | 前两者抛含 `"未知选项"`/`"--config 需要一个路径参数"` 的错误；`cli-usage` 含 `doctor`、`migrate`、`serve`、`worker`、`admin` 五个命令名 |

## STOR

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-STOR-001 | I | I1 | T-STOR-001 | `open-storage 'sqlite3 ":memory:"` | 连续两次 `migrate!` | 首次返回 `5`、二次返回 `5`（幂等）；`store-version=5`；两次返回值恒等于 `migration-list` 的最大版本 |
| TC-STOR-002 | I | I1 | T-STOR-001 | 同 TC-STOR-001 迁移后的连接 | 查 `schema_migrations`、`accounts`、`jobs`、`audit_log`、`account_credentials` | `schema_migrations` 恰 `5` 行（= SQL 源文件数）；`SELECT COUNT(*) FROM accounts` 为 `0`；`jobs`、`audit_log`、`account_credentials` 表存在；`jobs_ready_idx` 索引存在 |
| TC-STOR-003 | I | I1 | T-STOR-001 | 同上，另加载 `migration-list` | `db-health`、`migrations-up-to 2`、比对生成物与 5 个 SQL 源 | `db-health=#t`（`SELECT 1` 成功）；`migrations-up-to 2` 长度为 `2` 且版本为 `(1 2)`；`migration-list` 版本序列精确为 `(1 2 3 4 5)`；`migration-data.sld` 与 SQL 源文件逐字节一致 |
| TC-STOR-004 | U | I1 | T-STOR-002 | 4 个方言名 `'sqlite`、`'sqlite3`、`'postgresql`、`'postgres` | `dialect-by-name` + `placeholder` | 前两者得 `dialect-sqlite` 且 `placeholder="?"`；后两者得 `dialect-postgresql` 且 `placeholder="$"` |
| TC-STOR-005 | U | I1 | T-STOR-002 | `"SELECT ?, ? FROM t WHERE x = 'a?b'"` | `rewrite-placeholders dialect-postgresql` 与 `dialect-sqlite` | PG 结果精确为 `"SELECT $1, $2 FROM t WHERE x = 'a?b'"`（跳过字符串字面量中的 `?`）；SQLite 结果与原串逐字符相同 |
| TC-STOR-006 | S | I1 | T-STOR-002 | `"SELECT 1"`、`"SELECT '?' , ?"`、含转义引号 `"SELECT 'it''s?' , ?"` | 三次 PG 改写 | 依次为 `"SELECT 1"`、`"SELECT '?' , $1"`、`"SELECT 'it''s?' , $1"`；计数器不因字面量内 `?` 递增 |
| TC-STOR-007 | U | I1 | T-STOR-002 | `upsert-clause '("id") '("a" "b")` | 直接调用 | 精确返回 `"ON CONFLICT (id) DO UPDATE SET a=EXCLUDED.a,b=EXCLUDED.b"` |
| TC-STOR-008 | U | I1 | T-STOR-002 | `#t`、`#f`、`1`、`0`、`now-ms` | `bool->int`/`int->bool` 往返并检查 `now-ms` | `#t→1`、`#f→0`；`1→#t`、`0→#f`；`now-ms` 为精确整数且 `> 1700000000000` |
| TC-STOR-009 | U | I1 | T-STOR-002 | `sqlite-pragmas` | 读取列表 | 精确为 `("PRAGMA foreign_keys=ON" "PRAGMA journal_mode=WAL" "PRAGMA synchronous=NORMAL" "PRAGMA busy_timeout=5000")`，长度 `4` |
| TC-STOR-010 | I | I1 | T-STOR-002 | 临时文件 SQLite DSN | `open-storage 'sqlite3 <file>` 后查 `PRAGMA journal_mode`/`foreign_keys`/`busy_timeout` | 依次为 `"wal"`、`1`、`5000`；`storage-dialect` 为 `dialect-sqlite` |
| TC-STOR-011 | S | I1 | T-STOR-002 | `open-storage 'mysql "x"`、`dialect-by-name 'oracle` | 两次调用（`test-error`） | 分别抛 `error`，消息含 `"open-storage: unknown driver"` 与 `"dialect-by-name: unknown dialect"`；不创建任何连接 |
| TC-STOR-012 | I | I1 | T-STOR-002 | 已打开的 SQLite 句柄 | `close-storage` 后再 `db-health` | `db-health` 返回 `#f`（被 `guard` 捕获）且无未捕获异常 |
| TC-STOR-013 | U | I1 | T-STOR-001 | `migration-list` 全部记录 | 读取 `migration-version`/`migration-name`/`migration-sql` | 版本 `(1 2 3 4 5)`；名称 `("schema_migrations" "accounts" "jobs" "audit_log" "account_credentials")`；`0003` 的 SQL 含 `"CREATE INDEX IF NOT EXISTS jobs_ready_idx"`；`0005` 的 SQL 含 `"account_credentials"` |
| TC-STOR-014 | I | I1 | T-STOR-001 | `scripts/gen-migrations.scm` 与 5 个 SQL 源文件 | 连续两次 `generate!` 并比对 `migration-data.sld` | 两次生成物字节完全相同；`migration-records` 长度为 `5` 且等于 SQL 源文件数；无 SQL 文件遗漏；`npl build --lib` 退出码 `0` |
| TC-STOR-015 | U | I1 | T-STOR-001 | `ends-with? "0005_account_credentials.sql" ".sql"`、`version<?`、`sort-entries` 乱序条目 | 调用生成脚本辅助函数 | `ends-with?=#t`；`sql-files` 恰 `5` 个文件；`sort-entries` 结果版本序列 `(1 2 3 4 5)` |
| TC-STOR-016 | I | I2 | T-STOR-004 | `make-pool` 上限 `4` | 连续 5 次 `pool-acquire` | 前 4 次返回互不相同的连接句柄，第 5 次返回 `#f`（或阻塞至超时 `5000` 毫秒）；池计数 `4` |
| TC-STOR-017 | I | I2 | T-STOR-004 | 已借满的池 | `pool-release` 一个后再 `pool-acquire`；`pool-close-all` | 归还后可再次借出且总数仍 `4`；`pool-close-all` 后 4 个连接 `db-health` 均为 `#f` |
| TC-STOR-018 | S | I2 | T-STOR-004 | 池中某连接被外部关闭 | `pool-acquire` 触发重连后 `db-health` | 返回健康连接且 `db-health=#t`；不复用已关闭句柄；池大小仍 `4` |
| TC-STOR-019 | S | I2 | T-STOR-004 | 上限 `4` 的池，8 个并发借还线程 | 同时 `pool-acquire`/`pool-release` 并记录句柄集合 | 任意时刻同时借出数 `≤ 4`；无两个线程拿到同一句柄；结束后可用句柄恰 `4` 个 |
| TC-STOR-020 | U | I2 | T-STOR-005 | 结构化错误 SQLSTATE `40001`、`23505`、`08006`、`42P01` | `retryable?` 逐个判断 | 依次为 `#t`、`#f`、`#t`、`#f`；`dbi-error-transient?` 对 `40001` 为 `#t` |
| TC-STOR-021 | I | I2 | T-STOR-005 | `with-retry` 包裹的事务，第 1 次抛 `40001`，第 2 次成功 | 执行并记录调用次数 | 总调用次数 `2`；最终提交成功且表内恰 `1` 行 |
| TC-STOR-022 | S | I2 | T-STOR-005 | `with-retry` 包裹的事务，抛 `23505` | 执行并计数 | 调用次数 `1`；原样抛出 `dbi-error` 且 `dbi-error-constraint` 非空；无重试 |
| TC-STOR-023 | S | I2 | T-STOR-005 | `with-retry` 上限 `3`，每次都抛 `40001` | 执行并计数 | 精确调用 `3` 次后抛出 `dbi-error`；消息含 `"重试次数耗尽"`；表内 `0` 行 |
| TC-STOR-024 | I | I2 | T-STOR-005 | `40001` 后第 2 次成功，fake clock 驱动退避 | 记录两次调用间隔 | 间隔为 `1000` 毫秒整数（`backoff-ms 1`）；第 3 次若失败为 `2000` 毫秒 |
| TC-STOR-025 | I | I2 | T-STOR-006 | `blob-put` 写入内容为 `"hello"` 的字节 | 记录返回哈希与落盘路径 | 返回 64 位小写 hex SHA-256 串；路径形如 `<data-dir>/blobs/<前2字符>/<前2字符>/<hash>`（哈希分桶）；文件字节内容为 `"hello"` |
| TC-STOR-026 | I | I2 | T-STOR-006 | 上一步的哈希 | `blob-get` 后比较字节 | 返回 bytevector 与输入逐字节相同；长度为 `5` |
| TC-STOR-027 | S | I2 | T-STOR-006 | 相同内容 `"hello"` 写两次、不同内容 `"world"` 写一次 | 统计 blobs 目录文件数与哈希 | 文件数恰 `2`（相同内容去重）；两次 `"hello"` 返回哈希完全相同；`"world"` 哈希不同 |
| TC-STOR-028 | S | I2 | T-STOR-006 | 已存在 blob | `blob-delete` → `blob-get` → 再 `blob-delete` | 首次删除 `#t`；`blob-get=#f`；二次删除返回 `#f` 且不抛异常 |
| TC-STOR-029 | S | I2 | T-STOR-006 | 落盘文件被篡改为 `"evil"`，哈希仍为原值 | `blob-get` 做哈希校验 | 抛 `error`，消息含 `"blob hash mismatch"`；不返回被篡改内容 |
| TC-STOR-030 | I | I1 | T-STOR-003 | 领域仓储 `accounts` | 新建 `alice@localhost` 并查询，再改状态 | 新建返回 uuid-v7 文本；`account-by-username` 命中 `1` 行，`kind="human"`、`status="active"`；`created_at` 为 13 位毫秒整数 |
| TC-STOR-031 | S | I1 | T-STOR-003 | 已存在的 `(domain="localhost", username="alice")` | 再次插入同一组合 | 抛 `dbi-error` 且 `dbi-error-constraint` 非空、SQLSTATE 为 `23505`（SQLite 为 `UNIQUE constraint failed`）；行数仍 `1` |
| TC-STOR-032 | I | I2 | T-STOR-012 | `audit_log` 仓储，3 条动作 | 按 `created_at` 查询 | 返回 `3` 行且顺序与写入顺序一致；`metadata` 以 TEXT 存且取回 JSON 字符串逐字符相同 |
| TC-STOR-033 | S | I2 | T-STOR-011 | 事务内写 `accounts` 并注册 after-commit hook，随后强制回滚 | 检查表与 hook 触发次数 | 表内 `0` 行；hook 触发次数 `0`（事务回滚后外部副作用不可见） |
| TC-STOR-034 | I | I2 | T-STOR-012 | 25 条 `audit_log`，`page-size=10` | 取 `page=0`、`page=1`、`page=2` | 行数依次为 `10`、`10`、`5`；三页 id 集合不相交，合并恰 `25` 个 |
| TC-STOR-035 | S | I1 | T-STOR-002 | `page=999`、`page-size=-1` | 两次分页查询 | `page=999` 返回空表且不抛异常；`page-size=-1` 抛 `error`，消息含 `"invalid page size"` |
| TC-STOR-036 | I | I2 | T-STOR-007 | JSON 对象含数字与中文 | 存 TEXT 后取回并按 `json-canonicalize` 比较 | 取回字符串与 `json->canonical-string` 输出逐字符相同；数字不丢失精度（精确整数） |
| TC-STOR-037 | U | I1 | T-STOR-002 | `#t`/`#f` 落库列 | 写入后读原始整数再 `int->bool` | 原始值分别为 `1`/`0`；往返还原 `#t`/`#f` |
| TC-STOR-038 | I | I1 | T-STOR-002 | `now-ms` 与 `created_at` | 写入后读出比较 | `created_at` 为精确整数、`>= now-ms` 且 `< now-ms + 1000`；无 inexact 浮点 |
| TC-STOR-039 | S | I1 | T-STOR-002 | 超长字符串 `1` MiB 写入 `payload` | 存入并取回 | 长度恰 `1048576` 字节且内容一致；不截断、无异常 |
| TC-STOR-040 | L | I1 | T-STOR-002 | 1000 次 `enqueue!` 式仓储写入（单写者） | 统计行数与耗时 | 表中恰 `1000` 行，无重复 id；`db-health=#t` |
| TC-STOR-041 | I | I4 | T-STOR-022 | PG 容器 + `register-postgresql-driver!` | `open-storage 'postgresql <dsn>` 后 `migrate!` | `storage-dialect=dialect-postgresql`；`migrate!` 返回 `17`；`schema_migrations` 恰 `17` 行 |
| TC-STOR-042 | I | I4 | T-STOR-022 | 同上 PG 句柄 | 二次 `migrate!`、`db-health`、`close-storage` | 二次返回 `17`；`db-health=#t`；关闭后 `db-health=#f` |
| TC-STOR-043 | I | I4 | T-STOR-022 | `"INSERT INTO accounts (...) VALUES (?,?,?,?)"` 走 PG | 经 `rewrite-placeholders` 执行并查询 | SQL 参数变为 `$1,$2,$3,$4`；插入成功且回查 `1` 行 |
| TC-STOR-044 | I | I4 | T-STOR-022 | 双后端同套 `accounts` 仓储用例 | SQLite 与 PG 各新建 `alice@localhost` | 两后端均返回 `1` 行、`status="active"`、`kind="human"`；字段名与类型映射一致 |
| TC-STOR-045 | I | I4 | T-STOR-022 | 双后端同套 `jobs` 队列用例 | 各 `enqueue!` 2 条后 `claim!` | 两后端 `pending=2`、认领后 `running=1`、`ack!` 后 `done=1`；语义完全一致 |
| TC-STOR-046 | I | I4 | T-STOR-022 | 双后端 `dbi-with-transaction` 提交与回滚 | 各写 1 行后提交、再写 1 行后回滚 | 提交分支 `1` 行；回滚分支 `0` 行；两后端结果一致 |
| TC-STOR-047 | S | I4 | T-JOBS-008 | PG `SELECT ... FOR UPDATE SKIP LOCKED`，两个 worker 并发认领 2 条任务 | 同时 `claim!` | 两 worker 得到 `2` 个互不相同的 id；无重复认领；无死锁；`running=2` |
| TC-STOR-048 | I | I4 | T-STOR-022 | 双后端 `upsert-clause` 生成的 SQL | 对同一主键连写两次（`ON CONFLICT DO UPDATE`） | 两后端均只剩 `1` 行，且 `a`/`b` 列为第二次写入值；字符串精确为 `ON CONFLICT (id) DO UPDATE SET a=EXCLUDED.a` |
| TC-STOR-049 | I | I4 | T-STOR-020 | 双后端 `INSERT ... RETURNING id` | 执行并读取 | 两后端均返回 1 个 uuid-v7 文本且与落库 id 相同 |
| TC-STOR-050 | I | I4 | T-STOR-022 | 双后端 JSON TEXT 列 | 存含精确整数与中文的 JSON 后取回 | 两后端取回串完全相同，逐字符等于 `json->canonical-string` 输出 |
| TC-STOR-051 | I | I4 | T-STOR-022 | 双后端执行全部已登记迁移 1..17（I4 时点） | 一次 `migrate!` 后重复一次 | 两后端 `store-version=17`、`schema_migrations` 恰 `17` 行；二次迁移仍为 `17` |
| TC-STOR-052 | S | I4 | T-STOR-022 | 双后端各触发一次唯一约束冲突 | 捕获 `dbi-error` 并读 `dbi-error-sqlstate`/`dbi-error-constraint` | 两后端 `constraint?=#t`、`transient?=#f`；SQLSTATE 分别为 `23505` 与 SQLite 的约束错误名，均被归入同一分类 |
| TC-STOR-053 | S | I4 | T-STOR-022 | 无效 PG DSN 与不存在目录的 SQLite DSN | 两次 `open-storage` | 两次均抛 `dbi-error` 且 `dbi-error-sqlstate` 非空；不产生半打开句柄 |
| TC-STOR-054 | L | I4 | T-STOR-022 | 双后端各 100 并发写入 | 统计行数与重复 id | 两后端均恰 `100` 行、重复 id 数 `0`；`db-health=#t` |
| TC-STOR-055 | I | I4 | T-STOR-022 | 双后端布尔与时间戳列 | 各写 `#t` 与 `now-ms` 后读 | 两后端原始布尔值均为 `1`；时间戳均为精确整数且相等量级；`int->bool` 还原 `#t` |
| TC-STOR-056 | I | I4 | T-STOR-022 | 双后端 `audit_log` 3 条与 blob 元数据 | 按 `created_at` 查询与元数据回读 | 两后端均返回 `3` 行且顺序一致；blob 哈希（64 位 hex）两端相同 |
| TC-STOR-057 | I | I4 | T-STOR-022 | 双后端 `migrations-up-to 17` | 调用并比对版本序列 | 两后端均返回长度 `17`、版本序列 `(1 2 ... 17)` |
| TC-STOR-058 | S | I4 | T-STOR-022 | 故意损坏的迁移 SQL（缺 `;`）在双后端执行 | `migrate!` 并查版本表 | 事务回滚；`store-version` 保持迁移前值；`schema_migrations` 不新增行 |
| TC-STOR-059 | I | I4 | T-STOR-022 | 双后端 `close-storage` 后再 `store-version` | 执行 | 两后端均返回 `#f` 或被 `guard` 捕获的结构化错误，无进程崩溃 |
| TC-STOR-060 | L | I4 | T-STOR-022 | 双后端连续 100 次打开/迁移/关闭 | 统计句柄泄漏与版本 | 每次 `store-version=17`（I4 已发布到 0017）；结束后活跃连接数 `0`；无临时文件残留 |
| TC-STOR-061 | U | I4 | T-STOR-023 | 版本号 `[1,2,4]` / `[1..17]` / `[3,2,1]` | `migrate-check` | 分别报 `missing-version=3` / `[OK]` / `out-of-order`；失败时 `doctor` 输出 `[FAIL]` |
| TC-STOR-062 | I | I5 | T-STOR-024 | `domain_policies` 限速 10/s、`domain_blocks` 含 `evil.org` | 读写/查询 | 策略值回读一致；`evil.org` 命中黑名单；白名单优先级可断言 |
| TC-STOR-063 | I | I6 | T-STOR-025 | 本地 Actor `alice` + 远端 Actor `bob@remote` | 写入/读取 | `actors` 1 行本地、`remote_actors` 1 行远端；`key_id` 与 `actor_keys` 关联一致 |
| TC-STOR-064 | I | I6 | T-STOR-026 | 同一 activity id 写两次 | `activities-insert!` | `ap_activities` 恰 1 行（唯一约束），第二次返回 `duplicate` 而非异常 |
| TC-STOR-065 | I | I6 | T-STOR-027 | `Follow`→`Accept` | 读写 `follows` | state 由 `pending` 变 `accepted`；`Undo(Follow)` 后行状态为 `undone` |
| TC-STOR-066 | I | I7 | T-STOR-028 | 1 帖 + 2 媒体 + 2 标签 + 1 提及 | 写入/级联查询 | `posts` 1 行、`post_media` 2 行、`post_tags` 2 行、`post_mentions` 1 行，关联键全匹配 |
| TC-STOR-067 | I | I7 | T-STOR-029 | 20 帖 + 3 种 scope | `timeline-query` 游标分页 | 每页 10 条、无重复无遗漏，3 种 scope 过滤正确 |
| TC-STOR-068 | I | I7 | T-STOR-030 | 一条 XMPP id 与一条 AP uri | `id-map-put!/get` | 双向唯一；重复写入幂等；反向查询返回原 id |
| TC-STOR-069 | I | I8 | T-STOR-031 | 1 节点 + 2 订阅 + 3 条目 + 配置 | 写入/查询 | 4 张表行数分别为 1/2/3/1，`items-query` 按 published 排序 |
| TC-STOR-070 | I | I8 | T-STOR-032 | 1 房间 + 3 归属 + 5 历史 + 1 邀请 | 写入/查询 | 各表行数精确；`history` 按 ts 升序 |
| TC-STOR-071 | I | I9 | T-STOR-033 | 上传槽位 | 状态机 | `pending→used` 一次性；`expire-uploads!` 删除过期行，配额扣减精确 |
| TC-STOR-072 | I | I9 | T-STOR-034 | OAuth 客户端/授权码/token | 写入/查询 | 三表均只存哈希；`token_hash` 为 64 hex；过期码/token 查询返回 `#f` |
| TC-STOR-073 | I | I10 | T-STOR-035 | 两节点 | `notify-send!`/`notify-listen!` | 节点 B 收到 1 次通知，payload 与目标 JID 一致，无重复投递 |
| TC-STOR-074 | I | I10 | T-STOR-036 | 可选对象存储后端 | `blob-put/get/delete` | 与本地后端接口一致；内容哈希相同；删除后 `blob-get` 返回 `#f` |
| TC-STOR-075 | I | I10 | T-STOR-037 | 运行中 SQLite / PG | `backup!` | 生成文件与 SHA-256 校验和；`VACUUM INTO` 产物可 `dbi-open`；PG 备份命令退出 0 |
| TC-STOR-076 | I | I10 | T-STOR-038 | 两节点同时抢租约 | 租约/心跳 | 恰 1 个成功；心跳超时后另一节点可接管，无双写 |
| TC-STOR-077 | U | I10 | T-STOR-039 | `archive_messages`/`posts` 全文检索 | 两后端查询 | 命中结果集相同；dialect 差异只体现在实现层，SQL 调用一致 |
| TC-STOR-078 | L | I10 | T-STOR-040 | 1000 次借还/重试 | 查指标 | 池等待、重试次数、慢查询计数与实测次数精确一致 |
| TC-STOR-079 | I | I2 | T-STOR-008 | 同一 owner 的 3 条离线 stanza（`created_at` 递增）+ 另一 owner 的 1 条 | `offline-insert!`/`offline-for`/`offline-delete!` | `offline-for` 只返回本 owner 的 `3` 条且按 `created_at` 升序；`stanza` 列以 TEXT 存且取回逐字符相同；`offline-delete!` 后该 owner 为 `0` 行、另一 owner 仍 `1` 行 |
| TC-STOR-080 | I | I2 | T-STOR-009 | 20 条归档（2 个 peer、跨 3 个时间窗口） | `archive-append!`/`archive-query`（peer + 时间窗口 + RSM） | 按 peer 过滤只返回该 peer 的行；窗口外行 `0` 条；RSM 分页每页条数与 `first`/`last`/`count` 精确；重复 `stanza_id` 第二次插入抛唯一约束错误且行数不变 |
| TC-STOR-081 | I | I2 | T-STOR-010 | 一个账号的 argon2 哈希 + 两种 mechanism 的 SCRAM 验证子 | 读写 `account_credentials`/`scram_credentials` | argon2 哈希串以 `$argon2id$` 开头且不含明文口令；`(account_id, mechanism)` 唯一，重复写抛约束错误；`salt`/`iterations`/`stored_key`/`server_key` 四列齐全且取回一致 |
| TC-STOR-082 | I | I3 | T-STOR-013 | 两个 owner 各 3 个 roster item（含 `groups`） | `roster-get`/`set`/`remove!`/`roster-version` | 每个 owner 只看到自己的 `3` 项；`subscription`/`ask`/`groups` 取回一致；`remove!` 后该项消失且版本号 `+1`；跨 owner 读写抛 `forbidden` 类错误 |
| TC-STOR-083 | I | I3 | T-STOR-014 | 订阅状态 `none→to→both` 的三次变更 + 一次 probe | 持久化与回读 | 每次变更后落库状态与内存状态机一致；probe 结果缓存命中 `1` 次、未命中回源 `1` 次；进程重启后状态不回退 |
| TC-STOR-084 | I | I3 | T-STOR-015 | 3 个被屏蔽 JID（含 1 个 full JID） | `block-add`/`remove`/`list`/`is-blocked?` | `list` 顺序确定（按插入序）；bare JID 命中 `#t`、full JID 只对同资源命中 `#f`；`remove` 后 `is-blocked?` 为 `#f`；重复 `block-add` 幂等不新增行 |
| TC-STOR-085 | I | I3 | T-STOR-016 | 2 条 SM 状态（`h=5` 与 `h=0`）+ fake clock | `sm-state-get`/`put!` + TTL 清理 | 取回 `h` 与重放窗口条数一致；TTL 到期后 `sm-state-get` 返回 `#f` 且行被清理；未到期行保留；同 id 重复 `put!` 覆盖而非新增 |
| TC-STOR-086 | I | I3 | T-STOR-017 | 一份 vCard XML + 一份头像数据 | `vcard-get`/`set!`、头像数据与 hash | vCard XML 取回逐字符相同；头像 `hash` 与 `SHA-1(data)` 一致；超过 `64` KiB 的 vCard 被拒绝且不落库；跨 owner 读取返回 `#f` |
| TC-STOR-087 | I | I3 | T-STOR-018 | 同一 `(node, ver)` 写两次 + 另一个 ver | `caps-cache-get`/`put!` | 第一次写入后命中；重复写入幂等（行数仍 `1`、内容以最后一次为准）；未知 ver 返回 `#f`；`features` 以 TEXT 存且取回一致 |
| TC-STOR-088 | I | I3 | T-STOR-019 | 同一 `(stanza_id, actor)` 连续两次 `reactions-toggle!` | 写入并查询 | 第一次后 `1` 行；第二次后 `0` 行（toggle）；`(stanza_id, actor, emoji)` 唯一约束生效；不同 actor 的同一 emoji 各自成行 |
| TC-STOR-089 | I | I2 | T-STOR-011 | `with-tx` 内注册 3 个 `after-commit` hook（各自带参数） | 提交 / 回滚两条路径 | 提交后 3 个 hook 按注册顺序各触发 `1` 次且参数与注册时一致；回滚后触发次数 `0`；hook 抛错不影响已提交事务的其它 hook 结果 |
| TC-STOR-090 | I | I4 | T-STOR-021 | PG 池上限 `4` + 同一 SQL 执行 `100` 次 | 借还、prepared 缓存命中统计 | 同时借出数恒 `≤ 4`；prepared 语句缓存命中 `≥ 99` 次（键为规范化 SQL）；连接被服务端断开后自动重连且 `db-health=#t`；`pool-close-all` 后活跃连接 `0` |

## JOBS

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-JOBS-001 | I | I2 | T-JOBS-016 | 内存库完成 `migrate!` | `enqueue!` 两条 `"default"/"ping"/"one"`、`"two"` 后 `job-count "pending"` | 两次 `enqueue!` 返回 `#t`；`job-count st "pending"=2`；id 为 uuid-v7 文本且互不相同 |
| TC-JOBS-002 | I | I2 | T-JOBS-016 | 2 条 pending 任务 | `claim! st "worker-1" "default"` 后查行 | 返回字符串 id；`running=1`；`locked_by="worker-1"`；`locked_until = now + 30000`；`attempts=0` |
| TC-JOBS-003 | S | I2 | T-JOBS-016 | 空队列 | `claim! st "worker-1" "default"` | 返回 `#f`；`running=0`；不写入 `locked_by` |
| TC-JOBS-004 | I | I2 | T-JOBS-016 | 已认领的 `id1` | `ack! st id1` 后查行 | 返回 `#t`；`done=1`；该行 `locked_by=NULL`、`locked_until=NULL` |
| TC-JOBS-005 | I | I2 | T-JOBS-016 | 已认领的 `id2` | `fail! st id2 "boom"` 后查行 | `pending=1`；`attempts=1`；`last_error="boom"`；`run_at = now + 2000`（`backoff-ms 2`） |
| TC-JOBS-006 | U | I2 | T-JOBS-016 | 整数 `1`、`2`、`3`、`13`、`100` | 调用 `backoff-ms` | 依次为 `1000`、`2000`、`4000`、`3600000`、`3600000`；全部为精确整数 |
| TC-JOBS-007 | S | I2 | T-JOBS-016 | `max-attempts=5` 的任务，连续 5 次 `claim!`+`fail!` | 统计状态 | 前 4 次回 `pending`（`attempts` 依次 `1..4`）；第 5 次后 `dead=1`、`pending=0` |
| TC-JOBS-008 | S | I2 | T-JOBS-016 | `run-at = now + 60000` 的任务，fake clock 停在 `now` | `claim!` 一次，时钟前进 `59999`，再 `claim!`；再前进 `1` | 前两次返回 `#f`；最后一次返回该 id；`running=1` |
| TC-JOBS-009 | I | I2 | T-JOBS-016 | 3 条 `run_at` 分别为 `now+100`、`now`、`now+50` | `claim!` 并检查所取行 | 取到 `run_at=now` 的那条（`ORDER BY run_at LIMIT 1`） |
| TC-JOBS-010 | S | I2 | T-JOBS-016 | `"default"` 与 `"mail"` 队列各 1 条 | `claim! st "w" "default"` 两次 | 首次取 `"default"` 的 id；第二次 `#f`；`mail` 队列任务仍为 `pending=1` |
| TC-JOBS-011 | I | I2 | T-JOBS-001 | `make-worker` 与 3 条 pending 任务 | `worker-start!` → 等待处理 → `worker-stop!` | 状态 `running→stopped`；`done=3`；`pending=0`；stop 后不再认领新任务 |
| TC-JOBS-012 | I | I2 | T-JOBS-001 | `poll-loop` 处理 `kind="ping"` 的处理器 | 处理 3 条任务 | 处理器被调用 `3` 次且顺序与 `run_at` 一致；`done=3` |
| TC-JOBS-013 | I | I2 | T-JOBS-002 | 一条 `locked_until = now - 1` 的 running 任务 | `expire-leases!` 后查询 | 该行 `state="pending"`、`locked_by=NULL`、`locked_until=NULL`；`pending=1` |
| TC-JOBS-014 | S | I2 | T-JOBS-002 | `locked_until = now + 30000` 的 running 任务 | `expire-leases!` 后另一个 worker `claim!` | 租约未过期不重排队；第二 worker 返回 `#f`；`running=1` |
| TC-JOBS-015 | S | I2 | T-JOBS-002 | 1 条 pending 任务，2 个 worker 并发 `claim!` | 同时认领并收集 id | 恰 1 个返回字符串 id、另 1 个 `#f`；`running=1`；无重复认领 |
| TC-JOBS-016 | I | I2 | T-JOBS-003 | 2 条死信任务 | `dead-letter-list` | 返回长度 `2` 的列表；每项含 `id`、`kind="ping"`、`last_error="boom"`、`attempts=5` |
| TC-JOBS-017 | I | I2 | T-JOBS-003 | 上一步的死信 id | `retry-dead` 后查询 | 该行 `state="pending"`、`attempts=0`、`last_error=NULL`；`pending=1`、`dead=1` |
| TC-JOBS-018 | S | I2 | T-JOBS-016 | 不存在的 id `"00000000-0000-0000-0000-000000000000"` | `ack!` 与 `fail!` | 均返回 `#t` 不抛异常；所有状态计数不变（`done=0`、`dead=0`） |
| TC-JOBS-019 | S | I2 | T-JOBS-016 | `max-attempts=0` 的任务 | `claim!` 后 `fail!` 一次 | `dead=1`、`pending=0`、`attempts=1`；不进入无限重试 |
| TC-JOBS-020 | L | I2 | T-JOBS-005 | 1000 条任务、4 个 worker | 全部认领并 ack | `done=1000`；重复认领次数 `0`；`pending=0`；`dead=0` |
| TC-JOBS-021 | I | I7 | T-JOBS-009 | 事务内写活动与 outbox 投递任务 | 提交后查两处 | `ap_activities` 与 `ap_deliveries` 各 `1` 行，id 对应；`jobs` 中恰 `1` 条 `kind="deliver"` |
| TC-JOBS-022 | S | I7 | T-JOBS-009 | 事务内写活动后强制回滚 | 查三处 | `ap_activities` `0` 行；`ap_deliveries` `0` 行；`jobs` `0` 行；无外部可见副作用 |
| TC-JOBS-023 | I | I7 | T-JOBS-009 | 同一目标域的 3 个活动 | outbox worker 按域聚合投递 | 恰 `1` 次 HTTP 请求、`3` 个活动按序在同一 body；3 条任务全为 `done` |
| TC-JOBS-024 | I | I7 | T-JOBS-010 | 目标域返回 `503` | 投递失败后查任务行 | `state="pending"`、`attempts=2`、`run_at = now + 2000`；无消息丢失 |
| TC-JOBS-025 | S | I7 | T-JOBS-012 | 达 `max_attempts` 的投递任务 | `dead-letter-list` → `retry-dead` | 死信列表含该 id 且 `attempts=5`；重试后 `dead=0`、`pending=1`、`attempts=0` |
| TC-JOBS-026 | S | I7 | T-JOBS-009 | 相同 activity id 入队两次 | 两次投递并统计 HTTP 请求数 | 请求数恰 `1`；`ap_activities` 恰 `1` 行（`id` 唯一约束去重）；第二次不产生新任务 |
| TC-JOBS-027 | I | I7 | T-JOBS-010 | 目标域返回 `429` 且 `Retry-After: 60` | 查任务行 `run_at` | `run_at = now + 60000`（毫秒整数 `60000`）；`attempts=1` |
| TC-JOBS-028 | S | I7 | T-JOBS-011 | 目标域返回 `410` 后连续 3 次入队 | 查熔断标记与请求数 | 域被标记熔断；后续投递 `0` 次请求；任务进入 `dead` 且 `last_error="gone"` |
| TC-JOBS-029 | S | I10 | T-FED-015 | 23 条投递任务，`page-size=10` | `page=0`、`page=1`、`page=2`、`page=99` | 行数依次 `10`、`10`、`3`、`0`；越界不抛异常 |
| TC-JOBS-030 | I | I10 | T-FED-015 | 一个域的全部投递任务 | 对账 `ap_deliveries` 与 `jobs` 状态 | `ap_deliveries` 行数恰等于 `jobs` 中 `pending+running+done+dead` 之和；无孤儿任务 |
| TC-JOBS-031 | I | I2 | T-JOBS-004 | 注册 `kind="ping"` 的 handler；另入队 `kind="nope"` | `make-worker` 处理一轮 | `ping` 任务被处理 `1` 次；`nope` 任务转入死信且 `last_error` 含 `"unknown kind"`；worker 不崩溃、后续任务继续处理 |
| TC-JOBS-032 | I | I2 | T-JOBS-006 | 3 条任务，其中 1 条 handler 耗时较长 | `worker-stop!` 在第 2 条处理中触发 | 不再认领第 3 条（`pending` 保持 `1`）；在途 2 条完成 ack 后 worker 才退出；退出后 `running=0`、`done=2`；无任务停在 `running` |
| TC-JOBS-033 | L | I10 | T-JOBS-013 | 队列积压 500 条、租约超时 3 次、死信 7 条 | 查 `/metrics` | `jobs_pending=500`、`jobs_lease_expired_total=3`、`jobs_dead=7` 与实录精确一致；指标名与 HELP/TYPE 行齐全 |
| TC-JOBS-034 | S | I10 | T-JOBS-014 | 两个节点各起 1 个 worker，队列中 200 条任务 | 并发 `claim!` | 每条任务恰被 1 个节点认领（`running` 之和 `200`、重复认领 `0`）；节点 A 被杀后其 `running` 任务在租约超时后被节点 B 接管且只处理一次 |
| TC-JOBS-035 | I | I10 | T-JOBS-015 | 注册 3 个周期任务（间隔 60s/300s/3600s）+ fake clock | 推进时钟并跑一轮调度 | 三个任务各自按间隔触发恰 `1` 次；触发时间与 `last_run + 间隔` 精确相等；未到期的任务 `0` 次；重复注册同一周期任务不产生两次触发 |
| TC-JOBS-036 | E | I7 | T-JOBS-012 | 死信队列中有 3 条任务（含 1 条 AP 投递、1 条 s2s 域队列、1 条普通任务） | `messages admin dead-letter list`；再 `messages admin dead-letter retry <id>` | `list` 退出码 `0` 且输出恰 `3` 行、每行含 id/kind/attempts/last_error；`retry` 退出码 `0` 且该行 `state="pending"`、`attempts=0`；不存在的 id 时退出码非 `0` 且输出含 `"not found"`；命令不修改其它两条死信 |
| TC-JOBS-037 | I | I2 | T-JOBS-007 | 一个业务事务内写 1 条业务行 + 1 条 outbox 行 | 提交 / 回滚两条路径，随后 worker 认领 | 提交后业务表与 outbox 各 `1` 行且 id 对应，worker 认领后 outbox 行 `state="done"`；回滚后两表均 `0` 行且 worker 认领 `0` 次；outbox 行的 `kind` 与 payload 与业务动作一一对应；重复提交同一业务 id 不产生第二条 outbox 行 |

## TEST

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-TEST-001 | U | I1 | T-TEST-016 | `(make-fake-clock 1000)` | `fake-clock-now` → `advance! 250` → `fake-clock-now` | 初始 `1000`；前进后 `1250`；`fake-clock?=#t` |
| TC-TEST-002 | U | I1 | T-TEST-016 | 同上 fake clock | `fake-clock-set! c 5000`；`clock-now`；`real-now-ms`；`clock-now` 作用于真时钟 | 依次得 `5000`、`5000`；`real-now-ms > 0`；真时钟值 `>= fake clock` 量级且为精确整数 |
| TC-TEST-003 | I | I1 | T-TEST-016 | `with-test-db` | 回调内 `db-health`、`store-version`、查 `schema_migrations` | `#t`、`5`、恰 `5` 行；回调结束后连接自动关闭且 `db-health=#f` |
| TC-TEST-004 | U | I1 | T-TEST-002 | `fixture-root` 参数指向 `tests/fixtures` | `fixture-path "stanza-message.xml"`、`fixture-string "stanza-message.xml"` | 路径为 `<root>/stanza-message.xml`；字符串含 `<body>hello bob</body>` 且与文件字节一致 |
| TC-TEST-005 | U | I1 | T-TEST-016 | `(npl test)` 的 `test-begin`/`test-equal`/`test-assert`/`test-end` | 运行一个含 3 个断言的最小用例 | 输出含 `3` 次通过、`0` 次失败；退出码 `0`；`test-end` 名称与 `test-begin` 一致 |
| TC-TEST-006 | I | I1 | T-TEST-001 | 脚本化 `testkit/xmpp-client` 与 `messages serve` 进程 | 连接 → 流头 → PLAIN 认证 → bind → 发收 1 条消息 | 客户端返回 `bound` 状态；`<body>hello bob</body>` 逐字节一致；断言计数 `5` 且全通过 |
| TC-TEST-007 | I | I1 | T-TEST-002 | `tests/fixtures/stream-*.xml` 与 `stanza-message.xml` golden 文件 | 逐字节比对夹具与生成流 | 全部文件字节相同；夹具数为 `3`；无 CRLF 混入；UTF-8 中文夹具解码一致 |
| TC-TEST-008 | S | I1 | T-TEST-002 | 不存在的夹具名 `"nope.xml"` 与越界名 `"../package.meta"` | `fixture-string`/`fixture-path` | 前者抛 `error` 且消息含 `"fixture not found"`；后者返回 `#f` 或抛 `"invalid fixture name"`；绝不读到仓库其它文件 |
| TC-TEST-009 | I | I2 | T-TEST-006 | `make-fake-resolver` 注入 `_xmpp-server._tcp.example.org` 的 SRV 记录 | `resolver-resolve` 取 SRV | 返回 `1` 条记录且 `priority=10`、`weight=20`、`port=5269`、`target="xmpp.example.org"`；不发起真实 UDP |
| TC-TEST-010 | I | I2 | T-TEST-005 | `fake-tls` 会话桩 | 握手后取通道绑定数据 | 握手返回 `#t`；`tls-server-end-point` 为固定 32 字节 bytevector；与 `channel-binding` 结果逐字节相同 |
| TC-TEST-011 | I | I2 | T-TEST-004 | 新增夹具 `stream-open.xml`、`stream-features.xml`、`stanza-message.xml` | 与序列化输出 golden 对比 | 三处输出与夹具逐字节一致；属性顺序确定（不随运行次数变化） |
| TC-TEST-012 | U | I1 | T-TEST-016 | 抛 `(error "boom")` 的表达式 | `test-error` 包裹 | 断言通过；`test-error` 计数 `1`；错误对象类型为 `&error` 等价的运行时错误 |
| TC-TEST-013 | I | I1 | T-TEST-016 | 两个相继的 `with-test-db` 用例，第一个写 1 行 `audit_log` | 第二个用例查该表 | 第二个库 `0` 行（夹具隔离）；两库 `store-version` 均为 `5`（I1 迭代末迁移版本） |
| TC-TEST-014 | I | I2 | T-TEST-007 | fake clock 注入 `jobs` 退避计算 | `backoff-ms 2` 与时钟前进后查 `run_at` | `backoff-ms 2=2000`；`run_at - fake-clock-now = 2000`；无真实等待 |
| TC-TEST-015 | S | I1 | T-TEST-016 | 故意写错的 `test-equal`（期望 `1` 实得 `2`） | 单独跑 `npl test` | 该用例记为 `1` 失败；进程退出码非 `0`；输出含断言名与 `expected`/`got` 两值 |
| TC-TEST-016 | I | I1 | T-TEST-001 | 双开进程内脚本客户端 `alice@localhost`、`bob@localhost` | alice 发 `m1`、bob 发 `m2` | 两端各收到 `1` 条；`id` 分别为 `"m1"`/`"m2"`；`from` 由服务端改写为对方 full JID |
| TC-TEST-017 | U | I1 | T-TEST-002 | 含中文 `"你好，世界"` 的夹具 | `fixture-string` 后按 UTF-8 解码 | 字符串长度与字节数分别为 `5` 与 `15`；解码结果逐字符等于 `"你好，世界"` |
| TC-TEST-018 | U | I1 | T-TEST-016 | bytevector `#u8(1 2 3)` 与 alist `'(("name" . "alice"))` | `test-equal` 比较 | 两个断言均通过；嵌套结构按值比较而非按引用 |
| TC-TEST-019 | I | I4 | T-TEST-014 | `with-test-db` 参数化为 `sqlite3`/`postgresql` | 同套 `db-health`/`store-version`/`accounts` 断言各跑一遍 | 两后端结果均为 `#t`、`17`、`0` 行；夹具切换不改变断言代码 |
| TC-TEST-020 | S | I1 | T-TEST-002 | 夹具根目录设为仓库根，`fixture-path "../package.meta"` | 读取并校验路径 | 抛 `error` 且消息含 `"invalid fixture name"`；不返回 `package.meta` 内容 |
| TC-TEST-021 | E | I1 | T-AUTH-002, T-ROOT-002 | `messages serve` 以**临时文件** DSN 运行中（`${TMPDIR}/messages-e2e-<pid>.db`） | 另起进程连续执行 `admin add-user carol`、`admin add-user carol`（重复）、`admin disable-user alice` | serve 进程内 `account-by-username "carol"` 立即可见且 `status="active"`；重复 add-user 退出码非 `0` 且无第二行；`alice` 变为 `disabled`；全程无 `SQLITE_BUSY`（`busy_timeout=5000` 生效）；`PRAGMA journal_mode` 为 `"wal"`；进程退出后临时文件被删除 |
| TC-TEST-022 | E | I1 | T-TEST-003 | harness 启动 `messages serve`（临时端口 + 临时文件 DSN） | 轮询 `/healthz` 与 TCP 端口；随后 `stop` | 启动等待不超过 `40×0.5s` 且返回成功；`/healthz` 为 `200`；`stop` 后进程退出、端口可再次绑定、临时文件与 transcript 目录按约定保留/清理；`SIGKILL` 场景下 harness 仍能在超时后回收进程并报告失败 |
| TC-TEST-023 | I | I3 | T-TEST-008 | 夹具工厂造 2 个账号 + 各 3 条 roster + 5 条消息 | 两个用例各自调用工厂 | 每个用例的数据完全隔离（第二个用例看不到第一个的账号与消息）；ID 均为 UUID v7 文本；同一工厂调用两次产出不同 ID；工厂失败时不留半成品数据 |
| TC-TEST-024 | L | I4 | T-TEST-012 | 压测客户端 `N=200` 并发 c2s | 建立连接、各发 10 条、收集延迟 | 客户端侧收到 `2000` 条、丢失 `0`；延迟直方图含 p50/p95/p99 三个数值且 `p50 ≤ p95 ≤ p99`；客户端可按固定种子重放同一负载 |

## TELE

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-TELE-001 | U | I1 | T-TELE-012 | `make-metrics` 注册 `connections` gauge、`stanzas` counter | `metric-set! 12`、`metric-inc!` 一次再 `+4` | `metric-get 'connections=12`；`metric-get 'stanzas=5`；`metric-get 'nope 'none='none` |
| TC-TELE-002 | U | I1 | T-TELE-012 | 上一步注册表 | `metrics->alist`、`metrics->prometheus` | alist 精确为 `'((stanzas . 5) (connections . 12))`；Prometheus 文本含 `"connections 12"` 与 `"stanzas 5"`；长度 `> 0` |
| TC-TELE-003 | U | I1 | T-TELE-012 | `make-health` | 空表 → 设 `db #t`、`tls #f "cert expired"` → 恢复 `tls #t "renewed"` | 空表 `health-ok?=#t`；失败时 `#f` 且 `health-failures='(tls)`；恢复后 `#t`；`cdr (health-get h 'tls)='(#t "renewed")` |
| TC-TELE-004 | U | I2 | T-TELE-002 | `make-logger "info"` 与 `log!` 的一条结构化日志 | 解析输出为 JSON | 输出为单行 JSON 且字段 `level="info"`、`msg` 非空、`ts` 为 13 位毫秒整数；`logger-level="info"` |
| TC-TELE-005 | S | I2 | T-TELE-002 | `info` 级别 logger，发 `debug`/`info`/`error` 各 1 条 | 统计输出行数 | 输出恰 `2` 行（`debug` 被过滤）；两行 `level` 分别为 `"info"`、`"error"` |
| TC-TELE-006 | S | I2 | T-TELE-002 | 消息正文 `"s3cret body"` 与口令 `"s3cret"` | 触发登录与消息路由后扫描全部日志 | 日志中命中 `"s3cret"` 与 `"s3cret body"` 的次数均为 `0`；token 仅出现哈希串 |
| TC-TELE-007 | I | I2 | T-TELE-004 | `with-correlation-id "cid-123"` 包裹的一次请求 | 读取内层日志字段与跨 hook 传递值 | 内层每条日志 `correlation_id="cid-123"`；外层结束后恢复为 `#f` |
| TC-TELE-008 | I | I2 | T-TELE-003 | `audit-record!` 写 3 条动作 | `audit-query` 查询 | 返回 `3` 行；`action` 与写入顺序一致；`metadata` 为 TEXT JSON 且回读一致 |
| TC-TELE-009 | S | I2 | T-TELE-003 | 原始 token `"tok-abc"` | 写入审计后查 `audit_log` | 表中不含 `"tok-abc"` 明文；`token_hash` 列为 64 位小写 hex；仅存哈希 |
| TC-TELE-010 | E | I1 | T-TELE-012 | `messages serve` 的 `/metrics` | 先取基线，再发 3 个 HTTP 请求后重取 | `http_requests_total` 从 `0` 变为 `3`（精确整数）；`# TYPE http_requests_total counter` 出现在文本中 |
| TC-TELE-011 | I | I1 | T-TELE-012 | `health->alist` 与 `/healthz` 响应 | 设置 `db #t`、`tls #f` 后比较 | `health->alist` 恰 2 项；`/healthz` body 为 `"{""status"":""degraded""}\n"`；状态仍 `200` |
| TC-TELE-012 | S | I1 | T-TELE-012 | 对同名 `connections` 重复 `metric-register!` | 再注册并读值 | 抛 `error` 且消息含 `"metric already registered"`；原值仍为 `12` |
| TC-TELE-013 | U | I1 | T-TELE-012 | 未注册名 `stanzas` 与已注册 gauge 的 `metric-inc!` | 调用并取值 | `stanzas=5`（未注册也可自增，默认 `0` 起）；gauge `connections` 值仍 `12`，不被 `inc!` 影响 |
| TC-TELE-014 | I | I1 | T-TELE-012 | 含 counter 与 gauge 的注册表 | `metrics->prometheus` 全文逐行检查 | 含 `# HELP` 与 `# TYPE` 行各 `2` 条；`counter` 类型为 `counter`、`gauge` 类型为 `gauge` |
| TC-TELE-015 | U | I1 | T-TELE-012 | gauge `connections=12` | `metric-set! 7` 后 `metric-get` | 返回 `7`（覆盖而非累加）；`metrics->alist` 中该项为 `(connections . 7)` |
| TC-TELE-016 | S | I1 | T-TELE-012 | 指标名含换行与双引号 `"bad\nname"` | `metric-register!` | 返回 `#f` 或抛 `error` `"invalid metric name"`；Prometheus 文本中不产生伪造的新行 |
| TC-TELE-017 | S | I2 | T-TELE-003 | 25 条审计记录，`page-size=10` | `page=0/1/2/99` | 行数依次 `10`、`10`、`5`、`0`；越界不抛异常 |
| TC-TELE-018 | I | I2 | T-TELE-002 | 同一事件重复打 10 次日志 | 与 golden 夹具比对 | 除 `ts` 外字段顺序与取值逐次一致；字段名顺序固定为 `(ts level msg)` |
| TC-TELE-019 | U | I1 | T-TELE-012 | 空健康表 | `health-get h 'nope` | 返回 `#f`；`health-failures='()`；`health-ok?=#t` |
| TC-TELE-020 | I | I1 | T-TELE-012 | `health-set!` 把唯一失败项恢复 | 读 `health-failures`、`health->alist` | `health-failures='()`；`health-ok?=#t`；alist 中该项 detail 为 `"renewed"` |
| TC-TELE-021 | L | I10 | T-PERF-006 | 24 小时长稳运行，每 60 秒采一次指标 | 统计注册指标数与内存 | 指标条目数恒定（不随时间增长）；内存增长率 `0`（无泄漏）；采样点恰 `1440` 个 |
| TC-TELE-022 | I | I10 | T-ROOT-013 | 双节点转发的一次请求 | 读两端日志的 `correlation_id` | 两端取值相同且非空；`node` 字段分别为两节点 id |
| TC-TELE-023 | S | I2 | T-TELE-003 | 已有审计行 | 尝试 UPDATE/DELETE | 两次操作均抛 `error` `"audit log is append-only"`；行数不变 |
| TC-TELE-024 | I | I10 | T-TELE-010 | 3 个实例各 `http_requests_total=10/20/30` | 汇总查询 | 精确返回 `60`；无重复计数 |
| TC-TELE-025 | E | I2 | T-ROOT-009 | 全部组件健康、`doctor` | 运行 `npl run messages doctor` | 每项输出以 `"  [OK]   "` 开头，`0` 个 `"  [FAIL] "`；末行精确为 `"doctor: 全部通过"`；退出码 `0` |
| TC-TELE-026 | E | I1 | T-TELE-001 | 1 个 c2s 连接建立并收发 3 条 stanza | 取 `/metrics` 基线后再取一次 | 文本含 `xmpp_connections 1` 与 `xmpp_stanzas_total 3`（精确整数）；两条指标各有 `# HELP` 与 `# TYPE` 行；连接关闭后 `xmpp_connections` 回到 `0` |
| TC-TELE-027 | I | I3 | T-TELE-006 | 单连接 1 秒内发 200 条 stanza，其中 5 条为错误 stanza | 查速率与错误指标 | 每连接速率指标与实测一致；错误 stanza 计数恰 `5`；限流命中计数在超阈值后精确递增；指标不随连接数增长而重复注册 |
| TC-TELE-028 | I | I7 | T-TELE-007 | 投递队列积压 120 条、重试 8 次、死信 2 条 | 查队列指标 | `ap_deliveries_depth=120`、`ap_deliveries_retry_total=8`、`ap_deliveries_dead=2` 与实录精确一致；队列排空后深度回到 `0` 而非负数 |
| TC-TELE-029 | I | I10 | T-TELE-008 | 触发死信、证书 7 天内到期、租约超时三类事件 | 观察告警 hook | 三类事件各触发 `1` 次且负载含事件名与关联 ID；同一事件在去重窗口内重复触发不重复告警；hook 抛错不影响主流程 |
| TC-TELE-030 | S | I10 | T-TELE-009 | 全级别（debug/info/warn/error）日志 + 消息正文、口令、token、私钥四类敏感串 | 全文搜索所有级别输出 | 四类敏感串命中次数均为 `0`；日志仍含 JID、stanza id、类型与计数；脱敏规则对截断/编码后的敏感串同样生效 |
| TC-TELE-031 | E | I10 | T-TELE-010 | `deploy/grafana-dashboard.json` | 校验 JSON 与指标名 | JSON 可解析；其中引用的每个指标名都在 `/metrics` 输出中存在；`docs/ops.md` 含对应面板说明；缺指标时校验脚本非 `0` 退出 |
| TC-TELE-032 | E | I2 | T-TELE-005 | DB 可用 / TLS 证书有效 / worker 运行 / 迁移版本落后 4 种组合 | 取 `/healthz` 与 `/readyz` | `/healthz` 汇总三项且失败时 body 为 `{"status":"degraded"}`（状态仍 `200`）；`/readyz` 在迁移版本落后或监听器未就绪时返回 `503` 且 body 含原因；全部就绪时 `200` `ready` |

## DNS

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-DNS-001 | U | I2 | T-DNS-001 | `encode-query "example.org" type-a 4660` | 读 header 前 4 字节与 question 段 | `bytevector-u16-ref q 0 'big=4660`；flags `=#x0100`；QDCOUNT=`1`；QTYPE=`1`、QCLASS=`1` |
| TC-DNS-002 | U | I2 | T-DNS-001 | 合成响应中偏移 `12` 的域名与指针 `#xC00C` | `parse-name bv <answer-name-offset>` → `(values name next)` | `name="example.org"`；`next` 恰为该指针后第 `2` 字节偏移；不无限递归 |
| TC-DNS-003 | U | I2 | T-DNS-001 | `make-response` 合成的 ANCOUNT=1 响应 | `decode-response` → `(values id flags answers)` | `id=4660`；`answers` 长度 `1`；该 answer `type=type-a=1`、`ttl=60`；`a-rdata->string` 为 `"1.2.3.4"` |
| TC-DNS-004 | U | I2 | T-DNS-001 | `#u8(10 0 0 1)` 与 16 字节 IPv6 bytevector | `ip4->string`、`ip6->string` | 前者 `"10.0.0.1"`；后者为压缩书写的 IPv6 文本且不含连续 3 个以上全零组未省略形式 |
| TC-DNS-005 | U | I2 | T-DNS-001 | `#u8(5 ...hello... 5 ...world...)` | `txt-rdata->strings` | 精确返回 `'("hello" "world")`；长度 `2` |
| TC-DNS-006 | U | I2 | T-DNS-001 | SRV rdata `priority=10`、`weight=20`、`port=5269`、`target=xmpp.example.org` | `srv-rdata->record` | 返回记录中 `priority=10`、`weight=20`、`port=5269`、`target="xmpp.example.org"`；类型码 `33` |
| TC-DNS-007 | I | I2 | T-DNS-002 | `make-resolver '((servers '("127.0.0.1")) (timeout 10))` | 缓存查/写/按类型查/清空 | 初次 `#f`；`cache-put!` 后 `cache-get "example.org" 1='(fake)`；类型 `28` 仍 `#f`；`cache-clear!` 后 `#f` |
| TC-DNS-008 | U | I2 | T-DNS-004 | 无 `/etc/resolv.conf` 可用项的环境 | `default-servers` | 返回非空列表且 `pair?=#t`；回退项精确为 `"8.8.8.8"` |
| TC-DNS-009 | I | I5 | T-DNS-005 | 3 条 SRV：`(10,20,5269)`、`(5,60,5222)`、`(5,20,5269)` | `resolve-srv` 排序 | 返回顺序恰为优先级 `5` 的两条在前、`10` 在后；同优先级按权重 `60` 优先于 `20`；端口 `5222` 为首选 |
| TC-DNS-010 | S | I5 | T-DNS-007 | 域名无 SRV 记录（NXDOMAIN/空 answer） | `resolve-srv` 回退 | 返回 `1` 条回退记录，`port=5269`、`target=<原域>`；不抛异常 |
| TC-DNS-011 | I | I5 | T-DNS-006 | `ttl=60` 的缓存项 + fake clock | 前进 `59000`、`60000` 后各查一次 | `59000` 时命中（返回缓存记录）；`60000` 时返回 `#f` 并触发重新查询 |
| TC-DNS-012 | S | I2 | T-DNS-001 | 压缩指针自引用（指向自身形成环） | `parse-name` | 抛 `error` 且消息含 `"compression loop"`；调用栈不无限增长 |
| TC-DNS-013 | S | I2 | T-DNS-001 | 声明长度大于实际字节数的截断报文 | `decode-response` | 抛 `error` 且消息含 `"truncated"`；不返回部分 answers |
| TC-DNS-014 | S | I2 | T-DNS-001 | 域名总长 `256` 字节、单个 label `> 63` 字节 | `encode-query` | 两次均抛 `error` 且消息含 `"name too long"`；不产生 bytevector |
| TC-DNS-015 | I | I2 | T-DNS-001 | AAAA 响应（rdlen 16） | `decode-response` + `aaaa-rdata->string` | `answers` 长度 `1`、`type=28`；输出为合法 IPv6 文本且 `length > 0` |
| TC-DNS-016 | I | I2 | T-DNS-001 | 含 CNAME、TXT、NS 共 3 条 answer 的报文 | `decode-response` 并逐条解析 rdata | `answers` 长度 `3`；类型序列 `(5 16 2)`；TXT 字符串列表非空 |
| TC-DNS-017 | S | I2 | T-DNS-003 | `timeout=10` 且服务器不响应 | `query-once` | 在 `10` 毫秒量级超时并返回 `#f`（或抛 `"timeout"`）；无挂起线程 |
| TC-DNS-018 | S | I2 | T-DNS-003 | 响应 `id` 与查询 `id` 不匹配 | `query-once` 后查缓存 | 抛 `error` 且消息含 `"id mismatch"`；缓存中不写入任何项 |
| TC-DNS-019 | I | I5 | T-DNS-006 | `s2s/resolver` 使用 `fake-dns` 的 SRV 记录 | `resolve-srv` 后建立连接池 | 首选 `target` 与端口与 fake 记录一致；缓存命中次数 `1`；无真实网络调用 |
| TC-DNS-020 | L | I5 | T-DNS-006 | 首次解析后 1000 次重复解析 | 统计缓存命中与 UDP 查询次数 | 命中 `≥ 999` 次；UDP 查询次数 `≤ 1`；结果恒定 |
| TC-DNS-021 | X | I5 | T-DNS-008 | 真实网络（CI 默认跳过，`MESSAGES_DNS_LIVE=1` 才执行） | 解析 `_xmpp-server._tcp.jabber.org` 与一个已知 A 记录 | 返回非空 SRV 列表且每条含 `priority`/`weight`/`port`/`target`；A 记录解析为合法 IPv4 文本；网络不可用时用例标记为 `skip` 而非失败 |
| TC-DNS-022 | I | I6 | T-DNS-009 | 待抓取 URL `https://example.org/a`（解析到公网 IP） | 先解析、校验私网判定、再绑定该 IP 发起连接 | 实际连接的 IP 恰为解析结果（不二次解析）；把 hosts 改为私网后同一 URL 被拒绝且 `0` 次出站连接；解析结果为 IPv6 时同样绑定 |
| TC-DNS-023 | S | I6 | T-DNS-010 | 第一跳 `302` 跳到 `http://10.0.0.1/`，第二跳再跳到公网 | 逐跳抓取 | 第一跳的私网目标被拒绝且不再发起第二跳；每跳都重新做私网判定（不沿用首跳结论）；跳数超过上限（`3`）时终止并记录 |

## WEB

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-WEB-001 | U | I6 | T-WEB-001 | `make-router` 注册 `GET /users/{name}`、`POST /users/{name}` | `router-match` 取 `GET /users/alice` 与 `POST /users/bob` | handler 分别为 `'get-user`、`'post-user`；GET 的 params 精确为 `'(("name" . "alice"))` |
| TC-WEB-002 | U | I6 | T-WEB-001 | 上一步路由表 | `router-match r "DELETE" "/users/alice"`；`router-routes` | handler 返回 `#f`；`router-routes` 长度 `2` |
| TC-WEB-003 | U | I6 | T-WEB-002 | `wrap-middleware ok '()` | 调用包装后处理器 | `http-response-status=200`、body `"ok"`；与未包装结果完全一致 |
| TC-WEB-004 | S | I6 | T-WEB-002 | `body-limit 4`，请求体 `"12345"` 与 `"1234"` | 两次调用 | 前者 `413` 且 body `"Payload Too Large"`；后者 `200` |
| TC-WEB-005 | S | I6 | T-WEB-002 | `rate-limit 1 (lambda (req) "ip")` | 同一 key 连续两次请求 | 首次 `200`；第二次 `429` 且 body `"Too Many Requests"` |
| TC-WEB-006 | U | I6 | T-WEB-002 | `security-headers` 包装的 200 响应 | 读取 3 个响应头 | `X-Content-Type-Options="nosniff"`；`X-Frame-Options="DENY"`；`Content-Security-Policy="default-src 'self'"`；状态码仍 `200` |
| TC-WEB-007 | S | I6 | T-WEB-003 | `"https://example.org/a"`、`"http://example.org:8080/a"` | `safe-url?` | 两次均为 `#t` |
| TC-WEB-008 | S | I6 | T-WEB-003 | `"http://localhost/a"`、`"http://127.0.0.1/a"`、`"http://192.168.1.1/a"`、`"http://10.1.2.3/a"` | `safe-url?` | 4 次均为 `#f`；`private-host?` 对 4 个 host 均为 `#t` |
| TC-WEB-009 | S | I6 | T-WEB-003 | `"http://u:p@example.org/a"`、`"ftp://example.org/a"`、`"http://169.254.169.254/"` | `safe-url?` | 3 次均为 `#f`（userinfo、非 http/https、链路本地地址） |
| TC-WEB-010 | U | I6 | T-WEB-003 | `"10.1.2.3"`、`"8.8.8.8"`、`"172.20.1.1"`、`"172.32.1.1"` | `private-host?` | 依次为 `#t`、`#f`、`#t`、`#f`（172.16..31 为私网） |
| TC-WEB-011 | U | I6 | T-WEB-004 | `"event: message\ndata: hello\n\ndata: world\n\n"` 与 `": keepalive\n\n"` | `parse-sse-events` | 前者 `2` 个事件，首事件 `car='(event . "message")`、`cadr='(data . "hello")`，次事件 `car='(data . "world")`；注释输入返回 `'()` |
| TC-WEB-012 | S | I6 | T-WEB-014 | 返回 `302` 到 `http://127.0.0.1/` 的公网 URL | `safe-fetch` | 不自动跟随重定向；返回 `302` 或抛 `"redirect not allowed"`；绝不请求私网地址 |
| TC-WEB-013 | U | I6 | T-WEB-003 | 响应体 `"{""a"":1}"` 的 bytevector | `fetch-json` | 返回 alist 且 `a=1`（精确整数）；非 inexact 浮点 |
| TC-WEB-014 | I | I6 | T-WEB-005 | `start-server "127.0.0.1" 8080` | 启动、探测端口、`stop-server` | 启动返回 `#t`；`GET /` 为 `200`；停止后连接被拒绝且端口可再次绑定 |
| TC-WEB-015 | E | I6 | T-WEB-005 | `make-app` 挂载原 4 个端点 | 发 `GET /`、`/healthz`、`/readyz`、`/metrics` | 状态均为 `200`；body 分别为 `"npl-messages P0\n"`、`"{""status"":""ok""}\n"`、`"ready\n"`、含 `http_requests_total` 的文本 |
| TC-WEB-016 | S | I6 | T-WEB-007 | `"<p>ok</p><script>alert(1)</script>"` | `sanitize-html` | 输出为 `"<p>ok</p>"`；不含 `<script`、不含 `onerror=` |
| TC-WEB-017 | S | I6 | T-WEB-006 | multipart 中一个 `2` MiB 的 part（上限 `1` MiB） | `parse-multipart` | 抛 `error` 且消息含 `"part too large"`；不分配完整副本 |
| TC-WEB-018 | I | I6 | T-WEB-006 | 两个 part：`text/plain` 的 `"hi"` 与 `image/png` 的 4 字节 | `parse-multipart` + `validate-part` | 返回 `2` 个 part 且顺序不变；`validate-part` 对两者均 `#t`；字节内容逐字节一致 |
| TC-WEB-019 | I | I6 | T-WEB-005 | HTTPS 服务与自签证书 | `openssl s_client` 握手 | 握手成功、退出码 `0`；协商 TLS 版本 `≥ 1.2`；`ALPN` 为 `http/1.1` |
| TC-WEB-020 | E | I6 | T-WEB-008 | 静态文件 `/static/app.css` | `GET` 并读响应头 | 状态 `200`；`Content-Type="text/css"`；3 个安全头全部存在 |
| TC-WEB-021 | S | I6 | T-WEB-002 | `65537` 字节请求体（stanza/HTTP 上限 `64` KiB） | 发请求 | 状态 `413`；`http_requests_total` 仍递增 `1`；连接不被重置 |
| TC-WEB-022 | S | I6 | T-WEB-005 | 每 `10` 秒发 1 字节的慢速请求 | 等待服务超时 | 状态 `408` 或连接被关闭；超时阈值 `≤ 30` 秒；线程数回落 |
| TC-WEB-023 | I | I6 | T-WEB-001 | `http-request-uri "/users/alice?x=1&y=2"` | `request-path` | 精确返回 `"/users/alice"`；query 不参与路由匹配 |
| TC-WEB-024 | I | I6 | T-WEB-005 | `make-app` 下 `/healthz` 与 `/metrics` | 各发 1 次 | 状态均 `200`；`/healthz` body 恰 `"{""status"":""ok""}\n"`；`/metrics` 含 `http_requests_total 2` |
| TC-WEB-025 | S | I6 | T-WEB-003 | `"http://169.254.169.254/latest/meta-data/"` | `safe-fetch` | 抛 `error` 且消息精确含 `"safe-fetch: unsafe URL"`；发起 HTTP 请求数 `0` |
| TC-WEB-026 | U | I9 | T-WEB-017 | `Upgrade: websocket` 请求与合法 `Sec-WebSocket-Key` | `ws-upgrade` | 返回 `101`；`Upgrade="websocket"`；`Sec-WebSocket-Accept` 与 RFC 6455 计算值一致 |
| TC-WEB-027 | U | I9 | T-WEB-017 | 文本帧 `"hi"` + 4 字节掩码 | `ws-frame->bytes` 与反向解析 | bytevector 首字节 `#x81`；长度字节为 `#x82`；掩码与载荷逆变换后还原 `"hi"` |
| TC-WEB-028 | I | I9 | T-WEB-017 | 浏览器 WS 客户端 | 登录 → 收发 1 条消息 | 登录返回 `#t`；`<body>hello bob</body>` 逐字节一致；WS 帧序列恰 `2` 个 |
| TC-WEB-029 | I | I9 | T-WEB-018 | `issue-slot` 返回的一次性 URL | 首次 PUT 上传 | 状态 `200` 或 `201`；blob 文件恰 `1` 个；`uploads` 该槽位 `status="used"` |
| TC-WEB-030 | S | I9 | T-WEB-018 | `ttl=1000` 的槽位，fake clock 前进 `1001` | 再次 PUT | 状态 `404`；body 含 `"expired"`；无 blob 文件落盘 |
| TC-WEB-031 | S | I9 | T-WEB-022 | 用户配额 `1` MiB，上传 `2` MiB | `validate-upload` | 返回 `#f` 或抛 `"quota exceeded"`；写入字节数 `0` |
| TC-WEB-032 | I | I9 | T-WEB-019 | 上传内容 `"hello"` | `blob-put` 落地并回读 | 返回 64 位 hex 哈希；`blob-get` 字节与 `"hello"` 一致；分桶目录为 2 级前缀 |
| TC-WEB-033 | S | I9 | T-WEB-018 | `Content-Type: application/x-sh` 的上传 | `validate-upload` | 返回 `#f`；消息含 `"type not allowed"`；无落盘文件 |
| TC-WEB-034 | U | I6 | T-WEB-007 | `"<b>bold</b><script>x</script>"` | `sanitize-html` | 输出 `"<b>bold</b>"`；保留 `<b>` 与闭合标签；`0` 个脚本节点 |
| TC-WEB-035 | I | I9 | T-CONN-012 | 同一账号经 WS 与 TCP 各登录一次 | 比较会话状态与队列 | 两端状态均为 `bound`；`sessions-for-bare` 恰 `2` 项；出站队列计数一致 |
| TC-WEB-036 | I | I6 | T-WEB-004 | SSE 端点推送 3 个事件 | 读取流 | `parse-sse-events` 得 `3` 个事件；`data` 依次为 `"a"`、`"b"`、`"c"`；注释行被忽略 |
| TC-WEB-037 | S | I9 | T-WEB-023 | 非法 opcode `0x3` 的 WS 帧 | 发送并观察 | 连接以关闭码 `1002` 关闭；无处理器被调用 |
| TC-WEB-038 | I | I6 | T-WEB-006 | 3 个 part 的 multipart 请求 | `parse-multipart` 重复 3 次 | 每次均返回 `3` 个 part 且顺序、名称、字节完全一致 |
| TC-WEB-039 | S | I9 | T-WEB-018 | 文件名 `"../../etc/passwd"` | `validate-upload` | 返回 `#f` 且消息含 `"invalid filename"`；写入路径始终在 `<data-dir>/blobs/` 下 |
| TC-WEB-040 | L | I9 | T-WEB-021 | 100 个并发 WS 连接各发 10 条消息 | 统计收发 | 收到 `1000` 条；丢失 `0` 条；无连接异常断开 |
| TC-WEB-041 | I | I9 | T-XEP-030 | `urn:xmpp:push:0` 预留配置 | 读取 feature 列表 | 返回 `1` 个 feature 且 NS 为 `urn:xmpp:push:0`；不改变已有 feature 顺序 |
| TC-WEB-042 | I | I6 | T-WEB-005 | XEP-0368 `/.well-known/xmpp-altconn` 端点 | 发 `GET /.well-known/xmpp-altconn` 类请求 | 状态 `200` 且 body 为 JSON；含 `host`、`port` 两个键 |
| TC-WEB-043 | E | I9 | T-WEB-018 | 上传后返回的槽位 URL | 发 `GET` 并比对 | 状态 `200`；`Content-Length=5`；body 逐字节为 `"hello"` |
| TC-WEB-044 | S | I9 | T-WEB-018 | 同一 slot 第二次 PUT | 再上传 | 状态 `404`（与 TC-E2E-083、TC-XEP-045、TC-S-051 一致）；body 含 `"slot used"`；blob 文件仍 `1` 个 |
| TC-WEB-045 | E | I9 | T-E2E-009 | `scripts/ws-upload-demo.sh` | 跑完整演示 | 退出码 `0`；输出含 `"ws-upload demo passed"`；3 个安全头在每个响应中存在 |
| TC-WEB-046 | S | I6 | T-WEB-009 | 配置 `trusted-proxies=("127.0.0.1")`；请求分别来自可信代理与不可信来源，各带 `X-Forwarded-For`/`X-Forwarded-Proto` | 取服务端认定的客户端地址与 scheme | 来自可信代理时采用 `X-Forwarded-*` 的最右可信跳；来自不可信来源时一律以连接地址为准且忽略头部；伪造 `X-Forwarded-For: 127.0.0.1` 不会让请求被当作内网请求 |
| TC-WEB-047 | I | I6 | T-WEB-010 | 对端以 chunked 方式分 5 块返回 `1` MiB 响应 | 流式回调读取 | 5 次回调的字节拼接与整体响应逐字节相同；总大小超过上限（`512` KiB）时在上限处终止且已读字节数精确等于上限；超时（`10s`）时终止并返回明确错误 |
| TC-WEB-048 | I | I6 | T-WEB-011 | 入站请求带 `X-Correlation-Id: cid-1` / 不带该头 | 处理请求并读取日志与下游 hook 参数 | 带则透传 `cid-1`；不带则生成新的 UUID v7 文本；请求内所有日志与 hook 参数的 `correlation_id` 一致；响应头回写同一值 |
| TC-WEB-049 | I | I6 | T-WEB-012 | 分别构造 404/405/413/429/500 五种响应 | 检查响应结构 | 五种响应体均为统一 JSON 结构（含 `error`/`message`/`correlation_id` 三个键）；`429` 与 `503` 含 `Retry-After` 头且为整数秒；`405` 含 `Allow` 头；错误体不含堆栈与内部路径 |
| TC-WEB-050 | S | I7 | T-WEB-015 | 4 个文件：真 PNG、扩展名 `.png` 的 JPEG、扩展名 `.jpg` 的 PNG、无扩展名二进制 | 魔数校验 | 真 PNG 与"扩展名与魔数不一致"的文件按白名单判定：魔数不符者拒绝；`Content-Type` 与魔数不一致时以魔数为准；未在白名单的魔数一律拒绝；拒绝时 `0` 字节落盘 |
| TC-WEB-051 | I | I7 | T-WEB-016 | 远端媒体 URL（同域 2 次请求 + 失效后回源） | 走 `/media/{id}` 代理 | 首次回源 `1` 次并落缓存；第二次命中缓存且回源计数仍 `1`；缓存失效后回源 `1` 次且 `fetched_at` 更新；超过大小上限的媒体被拒绝且不落缓存 |
| TC-WEB-052 | S | I9 | T-WEB-020 | 管理 API：来自白名单 Origin / 非白名单 Origin / 无 Origin；带与不带 CSRF token | 发 POST 请求 | 白名单 Origin 且带有效 token 时 `200`；非白名单 Origin 返回 `403` 且响应无 `Access-Control-Allow-Origin`；缺 token 或 token 错误返回 `403`；token 一次性（重放返回 `403`） |
| TC-WEB-053 | I | I6 | T-WEB-013 | 同一 URL 分别带 `Accept: application/activity+json`、`text/html`、`*/*` | 发请求 | 前者返回 `application/activity+json`；次者返回 `text/html`；`*/*` 按默认（JSON）；`Content-Type` 与 `Vary: Accept` 头正确；`406` 在不支持的类型上返回 |

## PG

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-PG-001 | U | I4 | T-PG-012 | 未安装 libpq 的构建环境 | `postgresql-available?` | 精确返回 `#f`；不抛异常 |
| TC-PG-002 | I | I4 | T-PG-006 | 已安装 libpq 的环境 | `postgresql-available?` + `register-postgresql-driver!` | 前者 `#t`；注册返回 `#t`；`app.sld` 中 `open-storage 'postgresql` 可调用 |
| TC-PG-003 | S | I4 | T-PG-012 | 桩模式下调用任一 DBI 操作 | `dbi-open 'postgresql` | 抛 `error` 且消息精确含 `"未接入 libpq"`；不返回连接句柄 |
| TC-PG-004 | U | I4 | T-PG-001 | `CMakeLists.txt` 的 `find_package(PostgreSQL QUIET)` | 无 libpq 时构建 | 构建退出码 `0`；产出桩库；`npl build --lib` 仍通过 |
| TC-PG-005 | I | I4 | T-PG-002 | 有效 DSN | `npl_pg_open` → `npl_pg_close` | open 返回非 `0` 句柄；close 返回 `0`；再次 close 返回错误而不崩溃 |
| TC-PG-006 | I | I4 | T-PG-002 | `npl_pg_exec` 执行 `INSERT` 与 `SELECT` | 读取返回行数 | `INSERT` 影响行数 `1`；`SELECT` 返回 `1` 行且列值一致 |
| TC-PG-007 | I | I4 | T-PG-003 | `npl_pg_prepare`/`bind`/`step`/`colnames` | 预编译带 `$1` 的查询并分步读取 | `colnames` 精确为 `("id")`；`step` 第一次返回行、第二次返回完成标记；绑定值生效 |
| TC-PG-008 | U | I4 | T-PG-004 | 一次 `INSERT` | `npl_pg_changes`、`npl_pg_lastid` | `changes=1`；`lastid` 为精确整数且 `> 0` |
| TC-PG-009 | S | I4 | T-PG-005 | SQLSTATE `40001` 的 `dbi-error` | `dbi-driver-set-error-info!` 后读分类 | `dbi-error-sqlstate="40001"`；`dbi-error-transient?=#t`；`with-retry` 判定为可重试 |
| TC-PG-010 | S | I4 | T-PG-005 | SQLSTATE `23505` 的 `dbi-error` | 同上 | `sqlstate="23505"`；`dbi-error-constraint=#t`；`transient?=#f`；`retryable?=#f` |
| TC-PG-011 | S | I4 | T-PG-005 | SQLSTATE `08006`、`42P01` | 结构化错误映射 | 前者 `transient?=#t`、`constraint=#f`；后者 `transient?=#f`、`constraint=#f` |
| TC-PG-012 | I | I4 | T-PG-011 | `pkgs/dbi-postgresql/tests/postgres.scm` 双后端契约 | 同套断言在 SQLite 与 PG 各跑一遍 | 两遍均 `0` 失败；`migrate!` 返回值一致、`store-version` 一致 |
| TC-PG-013 | I | I4 | T-PG-003 | `"SELECT $1::text"` 与绑定参数 `"alice"` | 执行并读列 | 返回 `1` 行且值精确为 `"alice"`；`$1` 未被方言层二次改写 |
| TC-PG-014 | I | I4 | T-PG-007 | `dbi-with-transaction` 提交与回滚 | 各写 1 行 | 提交分支 `1` 行；回滚分支 `0` 行；`npl_pg_changes` 与结果一致 |
| TC-PG-015 | S | I4 | T-PG-009 | 无效 DSN（`host` 不存在） | `dbi-open` | 抛 `dbi-error`；`dbi-error-sqlstate` 非空字符串；`transient?=#t` |
| TC-PG-016 | U | I4 | T-PG-005 | 3 个合成错误对象 | `dbi-error-sqlstate`/`dbi-error-constraint`/`dbi-error-transient?` | 依次得 `("40001" #f #t)`、`("23505" #t #f)`、`("42P01" #f #f)` |
| TC-PG-017 | S | I4 | T-PG-003 | 预编译 `$1,$2` 但只绑定 1 个参数 | `npl_pg_bind` | 抛 `error` 且消息含 `"parameter count mismatch"`；不执行 SQL |
| TC-PG-018 | I | I4 | T-PG-011 | `1` MiB JSON 文本写入 TEXT 列 | 写入后读回 | 长度 `1048576` 字节且逐字节一致；无截断或编码转换 |
| TC-PG-019 | L | I4 | T-STOR-021 | 100 并发 PG 查询 | 统计成功与错误 | 成功 `100` 次；错误 `0` 次；活跃连接数不超过池上限 |
| TC-PG-020 | I | I4 | T-PG-006 | `open-storage 'postgresql <dsn>` | 读 `storage-dialect` 并 `migrate!` | `storage-dialect=dialect-postgresql`；`placeholder="$"`；`migrate!` 返回 `17`；`db-health=#t` |
| TC-PG-021 | I | I10 | T-PG-008 | 两个连接：A `LISTEN messages_events`，B `NOTIFY messages_events '<payload>'` | B 发通知后 A 轮询 | A 恰收到 `1` 条通知且 payload 逐字节相同；B 连续发 3 条时 A 收到 `3` 条且顺序一致；A 断开后不再收到；未 `LISTEN` 的连接收到 `0` 条 |
| TC-PG-022 | I | I4 | T-PG-010 | 同一条 SQL（字面量不同空白）执行 2 次 + 另一条 SQL 执行 1 次 | 统计 prepared 语句创建次数 | 两条等价 SQL 只创建 `1` 个 prepared 语句（键为规范化后的 SQL）；另一条 SQL 再创建 `1` 个；表结构变更后缓存失效并重新 prepare；缓存上限（`64`）超限时按 LRU 淘汰 |

## SCHEMA

> 编号规则：`TC-SCHEMA-NNN` 对应迁移版本 `NNN+4`（`001..052` ↔ `0005..0056`），`053..056` 为迁移工具与演练。
> **隔离前置（必须）**：每条 `TC-SCHEMA-NNN` 在**只注册到版本 `NNN+4` 的隔离库**上执行（用 `migrations-up-to` 截断 `migration-list`，或临时 `migration-data`），因此断言的 `migrate!` 返回值 / 版本表行数 / `store-version` 是**该迁移自身的版本号**，而不是全量版本；否则同一迭代内的多条 `TC-SCHEMA-*` 会互相矛盾。
> **迭代末全量版本**（由 `TC-STOR-001`/`TC-PG-020`/`TC-E2E-016`/`TC-CI-017` 等全量用例断言）：I1=5、I2=9、I3=17、I4=17、I5=19、I6=26、I7=36、I8=47、I9=52、I10=56。
> 每行同时断言表/列存在、重复迁移幂等、版本登记；**I3 及更早只断言 SQLite**（PostgreSQL 驱动 I4 才落地），I4 起同一断言在双后端复跑。

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-SCHEMA-001 | I | I1 | T-SCHEMA-001 | `0005_account_credentials.sql`，SQLite 内存库 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `account_credentials` 存在且列含 `id, account_id, argon2_hash, created_at`；二次 `migrate!` 返回 `5`；版本表恰 `5` 行且 `version=5` 行 `name="account_credentials"`；`store-version=5`；SQL 为可移植子集 |
| TC-SCHEMA-002 | I | I2 | T-SCHEMA-002 | `0006_scram_credentials.sql`，SQLite 内存库 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `scram_credentials` 存在且列含 `account_id, mechanism, salt, iterations, stored_key, server_key`；二次 `migrate!` 返回 `6`；版本表恰 `6` 行且 `version=6` 行 `name="scram_credentials"`；`store-version=6`；SQL 为可移植子集 |
| TC-SCHEMA-003 | I | I2 | T-SCHEMA-003 | `0007_offline_messages.sql`，SQLite 内存库 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `offline_messages` 存在且列含 `id, owner, sender, stanza, created_at`；二次 `migrate!` 返回 `7`；版本表恰 `7` 行且 `version=7` 行 `name="offline_messages"`；`store-version=7`；SQL 为可移植子集 |
| TC-SCHEMA-004 | I | I2 | T-SCHEMA-004 | `0008_archive_messages.sql`，SQLite 内存库 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `archive_messages` 存在且列含 `id, owner, peer, direction, ts, stanza, stanza_id, source`；二次 `migrate!` 返回 `8`；版本表恰 `8` 行且 `version=8` 行 `name="archive_messages"`；`store-version=8`；SQL 为可移植子集 |
| TC-SCHEMA-005 | I | I2 | T-SCHEMA-005 | `0009_sm_states.sql`，SQLite 内存库 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `sm_states` 存在且列含 `id, h, node, expires_at`；二次 `migrate!` 返回 `9`；版本表恰 `9` 行且 `version=9` 行 `name="sm_states"`；`store-version=9`；SQL 为可移植子集 |
| TC-SCHEMA-006 | I | I3 | T-SCHEMA-006 | `0010_roster_items.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `roster_items` 存在且列含 `owner, jid, subscription, ask, groups`；二次 `migrate!` 返回 `10`；版本表恰 `10` 行且 `version=10` 行 `name="roster_items"`；`store-version=10`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-007 | I | I3 | T-SCHEMA-007 | `0011_roster_versions.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `roster_versions` 存在且列含 `owner, version`；二次 `migrate!` 返回 `11`；版本表恰 `11` 行且 `version=11` 行 `name="roster_versions"`；`store-version=11`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-008 | I | I3 | T-SCHEMA-008 | `0012_presence_subscriptions.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `presence_subscriptions` 存在且列含 `owner, jid, state, created_at`；二次 `migrate!` 返回 `12`；版本表恰 `12` 行且 `version=12` 行 `name="presence_subscriptions"`；`store-version=12`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-009 | I | I3 | T-SCHEMA-009 | `0013_blocks.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `blocks` 存在且列含 `owner, jid, created_at`；二次 `migrate!` 返回 `13`；版本表恰 `13` 行且 `version=13` 行 `name="blocks"`；`store-version=13`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-010 | I | I3 | T-SCHEMA-010 | `0014_vcards.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `vcards` 存在且列含 `owner, xml, updated_at`；二次 `migrate!` 返回 `14`；版本表恰 `14` 行且 `version=14` 行 `name="vcards"`；`store-version=14`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-011 | I | I3 | T-SCHEMA-011 | `0015_avatar_data.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `avatar_data` 存在且列含 `owner, hash, data, type`；二次 `migrate!` 返回 `15`；版本表恰 `15` 行且 `version=15` 行 `name="avatar_data"`；`store-version=15`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-012 | I | I3 | T-SCHEMA-012 | `0016_caps_cache.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `caps_cache` 存在且列含 `node, ver, features`；二次 `migrate!` 返回 `16`；版本表恰 `16` 行且 `version=16` 行 `name="caps_cache"`；`store-version=16`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-013 | I | I3 | T-SCHEMA-013 | `0017_message_reactions.sql`，SQLite（I4 起双后端复跑） | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `message_reactions` 存在且列含 `stanza_id, actor, emoji, created_at（唯一约束）`；二次 `migrate!` 返回 `17`；版本表恰 `17` 行且 `version=17` 行 `name="message_reactions"`；`store-version=17`；I3 只断言 SQLite，I4 起双后端结果一致 |
| TC-SCHEMA-014 | I | I5 | T-SCHEMA-014 | `0018_domain_policies.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `domain_policies` 存在且列含 `domain, policy, rate, updated_at`；二次 `migrate!` 返回 `18`；版本表恰 `18` 行且 `version=18` 行 `name="domain_policies"`；`store-version=18`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-015 | I | I5 | T-SCHEMA-015 | `0019_domain_blocks.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `domain_blocks` 存在且列含 `domain, reason, created_at`；二次 `migrate!` 返回 `19`；版本表恰 `19` 行且 `version=19` 行 `name="domain_blocks"`；`store-version=19`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-016 | I | I6 | T-SCHEMA-016 | `0020_actors.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `actors` 存在且列含 `id, domain, username, type`；二次 `migrate!` 返回 `20`；版本表恰 `20` 行且 `version=20` 行 `name="actors"`；`store-version=20`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-017 | I | I6 | T-SCHEMA-017 | `0021_actor_keys.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `actor_keys` 存在且列含 `actor_id, key_id, public_pem, private_sealed, created_at`；二次 `migrate!` 返回 `21`；版本表恰 `21` 行且 `version=21` 行 `name="actor_keys"`；`store-version=21`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-018 | I | I6 | T-SCHEMA-018 | `0022_remote_actors.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `remote_actors` 存在且列含 `id, actor_uri, inbox, shared_inbox, public_key, fetched_at`；二次 `migrate!` 返回 `22`；版本表恰 `22` 行且 `version=22` 行 `name="remote_actors"`；`store-version=22`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-019 | I | I6 | T-SCHEMA-019 | `0023_ap_activities.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `ap_activities` 存在且列含 `id (UNIQUE), type, actor, raw, received_at`；二次 `migrate!` 返回 `23`；版本表恰 `23` 行且 `version=23` 行 `name="ap_activities"`；`store-version=23`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-020 | I | I6 | T-SCHEMA-020 | `0024_follows.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `follows` 存在且列含 `actor, target, state, created_at`；二次 `migrate!` 返回 `24`；版本表恰 `24` 行且 `version=24` 行 `name="follows"`；`store-version=24`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-021 | I | I6 | T-SCHEMA-021 | `0025_ap_deliveries.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `ap_deliveries` 存在且列含 `id, target_domain, activity_id, state, attempts, run_at`；二次 `migrate!` 返回 `25`；版本表恰 `25` 行且 `version=25` 行 `name="ap_deliveries"`；`store-version=25`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-022 | I | I6 | T-SCHEMA-022 | `0026_media_fetch_cache.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `media_fetch_cache` 存在且列含 `url, blob_key, type, fetched_at`；二次 `migrate!` 返回 `26`；版本表恰 `26` 行且 `version=26` 行 `name="media_fetch_cache"`；`store-version=26`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-023 | I | I7 | T-SCHEMA-023 | `0027_posts.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `posts` 存在且列含 `id, actor, content, visibility, in_reply_to, published, updated, ap_uri`；二次 `migrate!` 返回 `27`；版本表恰 `27` 行且 `version=27` 行 `name="posts"`；`store-version=27`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-024 | I | I7 | T-SCHEMA-024 | `0028_post_media.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `post_media` 存在且列含 `post_id, blob_key, type, alt`；二次 `migrate!` 返回 `28`；版本表恰 `28` 行且 `version=28` 行 `name="post_media"`；`store-version=28`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-025 | I | I7 | T-SCHEMA-025 | `0029_post_tags.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `post_tags` 存在且列含 `post_id, tag`；二次 `migrate!` 返回 `29`；版本表恰 `29` 行且 `version=29` 行 `name="post_tags"`；`store-version=29`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-026 | I | I7 | T-SCHEMA-026 | `0030_post_mentions.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `post_mentions` 存在且列含 `post_id, actor`；二次 `migrate!` 返回 `30`；版本表恰 `30` 行且 `version=30` 行 `name="post_mentions"`；`store-version=30`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-027 | I | I7 | T-SCHEMA-027 | `0031_likes.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `likes` 存在且列含 `actor, post_id, created_at（唯一约束）`；二次 `migrate!` 返回 `31`；版本表恰 `31` 行且 `version=31` 行 `name="likes"`；`store-version=31`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-028 | I | I7 | T-SCHEMA-028 | `0032_announces.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `announces` 存在且列含 `actor, post_id, created_at`；二次 `migrate!` 返回 `32`；版本表恰 `32` 行且 `version=32` 行 `name="announces"`；`store-version=32`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-029 | I | I7 | T-SCHEMA-029 | `0033_timelines.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `timelines` 存在且列含 `owner, post_id, scope, ts`；二次 `migrate!` 返回 `33`；版本表恰 `33` 行且 `version=33` 行 `name="timelines"`；`store-version=33`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-030 | I | I7 | T-SCHEMA-030 | `0034_remote_objects.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `remote_objects` 存在且列含 `uri, type, raw, fetched_at`；二次 `migrate!` 返回 `34`；版本表恰 `34` 行且 `version=34` 行 `name="remote_objects"`；`store-version=34`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-031 | I | I7 | T-SCHEMA-031 | `0035_id_map.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `id_map` 存在且列含 `xmpp_id, ap_uri, direction, created_at（双向唯一）`；二次 `migrate!` 返回 `35`；版本表恰 `35` 行且 `version=35` 行 `name="id_map"`；`store-version=35`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-032 | I | I7 | T-SCHEMA-032 | `0036_reports.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `reports` 存在且列含 `id, reporter, target_uri, reason, state, created_at`；二次 `migrate!` 返回 `36`；版本表恰 `36` 行且 `version=36` 行 `name="reports"`；`store-version=36`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-033 | I | I8 | T-SCHEMA-033 | `0037_pubsub_nodes.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `pubsub_nodes` 存在且列含 `node, owner, access_model, created_at`；二次 `migrate!` 返回 `37`；版本表恰 `37` 行且 `version=37` 行 `name="pubsub_nodes"`；`store-version=37`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-034 | I | I8 | T-SCHEMA-034 | `0038_pubsub_affiliations.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `pubsub_affiliations` 存在且列含 `node, jid, affiliation`；二次 `migrate!` 返回 `38`；版本表恰 `38` 行且 `version=38` 行 `name="pubsub_affiliations"`；`store-version=38`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-035 | I | I8 | T-SCHEMA-035 | `0039_pubsub_subscriptions.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `pubsub_subscriptions` 存在且列含 `node, jid, state, options`；二次 `migrate!` 返回 `39`；版本表恰 `39` 行且 `version=39` 行 `name="pubsub_subscriptions"`；`store-version=39`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-036 | I | I8 | T-SCHEMA-036 | `0040_pubsub_items.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `pubsub_items` 存在且列含 `node, item_id, payload, published + RSM 索引`；二次 `migrate!` 返回 `40`；版本表恰 `40` 行且 `version=40` 行 `name="pubsub_items"`；`store-version=40`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-037 | I | I8 | T-SCHEMA-037 | `0041_pubsub_node_config.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `pubsub_node_config` 存在且列含 `node, key, value`；二次 `migrate!` 返回 `41`；版本表恰 `41` 行且 `version=41` 行 `name="pubsub_node_config"`；`store-version=41`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-038 | I | I8 | T-SCHEMA-038 | `0042_muc_rooms.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `muc_rooms` 存在且列含 `room_jid, config_json, created_at`；二次 `migrate!` 返回 `42`；版本表恰 `42` 行且 `version=42` 行 `name="muc_rooms"`；`store-version=42`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-039 | I | I8 | T-SCHEMA-039 | `0043_muc_affiliations.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `muc_affiliations` 存在且列含 `room_jid, jid, affiliation`；二次 `migrate!` 返回 `43`；版本表恰 `43` 行且 `version=43` 行 `name="muc_affiliations"`；`store-version=43`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-040 | I | I8 | T-SCHEMA-040 | `0044_muc_room_config.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `muc_room_config` 存在且列含 `room_jid, key, value`；二次 `migrate!` 返回 `44`；版本表恰 `44` 行且 `version=44` 行 `name="muc_room_config"`；`store-version=44`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-041 | I | I8 | T-SCHEMA-041 | `0045_muc_history.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `muc_history` 存在且列含 `id, room_jid, sender, stanza, ts, stanza_id`；二次 `migrate!` 返回 `45`；版本表恰 `45` 行且 `version=45` 行 `name="muc_history"`；`store-version=45`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-042 | I | I8 | T-SCHEMA-042 | `0046_muc_invites.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `muc_invites` 存在且列含 `room_jid, inviter, invitee, ts`；二次 `migrate!` 返回 `46`；版本表恰 `46` 行且 `version=46` 行 `name="muc_invites"`；`store-version=46`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-043 | I | I8 | T-SCHEMA-043 | `0047_bookmarks.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `bookmarks` 存在且列含 `owner, jid, name, autojoin`；二次 `migrate!` 返回 `47`；版本表恰 `47` 行且 `version=47` 行 `name="bookmarks"`；`store-version=47`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-044 | I | I9 | T-SCHEMA-044 | `0048_uploads.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `uploads` 存在且列含 `id, owner, type, size, sha256, blob_key, status, expires_at`；二次 `migrate!` 返回 `48`；版本表恰 `48` 行且 `version=48` 行 `name="uploads"`；`store-version=48`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-045 | I | I9 | T-SCHEMA-045 | `0049_push_nodes.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `push_nodes` 存在且列含 `owner, node, pubsub_service, state`；二次 `migrate!` 返回 `49`；版本表恰 `49` 行且 `version=49` 行 `name="push_nodes"`；`store-version=49`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-046 | I | I9 | T-SCHEMA-046 | `0050_oauth_clients.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `oauth_clients` 存在且列含 `id, secret_hash, redirect_uri, scopes`；二次 `migrate!` 返回 `50`；版本表恰 `50` 行且 `version=50` 行 `name="oauth_clients"`；`store-version=50`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-047 | I | I9 | T-SCHEMA-047 | `0051_oauth_codes.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `oauth_codes` 存在且列含 `code_hash, client_id, account, pkce, expires_at`；二次 `migrate!` 返回 `51`；版本表恰 `51` 行且 `version=51` 行 `name="oauth_codes"`；`store-version=51`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-048 | I | I9 | T-SCHEMA-048 | `0052_oauth_tokens.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `oauth_tokens` 存在且列含 `token_hash, client_id, account, scopes, expires_at`；二次 `migrate!` 返回 `52`；版本表恰 `52` 行且 `version=52` 行 `name="oauth_tokens"`；`store-version=52`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-049 | I | I10 | T-SCHEMA-049 | `0053_settings.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `settings` 存在且列含 `key, value, updated_at`；二次 `migrate!` 返回 `53`；版本表恰 `53` 行且 `version=53` 行 `name="settings"`；`store-version=53`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-050 | I | I10 | T-SCHEMA-050 | `0054_invites.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `invites` 存在且列含 `code_hash, uses, expires_at`；二次 `migrate!` 返回 `54`；版本表恰 `54` 行且 `version=54` 行 `name="invites"`；`store-version=54`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-051 | I | I10 | T-SCHEMA-051 | `0055_node_registry.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `node_registry` 存在且列含 `node_id, last_seen, meta`；二次 `migrate!` 返回 `55`；版本表恰 `55` 行且 `version=55` 行 `name="node_registry"`；`store-version=55`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-052 | I | I10 | T-SCHEMA-052 | `0056_audit_log_index.sql`，双后端 | `migrate!` → 查列 → 二次 `migrate!` → 查 `schema_migrations` | 表/索引 `audit_log 索引` 存在且列含 `只增索引不改列：actor/时间索引`；二次 `migrate!` 返回 `56`；版本表恰 `56` 行且 `version=56` 行 `name="audit_log_index"`；`store-version=56`；SQLite 与 PG 结果一致 |
| TC-SCHEMA-053 | I | I4 | T-SCHEMA-053 | `scripts/check-migrations.sh` | 校验版本连续、生成物与源一致、登记表行数 | 退出 0；版本号 1..17 连续；`migration-data.sld` 与 SQL 源 diff 为空；登记表 17 行 |
| TC-SCHEMA-054 | E | I10 | T-SCHEMA-054 | `scripts/upgrade-rehearsal.sh`，v0.9.x 备份 | 备份→migrate→doctor→全量回归 | 退出 0；版本表 56 行；输出含 `"upgrade rehearsal passed"` |
| TC-SCHEMA-055 | L | I10 | T-SCHEMA-055 | 100 万行基线库 | 逐版执行迁移并计时 | 每版耗时有数值，总耗时 < 上限，无锁表超时，登记文件存在 |
| TC-SCHEMA-056 | E | I10 | T-SCHEMA-056 | `docs/schema-migrations.md` | 检查 56 行登记 | 每行含版本/名称/SQL 源/涉及表/说明/对应迭代；当前最新版本为 `56` |

## CI

| ID | 层级 | 迭代 | 关联任务 | 前置 / 输入 | 步骤 | 期望结果（可断言） |
| --- | --- | --- | --- | --- | --- | --- |
| TC-CI-001 | I | I1 | T-CI-001 | 干净检出的仓库 | 运行 `npl pkg check` | 退出码 `0`；输出不含 `"lock out of date"`；`package.lock` 与 `package.meta` 一致 |
| TC-CI-002 | I | I1 | T-CI-001 | 全部声明的 native 包与 libraries | 运行 `npl build --lib` | 退出码 `0`；`0` 个编译错误；每个 `package.meta` 的 `(libraries ...)` 均有产物 |
| TC-CI-003 | I | I1 | T-CI-001 | 各包 `(tests ...)` 声明 | 运行 `npl test` | 退出码 `0`；`0` 失败断言；根 `tests/*.scm` 与全部 `pkgs/*/tests/*.scm` 均被执行（逐个 `package.meta` 的 `(tests ...)` 声明核对，见 TC-CI-021） |
| TC-CI-004 | I | I1 | T-CI-003 | 修改过 `package.meta` 的工作树 | `npl pkg resolve` → `npl pkg check` | 两步退出码均 `0`；`package.lock` 发生变更且可被 `git diff` 检出；无未锁定依赖 |
| TC-CI-005 | I | I4 | T-CI-006 | CI 矩阵 `sqlite3` 与 `postgresql` 两个 job | 两 job 各跑全套用例 | 两 job 退出码均 `0`；断言总数相等；`0` 个跳过用例 |
| TC-CI-006 | I | I4 | T-CI-005 | I1–I4 全部 `TC-U`/`TC-I`/`TC-E` 与历史演示脚本 | 跑回归矩阵 | 全部通过；`scripts/two-user-demo.sh` 退出码 `0` 且输出 `"two-user demo passed"` |
| TC-CI-007 | I | I4 | T-CI-007 | Docker compose 夹具定义 | 启动容器并检查健康 | `npl-messages`、PostgreSQL、Prosody、ejabberd 共 `4` 个容器 `running`；各健康检查退出码 `0` |
| TC-CI-008 | I | I4 | T-CI-007 | `tests/interop/c2s-slixmpp.sh` | 运行互通脚本 | 退出码 `0`；登录、加好友、收发、重连 `4` 项断言全通过 |
| TC-CI-009 | I | I4 | T-CI-007 | `tests/interop/compliance-0479.sh` | 运行合规套件 | 退出码 `0`；核心与 IM 配置达标项写入 `docs/protocol-matrix.md`；`0` 项失败 |
| TC-CI-010 | S | I4 | T-CI-014 | 故意在待发布分支引入 `TODO`/`STUB` 标记 | 运行发布门禁检查 | 检查退出码非 `0`；报告精确列出引入标记的文件与行号 |
| TC-CI-011 | I | I4 | T-SCHEMA-053 | `scripts/gen-migrations.scm` 与 `migration-data.sld` | `npl run scripts/gen-migrations.scm` 后 `git diff` | 生成物无 diff（退出码 `0`）；`migration-records` 条数等于 SQL 源文件数 |
| TC-CI-012 | S | I4 | T-SCHEMA-053 | 含 SQLite 专有语法 `AUTOINCREMENT` 的新迁移 SQL | 跑迁移 lint 与双后端执行 | lint 退出码非 `0` 且报告含 `"non-portable SQL"`；PG 端执行被拒绝且版本表不新增行 |
| TC-CI-013 | I | I4 | T-PERF-002 | 1000 并发基准脚本 | 生成 `docs/benchmarks/i4.md` | 文件存在且含 `1000` 并发记录、内存与延迟数值；退出码 `0` |
| TC-CI-014 | I | I1 | T-CI-001 | 完整门禁串 | 运行 `npl pkg check && npl build --lib && npl test` | 三条命令退出码均为 `0`；`npl --locked` 模式下同样全绿 |
| TC-CI-015 | I | I10 | T-CI-015 | I1–I9 全部演示脚本与用例 | 跑全量回归 | 退出码 `0`；失败数 `0`；历史演示脚本无一失败 |
| TC-CI-016 | I | I10 | T-CI-016 | nightly 定时任务配置 | 触发一次 nightly 并检查产物 | 任务按 cron 触发 `1` 次；生成报告文件且含 `"nightly passed"` |
| TC-CI-017 | I | I10 | T-STOR-037 | 备份文件与空数据目录 | 运行备份恢复演练 | 退出码 `0`；恢复后 `store-version=56`、`accounts` 行数与备份前相同；输出含 `"restore verified"` |
| TC-CI-018 | I | I10 | T-CI-018 | v0.9.x 数据目录与 v1.0.0 二进制 | 升级 → 回归 → 回滚演练 | 升级后 `doctor` 输出 `"doctor: 全部通过"`；回滚后 `store-version` 回到 v0.9.x 期望值 `52`；两步退出码 `0` |
| TC-CI-019 | S | I10 | T-CI-017 | 发布制品与其 SHA-256 校验和 | 校验签名与校验和 | 校验退出码 `0`；校验和为 64 位小写 hex 且与制品一致；篡改 1 字节后校验退出码非 `0` |
| TC-CI-020 | I | I10 | T-E2E-010 | 生产部署环境 | 运行 `scripts/production-check.sh` | 退出码 `0`；输出精确含 `"production check passed"`；`doctor` 中 `0` 个 `[FAIL]` |
| TC-CI-021 | I | I1 | T-CI-002 | 全部 `package.meta` 的 `(tests ...)` 声明 | 逐条核对声明文件存在且被 `npl test` 执行 | 每个声明文件都存在；`npl test` 输出中每个声明文件至少出现 `1` 次；声明了但缺失的文件使检查非 `0` 退出并列出文件名；未声明的测试文件被报告为"未纳入" |
| TC-CI-022 | I | I1 | T-CI-004 | 一个只改了注释的 PR | 跑 PR 必跑作业 | 作业包含 `scripts/two-user-demo.sh` 且其退出码参与门禁判定；演示脚本失败时作业非 `0`；作业日志中可看到 transcript 摘要 |
| TC-CI-023 | I | I4 | T-CI-009 | 当前仓库状态 | 运行完成度统计脚本 | 输出的任务数/用例数/协议条目数与 `docs/tasks/`、`docs/tests/`、`docs/protocol-matrix.md` 的实际行数逐项相等；按迭代与按包的完成度百分比之和为 `100%`；数值写入 `docs/TRACEABILITY.md` 且与账本一致 |
