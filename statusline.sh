#!/bin/bash
# Claude Code Context Guard — Statusline Script
# Shows model, cumulative tokens, context window %, rate limit %, and reset timer
# Context % escalates visually: normal → 🟡 warning (70%) → 🔴 critical (85%)

data=$(cat)
state="$HOME/.claude/.token-state"
model=$(echo "$data" | jq -r '.model.display_name // .model.id // "unknown"')
session_id=$(echo "$data" | jq -r '.session_id // "unknown"')
has_usage=$(echo "$data" | jq -r '.context_window.current_usage // empty')

# Rate limit (5h window)
reset_at=$(echo "$data" | jq -r '.rate_limits.five_hour.resets_at // 0')
rate_pct=$(echo "$data" | jq -r '.rate_limits.five_hour.used_percentage // 0')
now=$(date +%s)
if [ "$reset_at" -gt "$now" ] 2>/dev/null; then
  diff=$((reset_at - now))
  hrs=$((diff / 3600))
  mins=$(( (diff % 3600) / 60 ))
  reset_str="${hrs}h${mins}m"
else
  reset_str="--"
fi

# Context window usage (how close to compaction)
# Set this to match your autoCompactWindow in settings.json
compact_limit=150000
ctx_used=$(echo "$data" | jq -r '.context_window.current_context_tokens // 0')
if [ "$ctx_used" -gt 0 ] 2>/dev/null; then
  ctx_pct=$((ctx_used * 100 / compact_limit))
else
  ctx_pct=$(echo "$data" | jq -r '.context_window.used_percentage // 0')
fi

# Compaction warning tier
get_ctx_label() {
  local pct=$1
  if [ "$pct" -ge 85 ]; then
    echo "🔴 COMPACT NOW ${pct}%"
  elif [ "$pct" -ge 70 ]; then
    echo "🟡 window ${pct}%"
  else
    echo "window ${pct}%"
  fi
}

# Read saved state
saved_session="" saved_tokens=0 saved_base=0
if [ -f "$state" ]; then
  saved_session=$(sed -n '1p' "$state")
  saved_tokens=$(sed -n '2p' "$state")
  saved_base=$(sed -n '3p' "$state")
  saved_tokens=${saved_tokens:-0}
  saved_base=${saved_base:-0}
fi

if [ -z "$has_usage" ]; then
  ctx_label=$(get_ctx_label "$ctx_pct")
  echo "${model} | ${saved_tokens} tk | ${ctx_label} | used ${rate_pct}% | resets ${reset_str}"
  exit 0
fi

cache_read=$(echo "$data" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')
cache_create=$(echo "$data" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
input=$(echo "$data" | jq -r '.context_window.current_usage.input_tokens // 0')
this_session=$((cache_read + cache_create + input))

if [ "$session_id" = "$saved_session" ]; then
  base=$saved_base
else
  base=$saved_tokens
fi

total=$((base + this_session))

printf '%s\n%s\n%s\n' "$session_id" "$total" "$base" > "${state}.tmp" && mv "${state}.tmp" "$state"

ctx_label=$(get_ctx_label "$ctx_pct")
echo "${model} | ${total} tk | ${ctx_label} | used ${rate_pct}% | resets ${reset_str}"
