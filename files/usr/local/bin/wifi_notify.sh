#!/bin/sh
# Wi-Fi 上下线提醒 v3 —— 修复"最后一台设备离线时不上报"
ST=/tmp/.wifi_state
LOG=/var/log/wifi_events.log
LAST=/tmp/.wifi_last
BODY=/tmp/.wbody
W=/tmp/.wn

: > "$BODY"
: > "$W"
ok=0
for d in phy1-ap0 phy0-ap0; do
  b=5G
  [ "$d" = "phy0-ap0" ] && b=2.4G
  iwinfo $d info 2>/dev/null | grep -q . || continue
  ok=$((ok+1))
  iwinfo $d assoclist 2>/dev/null | grep '^[0-9A-Fa-f][0-9A-Fa-f]:' | awk -v b="$b" '{print b" "tolower($1)}' >> "$W"
done
[ "$ok" -ge 1 ] || exit 0
sort "$W" > /tmp/.wns
mv /tmp/.wns "$W"
/usr/local/bin/wifi_ignore_filter.sh "$W" "$ST"

if [ ! -f "$ST" ]; then
  cp "$W" "$ST"
  exit 0
fi

UP=
DN=
if [ -s "$W" ] && [ -s "$ST" ]; then
  UP=$(awk 'NR==FNR{o[$0]=1;next} !($0 in o)' "$ST" "$W")
  DN=$(awk 'NR==FNR{o[$0]=1;next} !($0 in o)' "$W" "$ST")
elif [ -s "$W" ]; then
  UP=$(cat "$W")
elif [ -s "$ST" ]; then
  DN=$(cat "$ST")
fi

cp "$W" "$ST"
[ -z "$UP" ] && [ -z "$DN" ] && exit 0

nm(){
  awk -v m="$1" 'tolower($2)==m && $4!="*"{print $4; exit}' /tmp/dhcp.leases 2>/dev/null
}
recent(){
  t=$(awk -v m="$1" '$1==m{print $2}' "$LAST" 2>/dev/null)
  [ -n "$t" ] || return 1
  [ $(( $(date +%s) - t )) -lt 180 ] && return 0
  return 1
}
mark(){
  [ -f "$LAST" ] && grep -v "^$1 " "$LAST" > /tmp/.wl 2>/dev/null
  echo "$1 $(date +%s)" >> /tmp/.wl
  mv /tmp/.wl "$LAST"
}
emit(){
  m=$1; bd=$2; kind=$3
  recent "$m" && return 0
  mark "$m"
  n=$(nm "$m")
  [ -z "$n" ] && n=$(echo "$m" | sed 's/://g' | cut -c1-6)
  if [ "$kind" = "UP" ]; then
    printf '<font color="info">● 上线</font>　**%s** · %s\n' "$n" "$bd" >> "$BODY"
  else
    printf '<font color="comment">○ 下线</font>　**%s** · %s\n' "$n" "$bd" >> "$BODY"
  fi
  echo "$(date '+%Y-%m-%d %H:%M:%S') $kind $bd $m $n" >> "$LOG"
}

for m in $(echo "$DN" | awk 'NF{print $2}'); do
  bd=$(echo "$DN" | awk -v x="$m" '$2==x{print $1; exit}')
  emit "$m" "$bd" DN
done
for m in $(echo "$UP" | awk 'NF{print $2}'); do
  bd=$(echo "$UP" | awk -v x="$m" '$2==x{print $1; exit}')
  emit "$m" "$bd" UP
done

[ -s "$BODY" ] || exit 0
CNT=$(grep -c . "$BODY")
T=$(date '+%H:%M')
{
  printf '## Wi-Fi 变动 · %s\n' "$T"
  if [ "$CNT" -gt 6 ]; then
    printf '本次共 **%s** 条变动\n' "$CNT"
  fi
  cat "$BODY"
} > /tmp/.wnotify
mv /tmp/.wnotify "$BODY.msg"
/usr/local/bin/wpush.sh "$BODY.msg"
