#!/usr/bin/env bash
# Claude Code 훅 → 픽셀 오피스 서버로 이벤트 전송.
# 파일 내용·명령 전문은 보내지 않는다. 도구 이름, 파일 이름, 명령 첫 단어만.
# 서버가 꺼져 있어도 Claude 작업을 막지 않도록 백그라운드로 보내고 바로 끝낸다.
OFFICE_URL="${OFFICE_URL:-http://localhost:4321}"
ROLE="${OFFICE_ROLE:-나}"

payload=$(jq -c --arg role "$ROLE" '{
  role: $role,
  session_id: .session_id,
  event: .hook_event_name,
  tool: (.tool_name // .agent_type // null),
  detail: (
    if .tool_input.file_path then (.tool_input.file_path | split("/") | last)
    elif .tool_input.command then (.tool_input.command | split(" ") | first)
    elif .tool_input.pattern then .tool_input.pattern
    elif .tool_input.description then .tool_input.description
    else null end
  )
}' 2>/dev/null) || exit 0

curl -s -m 1 -X POST -H 'content-type: application/json' -d "$payload" "$OFFICE_URL/events" >/dev/null 2>&1 &
exit 0
