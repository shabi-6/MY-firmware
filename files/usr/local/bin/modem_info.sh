#!/bin/sh
AT(){ ubus call mt5700 at "{\"cmd\":\"$1\"}" 2>/dev/null; }
items=""
add(){ [ -n "$items" ] && items="$items,"; items="$items
  {\"key\": \"$1\",
   \"value\": \"$2\"}"; }
H=$(AT 'AT^HCSQ?')
LINE=$(echo "$H" | grep -o "[0-9][0-9]*,[0-9][0-9]*,[0-9][0-9]*" | head -1)
SYS=$(echo "$H" | grep -o "LTE" | head -1); [ -z "$SYS" ] && SYS=NR
set -- $(echo "$LINE" | tr "," " ")
RSRP="N/A"; SINR="N/A"; RSRQ="N/A"
[ -n "$1" ] && RSRP=$(( $1 - 140 ))
if [ -n "$2" ] && [ -n "$3" ]; then
  if [ "$2" -gt 40 ]; then S2=$2; Q2=$3; else S2=$3; Q2=$2; fi
  SINR=$(( (S2*2 - 200) / 10 ))
  RSRQ=$(( (Q2*5 - 195) / 10 ))
fi
[ -z "$SYS" ] && SYS=NR
add RSRP "$RSRP"; add SINR "$SINR"; add RSRQ "$RSRQ"; add network_type "$SYS"; add temperature "N/A"
printf '{"info":[%s\n]}\n' "$items"
