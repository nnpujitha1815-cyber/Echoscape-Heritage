/// Reference SQLite/Drift schema for native Android offline storage.
/// Mirrors the server PostgreSQL/PostGIS-portable schema with `lat`, `lon`,
/// `geohash`, and `sync_queue` columns.
const String driftSqliteSchemaDdl = '''
CREATE TABLE IF NOT EXISTS local_places (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  lat REAL NOT NULL,
  lon REAL NOT NULL,
  geohash TEXT NOT NULL,
  ward TEXT,
  source TEXT NOT NULL,
  license TEXT NOT NULL,
  inception_year INTEGER,
  summary TEXT,
  image_url TEXT,
  historic_image_url TEXT,
  memories_count INTEGER NOT NULL DEFAULT 0,
  votes_count INTEGER NOT NULL DEFAULT 0,
  visits_count INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_local_places_geohash ON local_places(geohash);

CREATE TABLE IF NOT EXISTS local_stories (
  id TEXT PRIMARY KEY,
  place_id TEXT NOT NULL,
  title TEXT NOT NULL,
  summary TEXT NOT NULL,
  source_name TEXT NOT NULL,
  license TEXT NOT NULL,
  badge TEXT NOT NULL,
  year INTEGER
);

CREATE TABLE IF NOT EXISTS sync_queue (
  id TEXT PRIMARY KEY,
  kind TEXT NOT NULL,
  idempotency_key TEXT UNIQUE NOT NULL,
  payload_json TEXT NOT NULL,
  retries INTEGER NOT NULL DEFAULT 0,
  next_retry_at TEXT,
  last_error TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS score_snapshots (
  place_id TEXT PRIMARY KEY,
  risk_score REAL NOT NULL,
  cultural_score REAL NOT NULL,
  zone TEXT NOT NULL,
  priority REAL NOT NULL,
  confidence REAL NOT NULL,
  snapshot_ts TEXT NOT NULL
);
''';
