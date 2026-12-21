CREATE TABLE IF NOT EXISTS account_credentials (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL,
  argon2_hash TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  UNIQUE(account_id)
);
