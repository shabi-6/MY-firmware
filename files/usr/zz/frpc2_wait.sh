#!/bin/sh
# Wait for DNS, then exec frpc. Server host is parsed from the user's own
# /etc/frp/frpc2.toml (personal config is not baked into the firmware).
[ -f /etc/frp/frpc2.toml ] || { echo "no /etc/frp/frpc2.toml, frpc2 not configured"; exit 1; }
HOST=$(sed -n 's/^[[:space:]]*serverAddr[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' /etc/frp/frpc2.toml | head -1)
i=0
while [ $i -lt 10 ]; do
  [ -z "$HOST" ] && break
  nslookup "$HOST" 127.0.0.1 >/dev/null 2>&1 && break
  sleep 3; i=$((i+1))
done
exec /usr/sbin/frpc -c /etc/frp/frpc2.toml
