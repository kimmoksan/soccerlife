# soccerlife (가제)

축구 감독 커리어 + 인생 시뮬. 3인칭 카툰풍 세미 오픈월드. Godot 4.7.

## 실행
Godot 4.7로 이 폴더를 열고 F5. 또는:

    godot --path .

## 조작
- WASD / 방향키: 이동, Shift: 달리기
- 마우스: 시점 회전, 휠: 줌, ESC: 커서 풀기 (클릭하면 다시 잠김)
- E: 장소 들어가기
  - 집: 하루 넘기기 (월요일 주급 입금)
  - 훈련장: 하루 1번 훈련 → 이번 주 컨디션 +2
  - 경기장: 토요일 경기 (전술 선택), 평일엔 다음 경기·순위표
  - 기자회견장: 경기 후 질문에 답하기 → 언론·이사회 관계
- 대화창: 1~3 숫자키 또는 클릭, ESC 닫기

## 스타일 비교
    godot --path . -- --style=sd      # 기본
    godot --path . -- --style=comic

| SD | 코믹 잉크 |
|---|---|
| ![](docs/style-sd.png) | ![](docs/style-comic.png) |

## 테스트
    godot --headless --path . --script res://tests/test_career.gd

## 지금 상태 (프로토타입)
- 3인칭 어깨 너머 카메라(벽에 닿으면 당겨짐), 카툰 셰이딩 + 외곽선 (`shaders/`)
- 도시 1개: 집 / 훈련장 / 경기장 / 기자회견장, 임시 도형 + SD 캐릭터
- 가상 8팀 리그, 14라운드, 연봉 3억 · 승리 수당 · 이사회 신뢰 · 언론 관계 (`scripts/career.gd`)
- 3D 모델은 추후 Tripo로 교체
