#!/bin/sh
# 本地自愈守护：进程级 + 端口级 + AFRP 隧道连通性，异常推 ntfy
# 2026-12-17 修正：隧道健康改用"到 frps 的控制通道是否 ESTABLISHED"判断。
#   永远返回 000，于是每 10 分钟判两次"不通"→重启 frpc2→打断所有 SSH 会话并刷 dropbear 日志。
U=$(cat /root/.ntfy_topic 2>/dev/null)
N="https://ntfy.sh/$U"
say(){ [ -n "$U" ] && curl -s -m 6 -d "$1" "$N" >/dev/null 2>&1; }
# 到 frps 7000 端口的已建立连接数（控制通道）
tunup(){ netstat -tn 2>/dev/null | awk '$5 ~ ":7000$" && $6 == "ESTABLISHED" {n++} END {print n+0}'; }

# 1) 进程级
pgrep -f frpc2.toml >/dev/null || { /etc/init.d/frpc2 start >/dev/null 2>&1; say "GUARD: frpc2(AFRP) 不在，已拉起"; }
pgrep -f dns2socks >/dev/null || { /etc/init.d/dns2tun restart >/dev/null 2>&1; say "GUARD: dns2socks 不在，已重启"; }

# 2) 端口级
netstat -lnt 2>/dev/null | grep -q ':6053 ' || { /etc/init.d/smartdns restart >/dev/null 2>&1; say "GUARD: 6053 未监听，已重启 smartdns"; }
netstat -lnt 2>/dev/null | grep -q ':5333 ' || { /etc/init.d/adguardhome restart >/dev/null 2>&1; say "GUARD: 5333 未监听，已重启 AdGuard"; }
netstat -lnt 2>/dev/null | grep -q ':15353 ' || { /etc/init.d/passwall restart >/dev/null 2>&1; say "GUARD: 15353 未监听，已重启 passwall"; }
netstat -lnt 2>/dev/null | grep -q ':8082 ' || { /etc/init.d/authproxy restart >/dev/null 2>&1; say "GUARD: 8082(authproxy) 未监听，已重启"; }

# 3) 隧道连通性（每 10 分钟，只看控制通道，不额外建连接）
T=$(date +%s)
if [ $((T % 600)) -lt 179 ]; then
    A=$(tunup)
    if [ "$A" -lt 1 ]; then
      /etc/init.d/frpc2 restart >/dev/null 2>&1; sleep 6
      A2=$(tunup)
      [ "$A2" -ge 1 ] || say "ALERT: AFRP 隧道断了 a=$A a2=$A2 $(date +%H:%M)"
    fi
fi

# 4) 半小时心跳
if [ $((T % 1800)) -lt 179 ]; then
    A=$(tunup); UP=$(cut -d. -f1 /proc/uptime 2>/dev/null)
    say "HEARTBEAT afrp=estab=$A up=${UP}s"
fi
