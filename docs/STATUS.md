# 현황 · 이어서 작업하기

> 마지막 갱신 2026-12-03. 다른 컴퓨터에서 이어 작업할 때 이 문서부터 읽는다.

## 문서
| 문서 | 내용 |
|---|---|
| `docs/SPEC.md` | 기획명세서. ✅ = 사용자와 확정한 항목 |
| `docs/TACTICS.md` | 전술 리서치와 전술 프레임 설계 (역할·트리거·22명 시뮬 구조) |
| `docs/PLAYERS.md` | 선수 시스템 설계 (능력치·피로·성장·이적·성격) — 확정판 작업 중 |
| `docs/OPENSOURCE.md` | Godot 오픈소스 조사·추천 (지금 넣을 것 / 기능 만들 때 / 보류) |

## 코드 현황
- `scripts/main.gd`: 진입점, HUD·대화창, 장소 상호작용
- `scripts/city.gd`: 도시 생성 (도로 격자·구역별 건물·소품·행인 14명, MultiMesh)
- `scripts/career.gd` · `season.gd` · `competition.gd` · `world_db.gd`: 유럽풍 가상 8개국 × 1·2부 12팀(192팀), 승강, 오로라 컵/메리디안 컵, 국내 컵, 명성·경질·제의, 여름 휴식기·이적 창
- `scripts/player.gd`: 3인칭 이동 / `shaders/`: 툰·외곽선·잉크
- 3D는 전부 임시 도형. 모델은 Tripo GLB로 교체 예정 (SPEC 5장 규칙)

## 실행 · 확인
- Godot **4.7** 설치 후 이 폴더를 열고 F5
- 테스트: `godot --headless --path . --script res://tests/test_career.gd` → `career tests: OK`, `test_city.gd` → `city tests: OK`
- 캡처: `godot --path . --position -10000,-10000 -- --style=sd --spawn=x,z --look=x,z --capture --out=경로.png`

## 다음 할 일
1. `PLAYERS.md` 확정 → `TACTICS.md` 능력치·역할 가중치 맞추기
2. 오픈소스 "지금 바로" 적용: Jolt 물리 전환, 디버그 툴
3. 선수 데이터 구현 (`player_db.gd`, 약 7,000명) → 팀 전력을 선수에서 계산
4. 경기 3D 시뮬 (LimboAI, TACTICS.md 구현 순서)
5. 도시: 팀별 도시 베이스 생성, 실내, 차량
6. 인생 시뮬(소비·평판·스트레스), 감독 생성 화면

## 아직 미정
- 소리치기 입력 방식 (휠 / 숫자키 / 둘 다)
- 도시 구역·크기, 실내 전환 방식, 차 조작감
- 하는 것(외식·여행·취미·파티)의 구체 플레이
