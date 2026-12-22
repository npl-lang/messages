-- I2: 离线消息（T-SCHEMA-003 / XEP-0160）。
CREATE TABLE IF NOT EXISTS offline_messages (
  id TEXT PRIMARY KEY,
  owner TEXT NOT NULL,
  sender TEXT NOT NULL,
  stanza TEXT NOT NULL,
  created_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS offline_messages_owner_idx
  ON offline_messages (owner, created_at);
