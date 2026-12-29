#!/bin/sh
# 小屏数据刷新循环：信号/客户端 30 s，天气 30 min
i=0
while true; do
  /usr/bin/python3 /usr/zz/screen_data.py >/dev/null 2>&1
  [ $((i % 60)) -eq 0 ] && /usr/bin/python3 /usr/zz/weather_data.py >/dev/null 2>&1
  i=$((i + 1))
  sleep 30
done
