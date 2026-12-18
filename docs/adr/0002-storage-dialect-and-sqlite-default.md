# ADR-0002: 单套可移植 SQL + 方言垫片，SQLite 默认、PostgreSQL 生产可选

- 状态：Accepted（2026-12-18）
- 背景：`(npl dbi)` 是驱动无关接口，绑定占位符与错误模型已统一；标准库自带 sqlite3，
  PostgreSQL 需 `pkgs/dbi-postgresql`（libpq）。两套方言在锁、类型、返回子句上仍有差异。
- 决策：
  1. `pkgs/storage` 提供 `(storage dialect)`：记录 `'sqlite` / `'postgresql`，集中处理
     占位符改写（`?` ↔ `$n`）、upsert、时间戳、布尔、JSON 文本、`SKIP LOCKED` 差异。
  2. 业务 SQL 写“可移植子集”，方言函数只在垫片里分支；迁移 SQL 以 Scheme 字符串内嵌，
     保证 `nplc` 单文件部署不依赖运行时资源路径，同时保留 `migrations/*.sql` 源文件。
  3. 时间戳为 UTC epoch 毫秒整数；主键为应用生成的 UUID v7 文本；布尔为 `0/1`。
  4. 默认 SQLite：WAL、`foreign_keys=ON`、`busy_timeout`、`synchronous=NORMAL`，单写者串行。
  5. PostgreSQL 作为生产可选，进入双后端 CI 矩阵；事务重试按 `dbi-error-sqlstate` 分类。
- 后果：P0 即可用 SQLite 跑通全部仓储/迁移/作业测试；PG 驱动可后置但接口先行。
