#!/bin/sh
IG=/etc/wifi_ignore
[ -f "$IG" ] || exit 0
for f in "$@"; do
  [ -f "$f" ] || continue
  awk -v ig="$IG" 'BEGIN{while((getline x < ig)>0){sub(/#.*/,"",x);gsub(/[ \t\r]/,"",x);if(x!="")k[tolower(x)]=1}} {if(!(tolower($2) in k))print}' "$f" > "$f.tmp.$$" && mv "$f.tmp.$$" "$f"
done
