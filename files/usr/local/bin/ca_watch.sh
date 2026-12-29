#!/bin/sh
# 载波聚合掉载监控（每10分钟）
ST=/root/.ca_state
LOG=/root/ca_events.log
T=$(python3 /usr/local/bin/ca_info.py 2>/dev/null)
L=$(echo "$T" | cut -f1)
B=$(echo "$T" | cut -f2)
case "$L" in ''|未知|无服务) exit 0;; esac
CC=$(echo "$L" | sed -n 's/^\([0-9]*\)CC.*/\1/p')
[ -z "$CC" ] && exit 0
OLD=$(cat "$ST" 2>/dev/null)
[ -z "$OLD" ] && { echo "$CC" > "$ST"; exit 0; }
[ "$CC" = "$OLD" ] && exit 0
sleep 30
T2=$(python3 /usr/local/bin/ca_info.py 2>/dev/null)
L2=$(echo "$T2" | cut -f1)
CC2=$(echo "$L2" | sed -n 's/^\([0-9]*\)CC.*/\1/p')
[ "$CC2" = "$CC" ] || exit 0
NOW=$(date '+%m-%d %H:%M')
echo "$NOW $OLD->$CC ($L2)" >> "$LOG"
BODY=/tmp/.camsg
if [ "$CC" -lt "$OLD" ]; then
  {
    printf '## 📶 载波聚合掉载\n'
    printf '时间 **%s**\n' "$NOW"
    printf '载波 **%sCC → %sCC**（%s）\n' "$OLD" "$CC" "$L2"
    printf '\n当前聚合带宽 **%s MHz**。若持续多时，可检查机器位置/朝向，或关注基站是否降配。\n' "$B"
  } > "$BODY"
else
  {
    printf '## ✅ 载波聚合恢复\n'
    printf '时间 **%s**\n' "$NOW"
    printf '载波 **%sCC → %sCC**（%s）\n' "$OLD" "$CC" "$L2"
  } > "$BODY"
fi
if [ -n "$CA_DRY" ]; then cat "$BODY"; exit 0; fi
/usr/local/bin/wpush.sh "$BODY"
echo "$CC" > "$ST"
