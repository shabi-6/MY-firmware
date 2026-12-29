#!/bin/sh
# 连通性探针：每 5 分钟一次，失败才写日志
LOG=/root/netwatch.log
ST=/tmp/.net_fail
LIMIT=500

f=$(cat "$ST" 2>/dev/null)
[ -z "$f" ] && f=0

if ping -c 3 -W 2 223.5.5.5 >/dev/null 2>&1; then
  if [ "$f" -ge 2 ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') RECOVER $f" >> "$LOG"
  fi
  echo 0 > "$ST"
else
  f=$((f+1))
  echo "$f" > "$ST"
  echo "$(date '+%Y-%m-%d %H:%M:%S') FAIL $f" >> "$LOG"
fi

# 超过 500 行只留最近的
if [ -f "$LOG" ]; then
  n=$(wc -l < "$LOG")
  if [ "$n" -gt "$LIMIT" ]; then
    tail -n "$LIMIT" "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
  fi
fi