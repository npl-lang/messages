-- I2: Stream Management 恢复态（T-SCHEMA-005 / XEP-0198）。
CREATE TABLE IF NOT EXISTS sm_states (
  id TEXT PRIMARY KEY,
  h INTEGER NOT NULL,
  node TEXT,
  expires_at INTEGER NOT NULL
);
