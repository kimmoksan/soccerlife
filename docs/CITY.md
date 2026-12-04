# 도시 시스템 (구현 메모)

> 기획은 `SPEC.md` 4.5·4.6. 이 문서는 코드 구조·사용법·성능. 2026-12-04 기준: 길을 자유 선분 그래프로 바꾼 판 (휜 격자 → 진짜 굽은 길·방사형 광장·회전 블록).

## 구조
| 파일 | 하는 일 |
|---|---|
| `scripts/city_defs.gd` | **도시 정의 데이터**. 손 정의(`HAND`: 기준 도시 **이스탄불**, 비교 도시 **맨체스터**) + 없으면 도시 이름 해시로 자동 정의. 구역 양식(`ZONES`), 나라별 경향(`COUNTRY`: 좌측통행·벌금·벽·지붕·하늘·랜드마크) |
| `scripts/city_gen.gd` | 정의 → 배치(노드 없음). **자유 선분 평면 그래프**: 물 다각형 → 큰길 꺾은선 → 랜드마크 자리 → 구역(노이즈 보로노이)마다 패턴(grid·organic·radial)·방향대로 작은 길 → 교차점마다 간선 쪼개기. 걷기 그래프(AStar3D) + 대중교통 그래프(페리), 방향 있는 부지(OBB), 언덕 높이, 비교 지표 `metrics()`, 지도 `debug_map()` |
| `scripts/city.gd` | 본체: 길 기준 좌표(`pt`), 스트리밍, 실내 연결, 차·법규, 빠른 이동, 하늘. `CityScript.new().build(main)` 그대로 |
| `scripts/city_far.gd` | 항상 로드: 지형(격자 메시 + 삼각형 충돌, 구역별 바닥색), 물 판, 운하, 다리·주탑·물가 난간, 길·인도·교차로 원판, 공원·광장, 건물 몸통·지붕·랜드마크, 선착장·트램 레일·지하철 입구, 배·트램 |
| `scripts/city_chunk.gd` | 근처 청크: 차선·횡단보도, 창문·간판·글씨, 거리 소품·나무, 골목 노점·내놓은 물건(구시가지·상가), 주차 차, 충돌, 오클루더 |
| `scripts/city_life.gd` | 행인(최대 60명, 구시가지·상가에 몰림, 시간대별 수, 횡단보도 건너기, 감독 알아보기), 페리·트램 왕복 |
| `scripts/city_draw.gd` | 모양 조각: 랜드마크(경기장·사원·바자르·성당·시청·탑), 거리 소품, 다리, 물가 난간 |
| `scripts/city_batch.gd` | MultiMesh 버퍼 채우기 |
| `scripts/traffic.gd` | NPC 교통: 차선 그래프, 신호등(교차로마다 위상 축), 교차로 양보, 행인 앞 정지, 시간대별 차량 수, 경기 날 혼잡 |
| `scripts/car.gd` | 내 차 (엔진 내장 `VehicleBody3D`) |
| `scripts/interiors.gd` | 실내: 가게 심리스 / 그 밖 페이드 |

## 길 그래프 (자유 선분)
- 좌표는 하나(월드). 길 = 간선 `{n0, n1, p0, p1, dir, len, yaw, rh, sw, cars, kind(avenue·street·alley), bridge}`, 방향 아무거나.
- 큰길: 정의의 꺾은선을 36m 로 나눠 노이즈로 굽힘(`identity.curve`). 원점 150m 안·`straight`·짧은 다리는 곧게.
- 구역: 씨앗점 + 노이즈 보로노이(12m 지도) → 경계가 구불구불. 구역마다
  - `grid`: `angle` 만큼 돌린 격자 (`bend` 로 살짝 굽힘 — 맨체스터 외곽)
  - `organic`: 간격 들쭉날쭉 + 굽이침 + 군데군데 끊김 + 막다른 골목(걸어서만)
  - `radial`: 광장 둘레 고리길 + 방사 길(바깥에서 갈라짐)
