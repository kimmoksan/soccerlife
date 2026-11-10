// QA 스크립트: index.html 을 실제 Chromium 으로 열고 흐름을 검사한다.
const path = require('path');
const { chromium } = require('playwright');

const URL = 'file://' + path.resolve(__dirname, '..', 'index.html');
const OUT = __dirname;
const results = [];
function check(name, ok, detail) {
  results.push({ name, ok: !!ok, detail: detail || '' });
  console.log((ok ? 'PASS' : 'FAIL') + ' - ' + name + (detail ? ' (' + detail + ')' : ''));
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// fillText 호출을 가로채 HUD 점수/시간과 결과 문구를 페이지 밖에서 읽는다 (게임 내부 상태 접근 없음)
const HOOK = `
(() => {
  window.__px = null;
  const origDI = CanvasRenderingContext2D.prototype.drawImage;
  CanvasRenderingContext2D.prototype.drawImage = function (img, ...a) {
    if (img && img.width === 24 && img.height === 32 && a.length === 2) window.__px = a[0];
    return origDI.call(this, img, ...a);
  };
  window.__score = null; window.__left = null; window.__result = null; window.__inTitle = false;
  const orig = CanvasRenderingContext2D.prototype.fillText;
  CanvasRenderingContext2D.prototype.fillText = function (t, ...a) {
    const s = String(t);
    if (s.startsWith('점수 ')) window.__score = parseInt(s.slice(3), 10);
    else if (s.startsWith('남은 시간 ')) { window.__left = parseInt(s.slice(5), 10); window.__result = null; }
    else if (s === '야근 확정' || s === '퇴근 성공!') window.__result = s;
    else if (s === '야근 탈출 1분') window.__inTitle = true;
    return orig.call(this, t, ...a);
  };
})();`;

async function readState(page) {
  return page.evaluate(() => ({ score: window.__score, left: window.__left, result: window.__result }));
}

(async () => {
  const browser = await chromium.launch({ args: ['--no-sandbox'] });
  const errors = [];

  // ---------- 모바일 크기 (390x844) 흐름 ----------
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 } });
  await ctx.addInitScript(HOOK);
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') errors.push('console.' + m.type() + ': ' + m.text()); });
  page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
  await page.goto(URL);
  await sleep(500);

  // 레이아웃: 가로 스크롤 / 캔버스 잘림
  const layout = await page.evaluate(() => {
    const r = document.getElementById('c').getBoundingClientRect();
    return {
      left: r.left, right: r.right, top: r.top, bottom: r.bottom,
      vw: document.documentElement.clientWidth, vh: document.documentElement.clientHeight,
      sw: document.documentElement.scrollWidth, sh: document.documentElement.scrollHeight
    };
  });
  check('모바일 390px: 캔버스가 화면 안에 들어옴',
    layout.left >= 0 && layout.right <= layout.vw && layout.top >= 0 && layout.bottom <= layout.vh,
    JSON.stringify(layout));
  check('모바일 390px: 가로 스크롤 없음', layout.sw <= layout.vw, 'scrollWidth=' + layout.sw + ' vw=' + layout.vw);

  await page.screenshot({ path: path.join(OUT, 'start.png') });
  // 프레임레이트 (rAF 호출 수)
  const fps = await page.evaluate(() => new Promise((res) => {
    let n = 0; const t = performance.now();
    const f = () => { n++; if (performance.now() - t < 2000) requestAnimationFrame(f); else res(n / ((performance.now() - t) / 1000)); };
    requestAnimationFrame(f);
  }));
  check('프레임레이트 55fps 이상', fps >= 55, 'fps=' + fps.toFixed(1));
  check('시작 화면 표시', await page.evaluate(() => window.__inTitle));

  // 시작
  await page.keyboard.press('Space');
  await sleep(300);
  let st = await readState(page);
  check('스페이스로 시작 → 플레이 HUD 표시', st.left !== null && st.score !== null, JSON.stringify(st));

  // 대시: 0.2초 동안 600px/s → 약 120px 이동, 쿨타임 중 재입력 무시
  const px = () => page.evaluate(() => window.__px);
  await sleep(200);
  const d0 = await px();
  await page.keyboard.press('Space');
  await sleep(400);
  const d1 = await px();
  const dashDist = d1 - d0;
  check('대시 이동량 ≈ 120px (0.2초 × 600px/s)', dashDist >= 115 && dashDist <= 125, 'dist=' + dashDist);
  await page.keyboard.press('Space');
  await sleep(100);
  const d2 = await px();
  check('대시 쿨타임 중 재입력 무시', d2 - d1 === 0, 'delta=' + (d2 - d1));

  // 조작: 좌우 이동 + 대시
  await page.keyboard.down('ArrowLeft'); await sleep(600); await page.keyboard.up('ArrowLeft');
  await page.keyboard.down('ArrowRight'); await sleep(600); await page.keyboard.up('ArrowRight');
  await page.keyboard.press('Space');
  await sleep(100);
  await page.screenshot({ path: path.join(OUT, 'play.png') });

  // 점수 변화 확인: 살짝씩 움직이며 점수가 오를 때까지 최대 25초
  let scored = false, maxScore = 0;
  const t0 = Date.now();
  while (Date.now() - t0 < 25000 && !scored) {
    await page.keyboard.down('ArrowLeft'); await sleep(250); await page.keyboard.up('ArrowLeft');
    await page.keyboard.down('ArrowRight'); await sleep(250); await page.keyboard.up('ArrowRight');
    st = await readState(page);
    if (st.score > 0) scored = true;
    if (st.score > maxScore) maxScore = st.score;
    if (st.result) break;
  }
  check('조작 중 점수 변화 (0 초과)', scored, 'score=' + st.score + ' left=' + st.left);

  // 게임 오버 대기 (가만히 있어도 상사에 맞으면 종료). 최대 80초, 60초 도달 시 퇴근 성공으로 종료
  let result = null;
  const t1 = Date.now();
  while (Date.now() - t1 < 80000) {
    st = await readState(page);
    if (st.result) { result = st.result; break; }
    await sleep(200);
  }
  check('게임 종료 (야근 확정 또는 퇴근 성공 화면)', !!result, 'result=' + result + ' score=' + st.score + ' left=' + st.left);
  await sleep(800);
  await page.screenshot({ path: path.join(OUT, 'gameover.png') });

  // 다시 하기 (스페이스)
  await page.keyboard.press('Space');
  await sleep(300);
  st = await readState(page);
  check('다시 하기(스페이스) → 새 판 시작 (60초, 점수 0)', st.left === 60 && st.score === 0, JSON.stringify(st));
  await ctx.close();

  // ---------- 모바일 터치 흐름 ----------
  const tctx = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true });
  await tctx.addInitScript(HOOK);
  const tp = await tctx.newPage();
  tp.on('pageerror', (e) => errors.push('touch pageerror: ' + e.message));
  tp.on('console', (m) => { if (m.type() === 'error') errors.push('touch console.error: ' + m.text()); });
  await tp.goto(URL);
  await sleep(400);
  const box = await tp.locator('#c').boundingBox();
  const s = box.width / 360;
  // 시작 버튼 (논리 좌표 180, 374)
  await tp.touchscreen.tap(box.x + 180 * s, box.y + 374 * s);
  await sleep(300);
  st = await readState(tp);
  check('터치: 시작 버튼 탭 → 플레이', st.left !== null, JSON.stringify(st));
  // 대시 버튼 탭 (논리 좌표 287, 602) 후 쿨타임 확인은 생략, 탭 자체가 에러 없이 동작하는지만 확인
  await tp.touchscreen.tap(box.x + 287 * s, box.y + 602 * s);
  await sleep(300);
  st = await readState(tp);
  check('터치: 대시 버튼 탭 후 플레이 유지', st.left !== null && st.result === null, JSON.stringify(st));
  await tctx.close();

  await browser.close();

  const uniq = [...new Set(errors)];
  check('콘솔/페이지 에러 없음', uniq.length === 0, uniq.join(' | ') || 'none');

  const failed = results.filter((r) => !r.ok).length;
  console.log('\n' + (results.length - failed) + '/' + results.length + ' 통과');
  process.exit(failed ? 1 : 0);
})().catch((e) => { console.error('TEST CRASH', e); process.exit(2); });
