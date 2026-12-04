# 도시 시스템 (구현 메모)

> 기획은 `SPEC.md` 4.5. 이 문서는 코드 구조·사용법·성능. 2026-12-04 첫 버전.

## 구조
| 파일 | 하는 일 |
|---|---|
| `scripts/city_defs.gd` | **도시 정의 데이터**. 손으로 쓴 정의(`HAND`, 지금은 임시 기준 도시 리스본 1개) + 없으면 도시 이름 해시로 자동 정의. 구역 스타일(`ZONES`), 나라별 좌측통행·벌금·지붕색(`COUNTRY`) |
| `scripts/city_gen.gd` | 정의 → 배치(노드 없음). 큰길이 도시를 cell 로 나누고, cell 마다 구역 규칙대로 작은 길. 길 그래프(노드·간선, AStar3D), 블록, 건물 부지, 랜드마크, 물, 128m 청크 색인 |
| `scripts/city.gd` | 그리기·스트리밍·행인·차 타기·법규·빠른 이동·실내 연결. `CityScript.new().build(main)` 그대로 |
| `scripts/traffic.gd` | NPC 교통: 차선 그래프, 신호등, 시간대별 차량 수, 경기 날 경기장 주변 혼잡 |
| `scripts/car.gd` | 내 차 (엔진 내장 `VehicleBody3D`, 후륜구동, 속도 따라 조향각 감소) |
| `scripts/interiors.gd` | 실내: 가게 심리스(1층을 빈 방으로) / 그 밖 페이드(도시 밖에 방 생성). 가구는 템플릿 데이터 |

## 도시 정의 (한 도시 = Dictionary 하나)
`city_defs.gd` 맨 위 주석에 키 설명. 요점:
- `avenues_x/z`: 큰길 위치 → 도시 뼈대. **0 은 필수**(main.PLACES 가 원점 큰길에 붙어 있음)
- `districts`: 구역마다 `zone`(downtown·shop·oldtown·apartment·house·villa·industrial), 작은 길 간격 `street`, 길 폭 `rh`, 차 통행 `cars`
- `water` + `bridges`: 강·바다(cell 단위), 다리
- `parks`, `plazas`, `landmarks`(경기장·성당·탑·시장…, `kind:"stadium"` = 구단 경기장)
- 새 도시 손 정의 = `HAND` 에 항목 하나 추가. 구조는 그대로, 특징만 데이터로.

## 성능 방식
- **항상 로드(원경)**: 땅·물·길·인도·건물 몸통·지붕·랜드마크를 256m 타일 MultiMesh 로 (인스턴스 색 → 머티리얼 1개). 버퍼를 한 번에 채움(`Batch`).
- **근처만(청크 128m, 300m 안 로드 / 400m 밖 해제, 프레임당 1청크)**: 창문·간판·글씨(60m)·가로수·가로등·벤치·주차 차·충돌·오클루더(`ArrayOccluder3D`).
- **가게 실내**: 55m 안 가게만 1층을 빈 방으로 바꿈(원경 1층 인스턴스는 숨김).
- `visibility_range_end` 로 디테일 거리 컷, 그림자 80m, 오클루전 컬링 켬(`project.godot`).
- 셰이더: `toon.gdshader` `use_color`(MultiMesh 색), `outline.gdshader` `box`(늘린 박스도 외곽선 두께 일정)·`use_color`.

## 측정 (리스본 임시안, RTX 5060 Laptop, vsync 끔, 1600×900)
| 항목 | 값 |
|---|---|
| 도시 | 2.6km, 건물 18,152 · 길 간선 2,628 · 교차로 1,408 · 신호등 수백 |
| 로드 | 약 0.4초 (생성 0.11s, 원경 0.12s, 근처 16청크 0.11s), 청크 하나 최대 14ms |
| FPS (큰길 15m/s 30초 이동) | 평균 462, 하위 5% 330, 최저 41(순간 1프레임) |
| 드로우콜 최대 | 1,248 |
| 메모리 | static 219MB, 비디오 332MB |
측정: `godot --path . --position -10000,-10000 -- --spawn=-3,380 --perf --perf-out=결과.txt`

## 조작 · 훅
- `F` 차 타기/내리기, `T` 빠른 이동(택시·대중교통·기사 차), `E` 문 들어가기·가게 둘러보기·나가기
- 신호: `incident(kind, fine, info)` (speeding·red_light·accident·pedestrian), `traveled(mode, minutes, cost)`, `entered(kind, info)` — 돈·시간·평판 반영은 인생 시뮬 쪽에서 연결 (지금은 토스트만)
- `city.hour`(시간대 교통·행인), `city.matchday`(career 에서 자동), `city.chauffeur`(기사 차 잠금 해제)
- 구단을 옮기면 그 구단 도시로 자동 이사(페이드 후 재생성)
- 캡처 모드: `--city-cap=drive|shop|house`, `--city=도시명`, `--hour=18`

## 남은 일 (shortcut 주석으로 표시)
- 기준 도시 확정 후 그 도시 손 정의 다듬기, 지형 높이(언덕) 없음
- 길은 축 정렬 직선만 (곡선·사선은 godot-road-generator 검토)
- 교차로 안 양보 규칙·차선 변경 없음, 행인은 길을 안 건넘
- 벌금·요금·시간은 신호만, 시민이 감독 알아보기 미구현
- 실내 템플릿 3종(집·사무실·창고) + 가게 1종, 임시 도형
