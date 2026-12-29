#!/bin/sh
L=/tmp/dnsboot.log
: > $L
echo "$(date +%T) boot-log-start" >> $L
i=0
while [ $i -lt 240 ]; do
  T=$(date +%T)
  if nslookup www.baidu.com 127.0.0.1 >/dev/null 2>&1; then R=ok; else R=fail; fi
  DM=$(pgrep -x dnsmasq | tr "\n" "," )
  SD=$(pgrep -f "smartdns -f" | tr "\n" ",")
  echo "$T $R dm=$DM sd=$SD" >> $L
  i=$((i+1)); sleep 1
done
echo "$(date +%T) boot-log-end" >> $L