- 선분을 넣을 때마다 지나는 간선을 교차점에서 쪼갠다(3m 안 노드는 합침). 막다른 끝은 앞 32m 안 길에 잇고, 원점과 안 이어진 조각은 버림.
- 물: 굽이치는 물길(ribbon)·바다(poly) 다각형 → 4m 지도. 큰길은 `bridge` 일 때만 물을 건너고, 26m 이하 좁은 물(운하)은 작은 길도 다리로 건넌다. 못 건너는 물은 땅 위 구간만 남김. 다리 여부는 그래프 완성 뒤 간선마다 다시 잼.
- 부지: 두 갈래 노드를 지나 이어지는 간선 줄(굽은 길 하나)을 따라 양옆에 방향 있는 상자. 길 띠·다른 부지·랜드마크·물·광장과 분리축 검사(배열 해시로 빠르게).
- 근처 길·부지 찾기: `gen.road_near(p, r)`, `gen.lot_has(l, p)`, 청크 색인 `chunk_lots / chunk_roads / chunk_parks / chunk_marks`.

## 도시 정의 (한 도시 = Dictionary 하나)
`city_defs.gd` 맨 위 주석에 키 설명. 요점:
- **`identity`(필수, 빠지면 생성 거부 + 테스트 실패)**: `terrain`(strait·river·canal·hills·coast·flat), `roads`(organic·grid), `curve`, `height_mul`, `palette`(외벽), `roofs`, `transit`(ferry·tram·metro), `props`(거리 소품), `sky`(하늘·지평선·해·안개·해 각도), `clothing`(행인 옷 톤)
- `avenues`: 큰길 꺾은선 `{pts, bridge, straight, tram}`. **원점을 지나는 x=0·z=0 곧은 길 필수**(main.PLACES)
- `districts`: `{at(씨앗점), w, zone, pattern, angle, street, rh, cars, bend, spokes}`
- `water`(ribbon·poly) + `ferries`: 물로 나뉜 지역 연결. 다리는 큰길 `bridge`, 페리는 대중교통 그래프의 뱃길 (해협·강·운하 공통)
- `hills`, `parks`·`plazas`(둥근 `{at, r}`), `landmarks`
- 새 도시 손 정의 = `HAND` 에 항목 하나.

## 도시가 얼마나 다른지 (`gen.metrics()`, 테스트가 확인)
| 지표 | 뜻 | 이스탄불 | 맨체스터 |
|---|---|---|---|
| orient | 길 방향 엔트로피 (한 방향 격자 0 ~ 제각각 1) | 0.97 | 0.53 |
| bend | 두 갈래 노드에서 꺾이는 평균 각(도) | 10.6 | 3.6 |
| four_way | 교차로 중 네 갈래 비율 | 0.64 | 0.92 |
| dead | 막다른 끝 비율 | 0.18 | 0.11 |
| h_mean / h_p90 | 건물 높이 평균 / 상위 10% (m) | 15.4 / 19.6 | 8.0 / 13.2 |
| relief | 높낮이 차 (m) | 69.6 | 0 |
| water | 물 면적 비율 | 0.23 | 0.01 |
| alley | 걸어서만 다니는 골목 비율 | 0.11 | 0 |
- 실루엣 축 6개(교차로 형태·길 굽음/방향·건물 높이·언덕·물·골목/막다른 길) 중 6개가 갈림 (테스트 기준 4개 이상).
- 자동 정의 52개 표본(3개 중 1개): 생김새 조합 22가지, 도시 쌍의 86% 가 실루엣 2축 이상 다름 (기준 60%).
- 지도: 테스트가 `.godot/shots/map_istanbul.png`, `map_manchester.png` 를 만든다(창 없음, 1px = 4m).

## 성능 방식
- **항상 로드(원경)**: 256m 타일 MultiMesh(인스턴스 색 → 머티리얼 1개). 지형은 메시 1개.
- **근처만(청크 128m, 300m 안 로드 / 400m 밖 해제, 프레임당 1청크)**: 디테일·충돌·오클루더.
- **가게 실내**: 55m 안 가게만 1층을 빈 방으로 바꿈.
- `visibility_range_end`, 그림자 80m, 오클루전 컬링.

