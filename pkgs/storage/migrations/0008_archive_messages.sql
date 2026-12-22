-- I2: MAM 归档（T-SCHEMA-004 / XEP-0313）。
CREATE TABLE IF NOT EXISTS archive_messages (
  id TEXT PRIMARY KEY,
  owner TEXT NOT NULL,
  peer TEXT NOT NULL,
  direction TEXT NOT NULL,
  ts INTEGER NOT NULL,
  stanza TEXT NOT NULL,
  stanza_id TEXT NOT NULL,
  source TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS archive_messages_owner_ts_idx
  ON archive_messages (owner, ts);
CREATE UNIQUE INDEX IF NOT EXISTS archive_messages_stanza_id_idx
  ON archive_messages (owner, stanza_id);
