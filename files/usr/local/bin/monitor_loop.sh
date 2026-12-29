#!/bin/sh
# 常驻轮询：替代 wifi_notify / net_watch / tunnel_watch / ca_watch 的 cron 调度
# 目的：不再让 crond 每分钟往 syslog 写一行记账
B=/usr/local/bin
i=0

while true; do
  $B/wifi_notify.sh
  $B/frp_watch.sh

  if [ $((i % 5)) -eq 0 ]; then
    $B/net_watch.sh
    $B/tunnel_watch.sh
    : # disabled 2026-12-28 bandix removed rpcd_guard
  fi

  if [ $((i % 10)) -eq 0 ]; then
    $B/ca_watch.sh >/dev/null 2>&1 &
  fi

  if [ $((i % 60)) -eq 0 ]; then
    : # disabled 2026-12-28 bandix removed rpcd_guard size
  fi

  i=$((i + 1))
  [ "$1" = "once" ] && exit 0
  sleep 60
done
