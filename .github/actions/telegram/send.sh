#!/usr/bin/env bash
# Send a DevSecOps failure message to Telegram, the same message as the gate of scan.yml.
# Environment: TOKEN, CHAT, NEEDS or FAILED, TITLE, DETAILS, REPOSITORY, REF, EVENT, RUN_URL.
# Without TOKEN or CHAT it prints the message and sends nothing.
set -euo pipefail

escape() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }

failed="${FAILED:-}"
if [[ -z "$failed" && -n "${NEEDS:-}" ]]; then
  failed=$(jq -r '[to_entries[] | select(.value.result == "failure" or .value.result == "cancelled")
    | ((.value.outputs // {}) | .problem // .findings // "") as $why
    | .key + (if $why != "" and $why != "0" then " (\($why))" else "" end)]
    | join(", ")' <<< "$NEEDS")
fi

nl=$'\n'
text="🔴 <b>$(escape <<< "$REPOSITORY")</b>: DevSecOps found problems"
text+="$nl$(escape <<< "${TITLE:+$TITLE · }$REF · $EVENT")"
text+="${nl}Failed: $(escape <<< "${failed:-see the run}")"
while IFS= read -r line; do
  if [[ -n "$line" ]]; then
    text+="$nl• $(escape <<< "$line")"
  fi
done <<< "${DETAILS:-}"
text+="$nl<a href=\"$RUN_URL\">Run and reports</a>"

if [[ -z "${TOKEN:-}" || -z "${CHAT:-}" ]]; then
  echo "::notice title=Telegram::No token or chat id, the message is not sent"
  echo "$text"
  exit 0
fi
# The token stays out of the log: curl prints no URL on an error, and GitHub masks secrets.
curl -fsS --retry 3 --max-time 20 -o /dev/null "https://api.telegram.org/bot$TOKEN/sendMessage" \
  --data-urlencode "chat_id=$CHAT" --data-urlencode "text=$text" \
  --data-urlencode "parse_mode=HTML" --data-urlencode 'link_preview_options={"is_disabled":true}'
