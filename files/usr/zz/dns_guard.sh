#!/bin/sh
# dns_guard.sh v2 - DNS 健康守护（国内 + 国外双探针）
# 国内：每 60s 查 53；连续 3 次失败 → 重启 adguardhome，仍失败 → 重启 dnsmasq
#       持续 5 分钟且公网 ping 通 → 整机重启
# 国外：国内正常时才判；google / cloudflare 任一可解析即算正常
#       连续 3 次失败 → 重启 passwall（重建 chinadns/dns2socks/sing-box），15 分钟内限一次
# 日志 /tmp/dns_guard.log

LOG=/tmp/dns_guard.log
STAMP=/tmp/dns_guard.since
PSW_STAMP=/tmp/dns_guard.psw_restart
HOST_CN="${PROBE_CN:-www.baidu.com}"
HOST_AB="${PROBE_AB:-www.google.com}"
HOST_AB2="${PROBE_AB2:-one.one.one.one}"
MAX_FAIL=3
REBOOT_AFTER=300
PSW_INTERVAL=900

probe() { nslookup "$1" 127.0.0.1 >/dev/null 2>&1; }
probe_ab() { probe "$HOST_AB" && return 0; probe "$HOST_AB2" && return 0; return 1; }
netup() { ping -c1 -W3 223.5.5.5 >/dev/null 2>&1; }

echo "$(date '+%F %T') guard v2 start pid=$$ cn=$HOST_CN ab=$HOST_AB/$HOST_AB2" >> "$LOG"

cn_n=0
ab_n=0

while :; do
  sleep 60

  if probe "$HOST_CN"; then
    if [ "$cn_n" -gt 0 ]; then
      echo "$(date '+%F %T') cn recovered after $cn_n fails" >> "$LOG"
    fi
    cn_n=0
    rm -f "$STAMP"
  else
    cn_n=$((cn_n + 1))
    echo "$(date '+%F %T') cn probe fail #$cn_n" >> "$LOG"
  fi

  if [ "$cn_n" -ge "$MAX_FAIL" ]; then
    echo "$(date '+%F %T') restart adguardhome" >> "$LOG"
    /etc/init.d/adguardhome restart >> "$LOG" 2>&1
    sleep 20
    if probe "$HOST_CN"; then
      echo "$(date '+%F %T') recovered after ag restart" >> "$LOG"
      cn_n=0
      rm -f "$STAMP"
      continue
    fi

    echo "$(date '+%F %T') still down, restart dnsmasq" >> "$LOG"
    /etc/init.d/dnsmasq restart >> "$LOG" 2>&1
    sleep 8
    if probe "$HOST_CN"; then
      echo "$(date '+%F %T') recovered after dnsmasq restart" >> "$LOG"
      cn_n=0
      rm -f "$STAMP"
      continue
    fi
    cn_n=$((MAX_FAIL + 1))
  fi

  if [ "$cn_n" -gt "$MAX_FAIL" ]; then
    if [ ! -f "$STAMP" ]; then
      date +%s > "$STAMP"
    fi
    since=$(cat "$STAMP")
    now=$(date +%s)
    down=$((now - since))
    if [ "$down" -ge "$REBOOT_AFTER" ] && netup; then
      echo "$(date '+%F %T') DNS down ${down}s and network up -> reboot" >> "$LOG"
      sync
      reboot
      exit 0
    fi
    if [ $((down % 120)) -lt 70 ]; then
      echo "$(date '+%F %T') still down ${down}s" >> "$LOG"
    fi
    continue
  fi

  # 国内正常，判国外
  if probe_ab; then
    if [ "$ab_n" -gt 0 ]; then
      echo "$(date '+%F %T') abroad recovered after $ab_n fails" >> "$LOG"
    fi
    ab_n=0
  else
    ab_n=$((ab_n + 1))
    echo "$(date '+%F %T') abroad probe fail #$ab_n" >> "$LOG"
    if [ "$ab_n" -ge "$MAX_FAIL" ]; then
      last=$(cat "$PSW_STAMP" 2>/dev/null || echo 0)
      now=$(date +%s)
      if [ $((now - last)) -ge "$PSW_INTERVAL" ]; then
        echo "$(date '+%F %T') abroad dns dead -> restart passwall" >> "$LOG"
        date +%s > "$PSW_STAMP"
        /etc/init.d/passwall restart >> "$LOG" 2>&1
        sleep 25
        ab_n=0
      else
        echo "$(date '+%F %T') abroad dead but throttled, $((now - last))s since last restart" >> "$LOG"
      fi
    fi
  fi
done
