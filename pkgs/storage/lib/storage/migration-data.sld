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
        (list 6 "scram_credentials"
             "-- I2: SCRAM 验证子（T-SCHEMA-002）。JSON 以 TEXT 存，时间戳 UTC epoch 毫秒整数。\nCREATE TABLE IF NOT EXISTS scram_credentials (\n  id TEXT PRIMARY KEY,\n  account_id TEXT NOT NULL,\n  mechanism TEXT NOT NULL,\n  salt TEXT NOT NULL,\n  iterations INTEGER NOT NULL,\n  stored_key TEXT NOT NULL,\n  server_key TEXT NOT NULL,\n  created_at INTEGER NOT NULL\n);\nCREATE UNIQUE INDEX IF NOT EXISTS scram_credentials_account_mech_idx\n  ON scram_credentials (account_id, mechanism);\n")
        (list 7 "offline_messages"
             "-- I2: 离线消息（T-SCHEMA-003 / XEP-0160）。\nCREATE TABLE IF NOT EXISTS offline_messages (\n  id TEXT PRIMARY KEY,\n  owner TEXT NOT NULL,\n  sender TEXT NOT NULL,\n  stanza TEXT NOT NULL,\n  created_at INTEGER NOT NULL\n);\nCREATE INDEX IF NOT EXISTS offline_messages_owner_idx\n  ON offline_messages (owner, created_at);\n")
        (list 8 "archive_messages"
             "-- I2: MAM 归档（T-SCHEMA-004 / XEP-0313）。\nCREATE TABLE IF NOT EXISTS archive_messages (\n  id TEXT PRIMARY KEY,\n  owner TEXT NOT NULL,\n  peer TEXT NOT NULL,\n  direction TEXT NOT NULL,\n  ts INTEGER NOT NULL,\n  stanza TEXT NOT NULL,\n  stanza_id TEXT NOT NULL,\n  source TEXT NOT NULL\n);\nCREATE INDEX IF NOT EXISTS archive_messages_owner_ts_idx\n  ON archive_messages (owner, ts);\nCREATE UNIQUE INDEX IF NOT EXISTS archive_messages_stanza_id_idx\n  ON archive_messages (owner, stanza_id);\n")
        (list 9 "sm_states"
             "-- I2: Stream Management 恢复态（T-SCHEMA-005 / XEP-0198）。\nCREATE TABLE IF NOT EXISTS sm_states (\n  id TEXT PRIMARY KEY,\n  h INTEGER NOT NULL,\n  node TEXT,\n  expires_at INTEGER NOT NULL\n);\n")
      ))))
