#!/bin/sh
# frp 断线本地记录（2026-12-24 用户批准）
# 路由器现有推送通道只有企业微信（wpush.sh），按用户要求不用企微发告警：
# 只做本地记录，Muse 每日巡检读取 /root/frp_alert_pending 与事件日志后汇报并清除 pending。
LOGDIR=/mnt/mmcblk1p1/logs
EVENTS=$LOGDIR/frp_events.log
STATE=$LOGDIR/.frp_watch.state
PENDING=/root/frp_alert_pending
PROC=${FRP_PROC:-frpc}

# 开机 3 分钟内不判断，避免 frpc 尚未连上时误报
UP=$(cut -d. -f1 /proc/uptime)
[ "$UP" -lt 180 ] && exit 0

mkdir -p "$LOGDIR" 2>/dev/null
NOW=$(date '+%Y-%m-%d %H:%M:%S')

ok=0
if pidof "$PROC" >/dev/null 2>&1; then
	if [ "$PROC" = "frpc" ]; then
		# 进程在且与 frp 服务器有非回环 ESTABLISHED 连接才算正常
		netstat -tnp 2>/dev/null | grep frpc | grep ESTABLISHED | grep -v '127.0.0.1' >/dev/null && ok=1
	else
		ok=1
	fi
fi

prev=UP
fails=0
[ -f "$STATE" ] && read prev fails < "$STATE"
[ -z "$prev" ] && prev=UP
[ -z "$fails" ] && fails=0

if [ "$ok" -eq 1 ]; then
	if [ "$prev" = "DOWN" ]; then
		echo "$NOW UP frpc recovered" >> "$EVENTS"
		echo "$NOW UP frpc recovered (was DOWN)" >> "$PENDING"
	fi
	echo "UP 0" > "$STATE"
else
	fails=$((fails + 1))
	if [ "$prev" != "DOWN" ] && [ "$fails" -ge 2 ]; then
		echo "$NOW DOWN frpc process/connection lost" >> "$EVENTS"
		echo "$NOW DOWN frpc process/connection lost" >> "$PENDING"
		echo "DOWN $fails" > "$STATE"
	else
		echo "$prev $fails" > "$STATE"
	fi
fi

# 事件日志限大小：超过 1MB 轮转一份
if [ -f "$EVENTS" ]; then
	sz=$(wc -c < "$EVENTS")
	[ "$sz" -gt 1048576 ] && mv "$EVENTS" "$EVENTS.old"
fi
exit 0
