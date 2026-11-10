// 픽셀 오피스 화면: 이벤트를 받아 캐릭터 상태·위치를 바꾸고 캔버스에 그린다.
(() => {
  const W = 320, H = 200;
  const world = document.createElement('canvas');
  world.width = W; world.height = H;
  const g = world.getContext('2d');
  const view = document.getElementById('view');
  const v = view.getContext('2d');

  const params = new URLSearchParams(location.search);
  const embedded = window.OFFICE_EMBED || null; // 정적 다시보기용 { roles, events, stats }
  const replay = embedded || params.get('replay') === '1';
  const speed = Number(params.get('speed') || 4);
  document.getElementById('mode').textContent = replay ? `다시보기 ×${speed}` : '실시간';

  // 팔레트 (Sweetie 16)
  const C = {
    floorA: '#f4f4f4', floorB: '#e3e3ea', wall: '#333c57', wallTop: '#29366f', trim: '#566c86',
    win: '#73eff7', winFrame: '#94b0c2', desk: '#a46422', deskTop: '#c88a4a', deskShadow: '#5d3a1a',
    monitor: '#1a1c2c', skin: '#f6c9a4', skinShade: '#d99a76', eye: '#1a1c2c', leg: '#333c57',
    plant: '#38b764', plantDark: '#257179', pot: '#b13e53', sofa: '#5d275d', sofaTop: '#7a3a7a',
    board: '#f4f4f4', boardFrame: '#566c86', machine: '#566c86', door: '#5d3a1a',
  };

  const SCREEN = { typing: '#38b764', reading: '#f4f4f4', terminal: '#1a1c2c', browsing: '#41a6f6', thinking: '#29366f', delegating: '#ffcd75', waiting: '#b13e53', idle: '#333c57', done: '#333c57' };
  const BUBBLE = { typing: '⌨️', reading: '📖', terminal: '💻', browsing: '🌐', thinking: '💭', delegating: '📋', waiting: '❗', done: '☕' };
  const LABEL = { typing: '작성 중', reading: '읽는 중', terminal: '명령 실행', browsing: '검색 중', thinking: '생각 중', delegating: '지시 중', waiting: '확인 필요', done: '휴식', idle: '대기' };

  const DESKS = [ [232, 64], [56, 96], [136, 96], [56, 146], [136, 146], [232, 122], [232, 160] ];
  const LOUNGE = [ [28, 64], [44, 70], [20, 78], [36, 84], [52, 62], [28, 92], [48, 92] ];
  const DOOR = [176, 196];

  const agents = new Map();
  let roles = [];
  let board = '게임 만들기 팀';

  function seatOf(desk) { const d = DESKS[desk % DESKS.length]; return [d[0] + 12, d[1] - 4]; }

  function agent(role) {
    if (agents.has(role)) return agents.get(role);
    const r = roles.find(x => x.name === role) || { name: role, desk: agents.size, shirt: '#94b0c2', hair: '#29366f' };
    const a = { role, desk: r.desk, shirt: r.shirt, hair: r.hair, x: DOOR[0], y: DOOR[1], tx: DOOR[0], ty: DOOR[1], state: 'idle', detail: '', present: false, since: 0 };
    agents.set(role, a);
    return a;
  }

  function stateFor(ev) {
    switch (ev.event) {
      case 'SessionStart': return 'idle';
      case 'UserPromptSubmit': return 'thinking';
      case 'Notification': return 'waiting';
      case 'Stop': case 'SessionEnd': return 'done';
      case 'Assign': return 'delegating';
      case 'PreToolUse': {
        const t = ev.tool || '';
        if (/^(Edit|Write|MultiEdit|NotebookEdit)$/.test(t)) return 'typing';
        if (/^(Read|Grep|Glob|LS)$/.test(t)) return 'reading';
        if (t === 'Bash') return 'terminal';
        if (/^(WebFetch|WebSearch)$/.test(t) || t.startsWith('mcp__')) return 'browsing';
        if (/^(Agent|Task)$/.test(t)) return 'delegating';
        return 'thinking';
      }
      default: return null;
    }
  }

  function apply(ev, instant) {
    if (ev.event === 'Board') { board = ev.detail || board; return; }
    const a = agent(ev.role);
    const s = stateFor(ev);
    if (!s) return;
    a.present = true;
    a.state = s;
    a.detail = ev.detail || ev.tool || '';
    a.since = performance.now();
    const [sx, sy] = s === 'done' ? LOUNGE[a.desk % LOUNGE.length] : seatOf(a.desk);
    a.tx = sx; a.ty = sy;
    if (instant) { a.x = sx; a.y = sy; }
    if (ev.role === '팀장' && ev.event === 'Assign' && ev.detail) board = ev.detail;
  }

  // ---------- 그리기 ----------
  function rect(x, y, w, h, c) { g.fillStyle = c; g.fillRect(x | 0, y | 0, w, h); }

  function drawRoom(t) {
    for (let y = 48; y < H; y += 16) for (let x = 0; x < W; x += 16) rect(x, y, 16, 16, ((x + y) / 16) % 2 ? C.floorA : C.floorB);
    rect(0, 0, W, 48, C.wall); rect(0, 0, W, 6, C.wallTop); rect(0, 44, W, 4, C.trim);
    for (const wx of [96, 168, 264]) {
      rect(wx, 12, 36, 24, C.winFrame); rect(wx + 2, 14, 32, 20, C.win);
      rect(wx + 17, 14, 2, 20, C.winFrame);
      const cloud = (t / 400 + wx) % 40;
      rect(wx + 2 + (cloud % 28), 18, 6, 2, '#f4f4f4');
    }
    // 화이트보드
    rect(16, 10, 64, 30, C.boardFrame); rect(18, 12, 60, 26, C.board);
    // 커피머신·소파·화분
    rect(8, 50, 14, 20, C.machine); rect(10, 54, 10, 6, '#1a1c2c'); rect(12, 62, 6, 4, '#f4f4f4');
    rect(8, 100, 40, 10, C.sofa); rect(8, 96, 40, 6, C.sofaTop);
    for (const [px, py] of [[300, 52], [196, 52], [300, 180]]) {
      rect(px, py + 10, 10, 8, C.pot); rect(px - 2, py, 14, 10, C.plant); rect(px + 2, py + 2, 4, 4, C.plantDark);
    }
    rect(DOOR[0] - 12, H - 6, 24, 6, C.door);
  }

  function drawDesk(desk, state) {
    const [dx, dy] = DESKS[desk % DESKS.length];
    rect(dx, dy + 8, 40, 4, C.deskShadow);
    rect(dx, dy, 40, 10, C.desk); rect(dx, dy, 40, 3, C.deskTop);
    rect(dx + 2, dy + 10, 3, 6, C.deskShadow); rect(dx + 35, dy + 10, 3, 6, C.deskShadow);
    // 모니터 (옆모습) + 화면 빛
    rect(dx + 28, dy - 10, 10, 9, C.monitor);
    rect(dx + 29, dy - 9, 8, 7, SCREEN[state] || SCREEN.idle);
    rect(dx + 32, dy - 1, 4, 2, C.monitor);
  }

  function drawPerson(a, t) {
    const moving = Math.abs(a.x - a.tx) + Math.abs(a.y - a.ty) > 0.5;
    const x = Math.round(a.x) - 5, y = Math.round(a.y) - 14;
    const f = Math.floor(t / 160) % 2;
    const bob = a.state === 'done' && !moving ? (Math.floor(t / 600) % 2) : 0;
    // 머리
    rect(x + 2, y + bob, 6, 2, a.hair); rect(x + 1, y + 1 + bob, 8, 2, a.hair);
    rect(x + 2, y + 3 + bob, 6, 4, C.skin); rect(x + 1, y + 3 + bob, 1, 2, a.hair); rect(x + 8, y + 3 + bob, 1, 2, a.hair);
    const blink = Math.floor(t / 2200 + a.desk) % 7 === 0;
    if (!blink) { rect(x + 3, y + 4 + bob, 1, 1, C.eye); rect(x + 6, y + 4 + bob, 1, 1, C.eye); }
    rect(x + 4, y + 7 + bob, 2, 1, C.skinShade);
    // 몸
    rect(x + 1, y + 8, 8, 5, a.shirt);
    const working = !moving && a.state !== 'done';
    if (working && a.state === 'typing') {
      rect(x + (f ? 0 : 1), y + 11, 2, 2, C.skin); rect(x + (f ? 8 : 7), y + 11, 2, 2, C.skin);
    } else if (working && a.state === 'waiting') {
      rect(x + 9, y + 2 + (f ? 0 : 1), 2, 7, a.shirt); rect(x + 9, y + 1 + (f ? 0 : 1), 2, 2, C.skin);
      rect(x, y + 9, 1, 3, C.skin);
    } else {
      rect(x, y + 9, 1, 3, C.skin); rect(x + 9, y + 9, 1, 3, C.skin);
    }
    // 다리 (걸을 때만 보임, 앉으면 책상이 가림)
    if (moving || a.state === 'done') {
      rect(x + 2, y + 13, 2, 3 + (moving && f ? -1 : 0), C.leg);
      rect(x + 6, y + 13, 2, 3 + (moving && !f ? -1 : 0), C.leg);
    }
    if (a.state === 'done' && !moving) { rect(x + 9, y + 9, 3, 3, '#f4f4f4'); rect(x + 10, y + 10, 1, 1, '#a46422'); }
  }

  function step(dt) {
    for (const a of agents.values()) {
      const dx = a.tx - a.x, dy = a.ty - a.y, d = Math.hypot(dx, dy);
      const sp = 50 * dt;
      if (d <= sp) { a.x = a.tx; a.y = a.ty; } else { a.x += dx / d * sp; a.y += dy / d * sp; }
    }
  }

  function fit() {
    const scale = Math.max(1, Math.floor((view.parentElement.clientWidth * devicePixelRatio) / W));
    if (view.width !== W * scale) { view.width = W * scale; view.height = H * scale; }
    return scale;
  }

  function render(t) {
    drawRoom(t);
    const list = [...agents.values()].filter(a => a.present);
    const deskStates = new Map(list.map(a => [a.desk, a]));
    for (let i = 0; i < Math.max(5, roles.length); i++) {
      const a = deskStates.get(i);
      const atDesk = a && Math.abs(a.x - a.tx) < 0.5 && a.state !== 'done';
      drawDesk(i, atDesk ? a.state : 'idle');
    }
    // 앉은 사람은 책상 뒤(위쪽)에 있으므로 책상 다음에 그리고, 책상 앞판을 다시 덮는다
    list.sort((p, q) => p.y - q.y);
    for (const a of list) {
      drawPerson(a, t);
      const seated = a.state !== 'done' && Math.abs(a.x - a.tx) + Math.abs(a.y - a.ty) < 0.5;
      if (seated) { const [dx, dy] = DESKS[a.desk % DESKS.length]; rect(dx, dy, 40, 10, C.desk); rect(dx, dy, 40, 3, C.deskTop); }
    }

    const s = fit();
    v.imageSmoothingEnabled = false;
    v.drawImage(world, 0, 0, W * s, H * s);

    // 글자는 고해상도 레이어에
    v.textAlign = 'center';
    v.fillStyle = '#1a1c2c';
    v.font = `700 ${5 * s}px system-ui, sans-serif`;
    v.fillText(fitText(board, 56 * s, v), 48 * s, 24 * s);
    v.font = `${3.6 * s}px system-ui, sans-serif`;
    v.fillStyle = '#566c86';
    v.fillText('오늘의 목표', 48 * s, 33 * s);

    for (const a of list) {
      const x = a.x * s, y = (a.y - 16) * s;
      v.font = `700 ${4 * s}px system-ui, sans-serif`;
      const name = a.role;
      const w = v.measureText(name).width + 3 * s;
      v.fillStyle = 'rgba(26,28,44,.85)';
      v.fillRect(x - w / 2, y + 17 * s, w, 5 * s);
      v.fillStyle = '#f4f4f4';
      v.fillText(name, x, y + 21 * s);
      if (a.state !== 'idle') {
        const label = `${BUBBLE[a.state] || ''} ${LABEL[a.state] || ''}`;
        v.font = `${3.8 * s}px system-ui, sans-serif`;
        const bw = v.measureText(label).width + 4 * s;
        v.fillStyle = '#f4f4f4';
        roundRect(v, x - bw / 2, y - 4 * s, bw, 6.5 * s, 2 * s);
        v.fillStyle = '#1a1c2c';
        v.fillText(label, x, y + 0.8 * s);
      }
    }
  }

  function fitText(text, max, ctx) {
    if (ctx.measureText(text).width <= max) return text;
    while (text.length > 1 && ctx.measureText(text + '…').width > max) text = text.slice(0, -1);
    return text + '…';
  }
  function roundRect(ctx, x, y, w, h, r) { ctx.beginPath(); ctx.roundRect(x, y, w, h, r); ctx.fill(); }

  // ---------- 기록·통계 ----------
  const log = document.getElementById('log');
  function addLog(ev) {
    const s = ev.event === 'Board' ? null : stateFor(ev);
    if (ev.event !== 'Board' && ev.event !== 'Assign' && !s) return;
    const li = document.createElement('li');
    const time = new Date(ev.ts).toLocaleTimeString('ko-KR', { hour12: false });
    const what = ev.event === 'Assign' ? ev.detail : ev.event === 'Board' ? `목표: ${ev.detail}` : `${LABEL[s]}${ev.tool ? ` · ${ev.tool}` : ''}${ev.detail ? ` · ${ev.detail}` : ''}`;
    const r = roles.find(x => x.name === ev.role);
    li.innerHTML = `<span class="t"></span><span class="who"></span> <span class="w"></span>`;
    li.querySelector('.t').textContent = time;
    li.querySelector('.who').textContent = ev.role;
    li.querySelector('.who').style.color = r ? r.shirt : '#f4f4f4';
    li.querySelector('.w').textContent = what;
    log.prepend(li);
    while (log.children.length > 300) log.lastChild.remove();
  }

  function renderStats(rows) {
    const tb = document.querySelector('#stats tbody');
    tb.innerHTML = '';
    for (const r of rows) {
      const tr = document.createElement('tr');
      for (const k of ['role', 'tool_calls', 'edits', 'reads', 'commands']) {
        const td = document.createElement('td'); td.textContent = r[k] ?? 0; tr.appendChild(td);
      }
      tb.appendChild(tr);
    }
  }
  function statsFrom(events) {
    const m = new Map();
    for (const e of events) {
      if (e.event !== 'PreToolUse') continue;
      const r = m.get(e.role) || { role: e.role, tool_calls: 0, edits: 0, reads: 0, commands: 0 };
      r.tool_calls++;
      if (/^(Edit|Write|MultiEdit)$/.test(e.tool)) r.edits++;
      if (/^(Read|Grep|Glob)$/.test(e.tool)) r.reads++;
      if (e.tool === 'Bash') r.commands++;
      m.set(e.role, r);
    }
    return [...m.values()];
  }

  // ---------- 시작 ----------
  let last = performance.now();
  function loop(now) {
    step(Math.min(0.1, (now - last) / 1000));
    last = now;
    render(now);
    requestAnimationFrame(loop);
  }

  async function startReplay(events) {
    const seen = [];
    for (let i = 0; i < events.length; i++) {
      const ev = events[i];
      apply(ev, false); addLog(ev); seen.push(ev);
      renderStats(statsFrom(seen));
      const next = events[i + 1];
      if (next) await new Promise(r => setTimeout(r, Math.min(3000, Math.max(120, next.ts - ev.ts)) / speed));
    }
  }

  async function start() {
    if (embedded) {
      roles = embedded.roles;
      requestAnimationFrame(loop);
      for (;;) { agents.clear(); log.innerHTML = ''; await startReplay(embedded.events); await new Promise(r => setTimeout(r, 4000)); }
    }
    roles = await (await fetch('/api/roles')).json();
    const events = await (await fetch('/api/events')).json();
    requestAnimationFrame(loop);
    if (replay) return startReplay(events);
    for (const ev of events) { apply(ev, true); addLog(ev); }
    renderStats(statsFrom(events));
    let pending = null;
    const es = new EventSource('/stream');
    es.onmessage = m => {
      const ev = JSON.parse(m.data);
      if (!roles.find(r => r.name === ev.role)) fetch('/api/roles').then(r => r.json()).then(x => { roles = x; });
      apply(ev, false); addLog(ev);
      clearTimeout(pending);
      pending = setTimeout(() => fetch('/api/stats').then(r => r.json()).then(renderStats), 300);
    };
  }
  start();
})();
