# 픽셀 오피스

Claude Code 에이전트의 작업 상태를 픽셀 아트 사무실로 보여준다. 데모: 4인 팀(기획·개발·아트·QA)이 간단한 게임을 만든다.

```
Claude Code 훅 → hooks/emit.sh → server.mjs (SQLite 저장) → SSE → 브라우저 캔버스
```

## 실행 (Node 22+, jq, curl)

```bash
node server.mjs            # http://localhost:4321
./team/run-team.sh         # 게임 팀 출근 (헤드리스 claude 4번 실행)
```

- 이 폴더를 Claude로 열면 `.claude/settings.json` 훅 때문에 그 세션도 '나'로 사무실에 나온다.
- 역할 이름은 `OFFICE_ROLE` 환경변수.
- 훅은 도구 이름, 파일 이름, 명령 첫 단어만 보낸다. 파일 내용·명령 전문은 안 보낸다.

## 캐릭터 동작

| 이벤트 | 동작 |
|---|---|
| Edit/Write | 작성 중 (타이핑) |
| Read/Grep/Glob | 읽는 중 |
| Bash | 명령 실행 |
| WebSearch/WebFetch/MCP | 검색 중 |
| Agent/Task, 팀장 지시 | 지시 중 |
| Notification | 확인 필요 (손 들기) |
| Stop | 휴식 (소파로 이동, 커피) |

## 구조

- `server.mjs`: HTTP + SSE + `node:sqlite` (테이블: roles, sessions, events)
- `public/`: 캔버스 화면 (320×200, 정수배 확대), 작업 기록, 역할별 통계, 다시보기(`/?replay=1&speed=4`)
- `hooks/`: 훅 스크립트, 헤드리스용 훅 설정
- `team/run-team.sh`: 팀장 역할, 순서대로 일을 맡김
- `game/`: 팀이 만든 게임 (`/game/`)
