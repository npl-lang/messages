-- I2: SCRAM 验证子（T-SCHEMA-002）。JSON 以 TEXT 存，时间戳 UTC epoch 毫秒整数。
CREATE TABLE IF NOT EXISTS scram_credentials (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL,
  mechanism TEXT NOT NULL,
  salt TEXT NOT NULL,
  iterations INTEGER NOT NULL,
  stored_key TEXT NOT NULL,
  server_key TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS scram_credentials_account_mech_idx
  ON scram_credentials (account_id, mechanism);
