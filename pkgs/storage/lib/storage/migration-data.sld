;; 由 scripts/gen-migrations.scm 从 SQL 源文件生成，请勿手改。
(define-library (storage migration-data)
  (export migration-records)
  (import (scheme base))
  (begin
    (define migration-records
      (list
        (list 1 "schema_migrations"
             "CREATE TABLE IF NOT EXISTS schema_migrations (\n  version INTEGER PRIMARY KEY,\n  name TEXT NOT NULL,\n  applied_at INTEGER NOT NULL\n);\n")
        (list 2 "accounts"
             "CREATE TABLE IF NOT EXISTS accounts (\n  id TEXT PRIMARY KEY,\n  domain TEXT NOT NULL,\n  username TEXT NOT NULL,\n  kind TEXT NOT NULL DEFAULT 'human',\n  status TEXT NOT NULL DEFAULT 'active',\n  created_at INTEGER NOT NULL,\n  updated_at INTEGER NOT NULL,\n  UNIQUE(domain, username)\n);\n")
        (list 3 "jobs"
             "CREATE TABLE IF NOT EXISTS jobs (\n  id TEXT PRIMARY KEY,\n  queue TEXT NOT NULL,\n  kind TEXT NOT NULL,\n  payload TEXT NOT NULL,\n  state TEXT NOT NULL DEFAULT 'pending',\n  attempts INTEGER NOT NULL DEFAULT 0,\n  max_attempts INTEGER NOT NULL DEFAULT 5,\n  run_at INTEGER NOT NULL,\n  locked_by TEXT,\n  locked_until INTEGER,\n  last_error TEXT,\n  created_at INTEGER NOT NULL,\n  updated_at INTEGER NOT NULL\n);\n\nCREATE INDEX IF NOT EXISTS jobs_ready_idx ON jobs(state, run_at);\n")
        (list 4 "audit_log"
             "CREATE TABLE IF NOT EXISTS audit_log (\n  id TEXT PRIMARY KEY,\n  actor TEXT,\n  action TEXT NOT NULL,\n  target TEXT,\n  metadata TEXT,\n  created_at INTEGER NOT NULL\n);\n")
        (list 5 "account_credentials"
             "CREATE TABLE IF NOT EXISTS account_credentials (\n  id TEXT PRIMARY KEY,\n  account_id TEXT NOT NULL,\n  argon2_hash TEXT NOT NULL,\n  created_at INTEGER NOT NULL,\n  UNIQUE(account_id)\n);\n")
      ))))
