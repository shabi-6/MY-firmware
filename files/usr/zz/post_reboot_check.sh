#!/bin/sh
# post_reboot_check.sh - 开机后自动采集，结果落 /tmp/reboot_check.log
OUT=/tmp/reboot_check.log
{
echo "=== reboot check $(date '+%F %T') ==="
echo "== uptime =="; cat /proc/uptime; uptime
echo "== mem =="; free -m | head -2
echo "== load =="; cat /proc/loadavg
echo "== procs =="
pgrep -af "dnsmasq|AdGuardHome|smartdns|chinadns|sing-box|dns2socks|frpc|dns_guard" | cut -c1-85
echo "== ports =="
netstat -lnup 2>/dev/null | grep -E ":53 |:5333|:6053|:15353|:7913|:1041|:1070"
echo "== dns latency =="
for D in www.baidu.com www.google.com www.jd.com mirrors.ustc.edu.cn www.bilibili.com; do
	python3 -c "
import time,subprocess
t=time.time()
subprocess.run(['nslookup','$D','127.0.0.1'],capture_output=True)
print('$D', str(round((time.time()-t)*1000))+'ms')
"
done
echo "== dmesg =="
dmesg | grep -iE "oom|panic|segfault|error" | tail -8
echo "== logerr =="
logread | grep -iE "crit|emerg|FAILED to start|misbehaving" | tail -8
echo "== sets =="
for S in psw_gfw psw_black psw_chn; do printf "%-9s" $S; nft list set inet passwall $S 2>/dev/null | grep -c expires; done
echo "== guard =="
tail -3 /tmp/dns_guard.log 2>/dev/null
echo "== done =="
} > "$OUT" 2>&1