## 측정
| 항목 | 이스탄불 | 맨체스터 |
|---|---|---|
| 도시 | 3km, 건물 17,426 · 길 17,702 · 교차로 14,326 | 2.4km, 건물 18,964 · 길 6,647 · 교차로 4,391 |
| 로드 | 3.2초 (생성 1.86, 원경 0.98, 근처 17청크 0.16) | 1.9초 (생성 1.0, 원경 0.6, 근처 0.21) |
| 청크 하나 최대 | 19ms | 16ms |
| 원경 인스턴스 | 123,928 | 62,357 |
| GPU FPS (창, 1280x720, 큰길 15m/s 30초) | 평균 434 · 하위 5% 285 · 드로우콜 최대 1,295 (구시가지 밀도 추가 후) | 평균 626 · 하위 5% 540 · 드로우콜 최대 1,337 |
| 메모리 static / 비디오 | 318MB / 271MB | 273MB / 266MB |
- 측정: `powershell -NoProfile -File tools/run_godot.ps1 --path . --position -10000,-10000 --resolution 1280x720 ++ --perf --city=이스탄불 --perf-out=결과.txt` (창은 화면 밖, 끝나면 스스로 종료). min FPS 는 로딩 직후 첫 프레임.
- 생성 시간 대부분은 부지 배치(분리축 검사). shortcut: GDScript 라 이스탄불 1.9초, 더 줄이려면 부지 배치를 C#/GDExtension 으로.

## 조작 · 훅
- `F` 차 타기/내리기, `T` 빠른 이동(택시·대중교통(페리 포함)·기사 차), `E` 문 들어가기·가게 둘러보기·나가기
- 신호: `incident(kind, fine, info)`, `traveled(mode, minutes, cost)`, `entered(kind, info)`, `recognized(info)`(시민이 감독을 알아봄) — 돈·시간·평판 반영은 인생 시뮬 쪽에서
- `city.hour`, `city.matchday`, `city.chauffeur`, `city.fame`(0~1, 알아보는 확률. 음수면 고용 여부로 짐작)
- 교차로 양보: 교차로 안에 옆 방향 차가 있거나, 마주 오는 차와 길이 엇갈리면(우측통행 좌회전) 정지선에서 기다림
- 행인 횡단: 신호 있는 교차로 앞에서 절반 확률로 건넘. 차 신호가 빨강일 때만 출발, 차는 건너는 행인 앞에서 섬
- 실행 옵션: `--city=도시명`, `--hour=18`, `--spawn=x,z`, `--city-cap=drive|shop|house`, `--perf`

## 남은 일 (shortcut 주석으로 표시)
- 큰길 꺾은선은 손으로 적음(자동 도시는 격자 + 대각선 하나). 도로망 자동 성장은 필요해지면
- 굽은 곳(두 갈래 노드) 안쪽은 부지가 조금 비고, 인도는 이음매가 겹치거나 살짝 벌어짐
- 자동 정의 도시는 그 도시 고유 특징을 모름(나라 경향 + 이름 해시)
- 벌금·요금·시간·명성은 신호만
- 실내 템플릿 3종 + 가게 1종, 임시 도형 (Tripo GLB 교체 예정)

## 캡처 (창은 화면 밖, 찍고 바로 종료)
`powershell -NoProfile -File tools/run_godot.ps1 --path . --position -10000,-10000 --resolution 1280x720 ++ --capture --out=경로.png --city=이스탄불 --spawn=x,z --look=x,z --cam=거리,각도`
- PowerShell 이 `--` 를 먹어서 사용자 인자 구분은 `++` 로 쓴다.
- `--spawn` 은 가장 가까운 교차로로 붙고, `--cam` 을 주면 카메라 충돌을 끈다. `--at-ferry`: 첫 선착장에서 배가 막 떠나는 장면.
- 찍은 것(`.godot/shots/`): `cmp_ist`/`cmp_man`(같은 위치·각도), `ist_meydan`(방사형 광장), `ist_bridge`(해협 다리·주탑), `ist_ferry`(선착장·배), `ist_alley`(구시가지 골목), `ist_bazaar`(바자르 돔), `ist_skyline`(사원 첨탑), `ist_slope`(언덕 길), `ist_street`(구시가지 3인칭, 노점·행인), `perf_gpu_ist.txt`/`perf_gpu_man.txt`
