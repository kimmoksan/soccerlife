// 픽셀 오피스 서버: 훅 이벤트 수신 → SQLite 저장 → SSE로 브라우저에 전달
import http from 'node:http';
import { readFile } from 'node:fs/promises';
import { existsSync, mkdirSync } from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';

const PORT = Number(process.env.PORT || 4321);
const ROOT = path.dirname(new URL(import.meta.url).pathname);
const PUBLIC = path.join(ROOT, 'public');
const GAME = path.join(ROOT, 'game');
mkdirSync(path.join(ROOT, 'data'), { recursive: true });

const db = new DatabaseSync(process.env.OFFICE_DB || path.join(ROOT, 'data', 'office.db'));
db.exec(`
  CREATE TABLE IF NOT EXISTS roles (
    name TEXT PRIMARY KEY, desk INTEGER NOT NULL, shirt TEXT NOT NULL, hair TEXT NOT NULL
  );
  CREATE TABLE IF NOT EXISTS sessions (
    id TEXT PRIMARY KEY, role TEXT NOT NULL, started_at INTEGER NOT NULL, ended_at INTEGER
  );
  CREATE TABLE IF NOT EXISTS events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    ts INTEGER NOT NULL, role TEXT NOT NULL, session_id TEXT,
    event TEXT NOT NULL, tool TEXT, detail TEXT
  );
  CREATE INDEX IF NOT EXISTS events_ts ON events(ts);
`);

const DEFAULT_ROLES = [
  ['팀장', 0, '#3b5dc9', '#1a1c2c'],
  ['기획', 1, '#38b764', '#5d275d'],
  ['개발', 2, '#41a6f6', '#333c57'],
  ['아트', 3, '#ef7d57', '#b13e53'],
  ['QA', 4, '#ffcd75', '#257179'],
];
const upsertRole = db.prepare('INSERT OR IGNORE INTO roles (name, desk, shirt, hair) VALUES (?, ?, ?, ?)');
for (const r of DEFAULT_ROLES) upsertRole.run(...r);

const insertEvent = db.prepare(
  'INSERT INTO events (ts, role, session_id, event, tool, detail) VALUES (?, ?, ?, ?, ?, ?) RETURNING id'
);
const upsertSession = db.prepare(
  'INSERT INTO sessions (id, role, started_at) VALUES (?, ?, ?) ON CONFLICT(id) DO NOTHING'
);
const endSession = db.prepare('UPDATE sessions SET ended_at = ? WHERE id = ?');

const clients = new Set();
function broadcast(ev) {
  const line = `data: ${JSON.stringify(ev)}\n\n`;
  for (const res of clients) res.write(line);
}

function clip(s, n = 60) {
  if (s == null) return null;
  s = String(s);
  return s.length > n ? s.slice(0, n - 1) + '…' : s;
}

function record(body) {
  const ts = Date.now();
  const role = clip(body.role || '이름없음', 20);
  const sessionId = clip(body.session_id, 80);
  const event = clip(body.event || 'Unknown', 40);
  const tool = clip(body.tool, 40);
  const detail = clip(body.detail);
  if (!db.prepare('SELECT 1 FROM roles WHERE name = ?').get(role)) {
    const n = db.prepare('SELECT COUNT(*) AS c FROM roles').get().c;
    upsertRole.run(role, n, '#94b0c2', '#29366f');
  }
  if (sessionId) {
    upsertSession.run(sessionId, role, ts);
    if (event === 'SessionEnd') endSession.run(ts, sessionId);
  }
  const { id } = insertEvent.get(ts, role, sessionId, event, tool, detail);
  const ev = { id, ts, role, session_id: sessionId, event, tool, detail };
  broadcast(ev);
  return ev;
}

const MIME = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.png': 'image/png' };

async function serveStatic(res, base, rel) {
  const file = path.normalize(path.join(base, rel));
  if (!file.startsWith(base) || !existsSync(file)) return false;
  try {
    const buf = await readFile(file);
    res.writeHead(200, { 'content-type': MIME[path.extname(file)] || 'application/octet-stream' });
    res.end(buf);
    return true;
  } catch {
    return false;
  }
}

function json(res, code, data) {
  res.writeHead(code, { 'content-type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(data));
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://x');

  if (req.method === 'POST' && url.pathname === '/events') {
    let raw = '';
    for await (const chunk of req) {
      raw += chunk;
      if (raw.length > 16_384) return json(res, 413, { error: 'too large' });
    }
    try {
      return json(res, 200, record(JSON.parse(raw)));
    } catch {
      return json(res, 400, { error: 'bad json' });
    }
  }

  if (url.pathname === '/stream') {
    res.writeHead(200, { 'content-type': 'text/event-stream', 'cache-control': 'no-cache', connection: 'keep-alive' });
    res.write(': hi\n\n');
    clients.add(res);
    req.on('close', () => clients.delete(res));
    return;
  }

  if (url.pathname === '/api/roles') {
    return json(res, 200, db.prepare('SELECT * FROM roles ORDER BY desk').all());
  }

  if (url.pathname === '/api/events') {
    const since = Number(url.searchParams.get('since') || 0);
    return json(res, 200, db.prepare('SELECT * FROM events WHERE id > ? ORDER BY id LIMIT 5000').all(since));
  }

  if (url.pathname === '/api/stats') {
    return json(res, 200, db.prepare(`
      SELECT role, COUNT(*) AS tool_calls,
             SUM(tool IN ('Edit','Write','MultiEdit')) AS edits,
             SUM(tool IN ('Read','Grep','Glob')) AS reads,
             SUM(tool = 'Bash') AS commands
      FROM events WHERE event = 'PreToolUse' GROUP BY role ORDER BY role
    `).all());
  }

  if (url.pathname.startsWith('/game')) {
    const rel = url.pathname.slice('/game'.length) || '/index.html';
    if (await serveStatic(res, GAME, rel.endsWith('/') ? rel + 'index.html' : rel)) return;
  } else {
    const rel = url.pathname === '/' ? '/index.html' : url.pathname;
    if (await serveStatic(res, PUBLIC, rel)) return;
  }
  json(res, 404, { error: 'not found' });
});

server.listen(PORT, () => console.log(`픽셀 오피스: http://localhost:${PORT}`));
