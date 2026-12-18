CREATE TABLE IF NOT EXISTS accounts (
  id TEXT PRIMARY KEY,
  domain TEXT NOT NULL,
  username TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'human',
  status TEXT NOT NULL DEFAULT 'active',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL,
  UNIQUE(domain, username)
);
