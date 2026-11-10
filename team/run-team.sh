#!/usr/bin/env bash
# 게임 만드는 팀: 팀장(이 스크립트)이 기획 → 개발 → 아트 → QA 순서로 헤드리스 Claude에게 일을 맡긴다.
# 각 역할의 도구 사용은 훅으로 픽셀 오피스에 실시간 표시된다.
set -euo pipefail

export OFFICE_HOME="$(cd "$(dirname "$0")/.." && pwd)"
export OFFICE_URL="${OFFICE_URL:-http://localhost:4321}"
MODEL="${TEAM_MODEL:-claude-sonnet-5-5}"
GAME_DIR="$OFFICE_HOME/game"
mkdir -p "$GAME_DIR"

post() { # 역할 이벤트 상세
  jq -cn --arg r "$1" --arg e "$2" --arg d "${3:-}" '{role:$r, event:$e, detail:$d}' |
    curl -s -m 2 -X POST -H 'content-type: application/json' -d @- "$OFFICE_URL/events" >/dev/null || true
}

work() { # 역할 지시문
  local role="$1" prompt="$2"
  post 팀장 Assign "$role에게 일 맡김"
  ( cd "$GAME_DIR" && OFFICE_ROLE="$role" timeout 900 claude -p "$prompt" \
      --model "$MODEL" \
      --settings "$OFFICE_HOME/hooks/office-hooks.json" \
      --permission-mode acceptEdits \
      --allowedTools "Read,Write,Edit,Glob,Grep,Bash" \
      > "$OFFICE_HOME/data/$role.log" 2>&1 ) || echo "$role 실패 (data/$role.log 확인)"
}

COMMON="너는 작은 게임 팀의 한 명이다. 현재 폴더(game/)에서만 작업한다. 결과 파일 말고 다른 설명은 짧게. 한국어로 쓴다."

post 팀장 SessionStart
post 팀장 Board "게임 기획 중"

work 기획 "$COMMON
역할: 기획.
GAME_SPEC.md 를 써라. 조건:
- 브라우저에서 바로 하는 1분짜리 간단한 게임. 테마는 '사무실'.
- 파일 하나(index.html)로 구현 가능, 외부 리소스·라이브러리 없음, 캔버스 사용.
- 키보드(방향키/스페이스)와 터치 둘 다 조작 가능.
- 시작 화면, 점수, 게임 오버, 다시 하기.
내용: 첫 줄은 '# 게임 제목', 한 줄 소개, 조작법, 규칙, 난이도 변화, 화면 구성, 완성 기준 체크리스트. 1페이지 분량."

TITLE=$(head -1 "$GAME_DIR/GAME_SPEC.md" 2>/dev/null | sed 's/^# *//' || true)
post 팀장 Board "${TITLE:-게임} 만드는 중"

work 개발 "$COMMON
역할: 개발.
GAME_SPEC.md 를 읽고 index.html 하나로 게임을 구현해라. 외부 리소스 금지. 캔버스 논리 해상도를 고정하고 화면 크기에 맞게 정수배 확대(image-rendering: pixelated). 모바일 터치 지원. 그래픽은 일단 단순한 사각형이어도 된다. 게임 로직이 기획서 규칙을 다 지키게 해라."

work 아트 "$COMMON
역할: 아트.
index.html 의 그래픽만 픽셀 아트로 다듬어라. 게임 규칙·조작·점수 로직은 바꾸지 마라.
- 16~32색 팔레트 고정. 캐릭터·장애물·배경을 코드로 그린 도트 스프라이트로.
- 시작 화면 타이틀, 게임 오버 화면도 꾸며라.
- 외부 이미지·폰트 금지."

work QA "$COMMON
역할: QA.
index.html 을 실제 브라우저로 검사하고 버그를 고쳐라.
- Playwright 가 설치돼 있다: node 스크립트에서 require('playwright') 의 chromium.launch() 를 쓴다 (설치 명령 실행 금지). 스크립트는 qa/test.cjs 로 저장.
- 확인: 콘솔 에러 없음, 시작 → 조작(키 입력) → 점수 변화 → 게임 오버 → 다시 하기 흐름, 모바일 크기(390x844)에서 화면이 잘리지 않음.
- 스크린샷: qa/start.png, qa/play.png, qa/gameover.png.
- 고친 내용과 남은 문제를 QA.md 에 정리 (체크리스트 형식)."

post 팀장 Board "완성: ${TITLE:-게임}"
post 팀장 Stop
echo "끝. 게임: $GAME_DIR/index.html"
