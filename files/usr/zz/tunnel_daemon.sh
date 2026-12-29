#!/bin/sh
PATH=/usr/sbin:/usr/bin:/sbin:/bin
sleep 20
while true; do
  python3 /usr/zz/tunnel_push.py
  sleep 180
done
