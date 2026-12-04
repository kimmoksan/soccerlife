# 현황 · 이어서 작업하기

> 마지막 갱신 2026-12-04. 다른 컴퓨터에서 이어 작업할 때 이 문서부터 읽는다.

## 작업 방식 (사용자와 합의한 규칙)
- 사용자와는 **한국어 반말**로 대화한다.
- 기획은 **혼자 확정하지 않는다.** 선택지와 추천을 내고 사용자와 같이 정한다. 확정 항목은 `docs/SPEC.md`에 ✅로 표시한다.
- 나라·도시는 실제 이름을 쓴다. 리그·대회·구단·선수·브랜드 이름과 엠블럼은 전부 가상이고, 실제 이름 짓는 방식이나 색 조합을 그대로 따라 하지 않는다.
- UX 원칙: 만드는 쪽은 힘들어도 **유저는 보기 편하게** (기본 화면은 간단하게, 누르면 디테일).
- 개발 원칙: 검증된 오픈소스를 적극 쓰고(`docs/OPENSOURCE.md`, 라이선스 확인), 성능·최적화를 중시한다.
- **GPT 협업**: 모션·디자인처럼 GPT가 더 잘하는 작업은 Codex 플러그인(ChatGPT 로그인)으로 GPT와 같이 한다. OpenAI API는 안 씀. 모델은 난이도에 맞춰 Claude가 고름(쉬운 일은 가벼운 모델, 어려운 일만 상위 모델). 결과는 Claude가 검토·테스트 후 반영.
- 하위 세션을 쓸 때: 사용자는 총괄 세션에서만 지시한다. 하위 세션은 사용자에게 직접 묻지 않고 질문을 총괄에 보낸다. 총괄이 결과를 확인해서 보고한다.
- 작업이 끝나면 테스트로 확인하고 **main에 병합하고 원격에 푸시까지** 한다. 충돌이나 테스트 실패가 있을 때만 멈추고 보고한다.
- 확인은 헤드리스 테스트(`tests/test_*.gd`)와 캡처로 한다. 게임 창을 사용자 화면에 띄우지 않는다(캡처는 `--position -10000,-10000`, 꼭 필요할 때만).

## 문서
| 문서 | 내용 |
|---|---|
| `docs/SPEC.md` | 기획명세서. ✅ = 사용자와 확정한 항목 |
| `docs/TACTICS.md` | 전술 리서치와 전술 프레임 설계 (역할·트리거·22명 시뮬 구조) |
| `docs/PLAYERS.md` | 선수 시스템 설계 v1.0 (능력치 54개·피로·성장·이적·성격) |
| `docs/CITY.md` | 도시 시스템 구조·정의 데이터·성능 수치·조작 |
| `docs/OPENSOURCE.md` | Godot 오픈소스 조사·추천 (지금 넣을 것 / 기능 만들 때 / 보류) |

## 코드 현황
- `scripts/main.gd`: 진입점, HUD·대화창, 장소 상호작용
- 도시(`docs/CITY.md`): `city_defs.gd`(도시 정의 데이터) → `city_gen.gd`(배치) → `city.gd`(원경 상시 + 128m 청크 스트리밍, 행인, 차·법규, 빠른 이동, 실내 연결) · `traffic.gd`(차선·신호·시간대 교통) · `car.gd`(VehicleBody3D) · `interiors.gd`(가게 심리스·페이드 실내). 기준 도시 **이스탄불**(해협 양안·다리·페리·언덕·바자르·구단 4개), 비교 도시 맨체스터. 도시마다 정체성(지형·길 패턴·곡선·높이·색·대중교통·소품·하늘·옷)이 필수이고, 두 도시 차이 지표를 테스트가 잰다
- `scripts/career.gd` · `season.gd` · `competition.gd` · `world_db.gd`: 실제 8개국(잉글랜드·스페인·독일·이탈리아·프랑스·포르투갈·네덜란드·터키) 실제 도시 × 1·2부 12팀(192팀, 가상 구단명), 승강, 오로라 컵/메리디안 컵, 국내 컵, 명성·경질·제의, 여름 휴식기·이적 창
- `scripts/player.gd`: 3인칭 이동 / `shaders/`: 툰·외곽선·잉크
- `scripts/match/`: 경기 시뮬 코어 1단계 (TACTICS §6) — `match_sim.gd`(고정 60Hz·시드 결정성, 팀 두뇌 3Hz/선수 두뇌 10·4Hz, 공 물리, 조향, 오프사이드·라인아웃·코너·골킥·프리킥·PK, 국면 판정, 앵커+역할 오프셋, 공 소유 판단, xG), `match_influence.gd`(2m 영향 맵), `match_tactics.gd`(프리셋 7개·역할 약 35개 임시), `match_squad.gd`(임시 선수 생성), `match_view.gd` + `scenes/match_view.tscn`(관전·디버그 오버레이)
- `tools/match_lab.gd`: 대량 시뮬 실험실 (전술 A×B×상황×시드 → CSV/JSON)
- 3D는 전부 임시 도형. 모델은 Tripo GLB로 교체 예정 (SPEC 5장 규칙)

## 실행 · 확인
- 커밋 전 포맷: `gdformat scripts tests` (설치 `pip install "gdtoolkit==4.*"`), 린트 `gdlint scripts tests`
- 게임 안 F3: FPS·프레임타임 (godot-debug-menu). 사용 중인 오픈소스는 `docs/THIRD_PARTY.md`
- Godot **4.7** 설치 후 이 폴더를 열고 F5
- 테스트: `godot --headless --path . --script res://tests/test_career.gd` → `career tests: OK`, `test_city.gd` → `city tests: OK`
- 경기 테스트: `test_match.gd` → `match tests: OK` (결정성·골·스로인·오프사이드·90분 성능 상한)
- 실험실: `godot --headless --path . --script res://tools/match_lab.gd -- --seeds=6 --situation=full|corner|goal_kick` → `user://match_lab.json/.csv`
- 경기 관전 캡처: `godot --path . --position -10000,-10000 res://scenes/match_view.tscn -- --skip=120 --capture --out=경로.png` (키 1 영향 맵 / 2 목표 / 3 패스 후보)
- 캡처: `godot --path . --position -10000,-10000 -- --style=sd --spawn=x,z --look=x,z --capture --out=경로.png`

## 다음 할 일
1. ~~`PLAYERS.md` 확정 → `TACTICS.md` 역할 가중치~~ ✅ 완료 (역할 69개 weights, 철학 12개·4축, 쉬운 프리셋 8개)
2. 화폐 표시 설정(€/원/£) — 지금 코드는 원 단위(`world_db.EOK`)
3. 선수 데이터 구현 (`player_db.gd`, 약 7,000명) → 팀 전력을 선수에서 계산
4. 경기 3D 시뮬 (LimboAI, TACTICS.md 구현 순서)
5. 도시: 창 캡처로 이스탄불 모습 확인 → 다른 도시 손 정의 → 방사형·회전 블록 도로(길을 일반 선분으로) 검토 (`docs/CITY.md`)
6. 인생 시뮬(소비·평판·스트레스), 감독 생성 화면

## 아직 미정
- 도시 구역·크기, 실내 전환 방식, 차 조작감
