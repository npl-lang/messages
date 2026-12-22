# Database Schema Version Migration — 中央登记表

> 这是本项目 **Schema 版本迁移的唯一管理入口**。新增、修改、回滚任何表结构都从本文件登记开始。
> 0005–0056 的逐版任务/用例/迭代计划见 `docs/tasks/01-foundation.md` 的 `T-SCHEMA-*` 与 `docs/TRACEABILITY.md` §6；用例见 `docs/tests/01-foundation.md` 的 `TC-SCHEMA-*`。

## 1. 事实来源与生成关系

| 角色 | 位置 | 说明 |
| --- | --- | --- |
| **唯一事实来源** | `pkgs/storage/migrations/*.sql` | 可读的迁移 SQL，按 `0001_<name>.sql` 编号；只增不改 |
| 生成脚本 | `scripts/gen-migrations.scm` | 读取 SQL 源文件，生成内嵌数据 |
| 生成物（勿手改） | `pkgs/storage/lib/storage/migration-data.sld` | 供 `nplc` 单文件编译，不依赖运行时资源路径 |
| 执行库 | `pkgs/storage/lib/storage/migrations.sld` | 把生成数据包装为 `<migration>` 记录 |
| 执行入口 | `(storage db)` 的 `migrate!` / `messages migrate` | 迁移执行器与 `schema_migrations` 版本表 |
| 状态检查 | `messages doctor` | 读取当前版本并校验 |

运行顺序：

```sh
npl run scripts/gen-migrations.scm        # SQL -> migration-data.sld
npl build --lib                        # 重新编译
npl test                               # 验证迁移可重复执行
```

## 2. 版本登记表

| 版本 | 名称 | SQL 源文件 | 涉及表 | 说明 |
| --- | --- | --- | --- | --- |
| 1 | `schema_migrations` | `pkgs/storage/migrations/0001_schema_migrations.sql` | `schema_migrations` | 建立版本表（version 主键、name、applied_at） |
| 2 | `accounts` | `pkgs/storage/migrations/0002_accounts.sql` | `accounts` | 账户身份（domain + username 唯一） |
| 3 | `jobs` | `pkgs/storage/migrations/0003_jobs.sql` | `jobs`、`jobs_ready_idx` | 持久化任务队列与就绪索引 |
| 4 | `audit_log` | `pkgs/storage/migrations/0004_audit_log.sql` | `audit_log` | 管理动作与安全事件审计 |
| 5 | `account_credentials` | `pkgs/storage/migrations/0005_account_credentials.sql` | `account_credentials` | 非 SCRAM 口令（Argon2id 哈希），account_id 唯一 |
| 6 | `scram_credentials` | `pkgs/storage/migrations/0006_scram_credentials.sql` | `scram_credentials` | SCRAM 验证子（salt/iterations/stored_key/server_key），I2 |
| 7 | `offline_messages` | `pkgs/storage/migrations/0007_offline_messages.sql` | `offline_messages` | 离线消息（XEP-0160），I2 |
| 8 | `archive_messages` | `pkgs/storage/migrations/0008_archive_messages.sql` | `archive_messages` | MAM 归档（XEP-0313），I2 |
| 9 | `sm_states` | `pkgs/storage/migrations/0009_sm_states.sql` | `sm_states` | SM 恢复态（XEP-0198），I2 |

当前最新版本：**9**（`messages doctor` 可实时读取）。

## 3. 新增迁移的流程

1. 在 `pkgs/storage/migrations/` 新建 `0005_<name>.sql`，版本号连续递增；SQL 必须同时兼容 SQLite 与 PostgreSQL（可移植子集见 `docs/PLAN.md` §6.3）。
2. 运行 `npl run scripts/gen-migrations.scm` 重新生成 `migration-data.sld`。
3. 在上表追加一行，更新“当前最新版本”。
4. 在 `pkgs/storage/tests/migrations.scm` 增加断言（新表存在、版本递增、重复迁移幂等）。
5. 运行 `npl pkg resolve`（若改清单）、`npl build --lib`、`npl test`、`npl run messages doctor`。

## 4. 纪律

- 已发布的迁移 SQL **只增不改**；需要变更表结构时新增迁移，不修改旧文件。
- 迁移必须在单事务内执行；失败时回滚，不写入版本表。
- 幂等性：迁移 SQL 使用 `IF NOT EXISTS`；执行器在事务外先检查版本，避免重复执行。
- 双后端：同一套 SQL 在 SQLite 与 PostgreSQL 的 CI 矩阵中跑通后才算完成。
