#!/bin/sh
# zzXGP 每日巡检 v4 —— 三色方块进度条
BODY=/tmp/.dbody

U=$(awk '{print int($1/3600)}' /proc/uptime)
DAY=$((U/24)); HR=$((U%24))
L=$(cut -d' ' -f1 /proc/loadavg)
MT=$(awk '/^MemTotal:/{print $2}' /proc/meminfo)
MA=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)
MU=$(( (MT-MA)*100/MT ))
DK=$(df -h /overlay | awk 'NR==2{print $5}'); DKV=${DK%\%}
CT=$(cat /sys/devices/virtual/thermal/thermal_zone0/temp 2>/dev/null || echo 0); CT=$(( CT/1000 ))

M=$(/usr/local/bin/modem_info.sh 2>/dev/null)
gv(){ echo "$M" | grep -A1 "\"key\": \"$1\"" | grep '"value"' | cut -d'"' -f4; }
RS=$(gv RSRP); SN=$(gv SINR); RQ=$(gv RSRQ)
RS=$(echo "$RS" | sed -n "s/^-*[0-9][0-9]*/&/p"); SN=$(echo "$SN" | sed -n "s/^-*[0-9][0-9]*/&/p"); RQ=$(echo "$RQ" | sed -n "s/^-*[0-9][0-9]*/&/p")

CAT=$(python3 /usr/local/bin/ca_info.py 2>/dev/null)
CA_L=$(echo "$CAT" | cut -f1); CA_B=$(echo "$CAT" | cut -f2)
[ -z "$CA_L" ] && CA_L="未知"
[ -z "$CA_B" ] && CA_B=0

P=$(ping -c 5 -W 2 223.5.5.5 2>/dev/null)
PL=$(echo "$P" | grep -o '[0-9]*% packet loss' | cut -d% -f1)
RT=$(echo "$P" | sed -n 's/.*= [0-9.]*\/\([0-9.]*\)\/.*/\1/p' | cut -d. -f1)
nslookup www.baidu.com 127.0.0.1 >/dev/null 2>&1 && D=1 || D=0

W5=$(iwinfo phy1-ap0 assoclist 2>/dev/null | grep -c '^[0-9A-Fa-f][0-9A-Fa-f]:')
W2=$(iwinfo phy0-ap0 assoclist 2>/dev/null | grep -c '^[0-9A-Fa-f][0-9A-Fa-f]:')
WN=$((W5+W2))
DC=$(docker ps -q 2>/dev/null | grep -c .)
DCT=$(docker ps -a -q 2>/dev/null | grep -c .)
LR=$(grep "^$(date +%Y-%m-%d)" /root/netwatch.log 2>/dev/null | grep -c ' FAIL 1 ')
[ -z "$LR" ] && LR=0
WT=$(grep -c "^$(date +%Y-%m-%d)" /var/log/wifi_events.log 2>/dev/null)
[ -z "$WT" ] && WT=0

# bar 值(0-100) 等级(g/o/r) -> "🟩🟩⬜⬜⬜⬜⬜"
bar(){
  v=${1:-0}; g=$2
  [ "$v" -lt 0 ] && v=0; [ "$v" -gt 100 ] && v=100
  n=$(( (v*7+50) / 100 ))
  [ "$n" -lt 1 ] && n=1
  case $g in
    g) f=🟩;;
    o) f=🟧;;
    r) f=🟥;;
  esac
  s=""; i=0
  while [ $i -lt 7 ]; do
    if [ $i -lt $n ]; then s="$s$f"; else s="$s⬜"; fi
    i=$((i+1))
  done
  printf '%s' "$s"
}
# lvl 值 绿阈 橙阈 方向(hi=越大越糟)
lvl(){ v=$1; a=$2; b=$3
  [ "$v" -le "$a" ] && { echo g; return; }
  [ "$v" -le "$b" ] && { echo o; return; }
  echo r
}

N=0; W=0; E=0
cnt(){ case $1 in o) W=$((W+1));; r) E=$((E+1));; esac; }

OUT=""
row(){ # 标签 值文本 显示值 等级
  cnt "$4"
  OUT="$OUT
$1 $(bar "$3" "$4") $2"
}

LMU=$(lvl $MU 70 85);      row 内存 "${MU}%" $MU $LMU
LDK=$(lvl $DKV 70 85);     row 磁盘 "${DK}" $DKV $LDK
LCT=$(lvl $CT 55 70);      row 温度 "${CT}°C" $CT $LCT
if [ -n "$RS" ]; then
  SGV=$(( (120 + RS) * 100 / 60 )); [ $SGV -lt 0 ] && SGV=0; [ $SGV -gt 100 ] && SGV=100
  SGN=${RS#-}
  if   [ "$SGN" -le 85 ]; then LRS=g
  elif [ "$SGN" -le 95 ]; then LRS=o
  else LRS=r; fi
else SGV=0; LRS=r; RS=N/A; fi
row 信号 "${RS}dBm" $SGV $LRS
if [ -n "$SN" ]; then
  QGV=$(( (${SN%%.*} + 10) * 100 / 40 )); [ $QGV -lt 0 ] && QGV=0; [ $QGV -gt 100 ] && QGV=100
  LSN=$(lvl $((30 - ${SN%%.*})) 10 20)
else QGV=0; LSN=r; SND=N/A; fi
row 质量 "SINR${SND:-$SN}" $QGV $LSN
CAGV=$((CA_B*100/200)); [ $CAGV -gt 100 ] && CAGV=100
if [ "$CA_B" -ge 200 ]; then LCA=g; elif [ "$CA_B" -ge 100 ]; then LCA=o; else LCA=r; fi
row 载波 "$CA_L" $CAGV $LCA

PL=${PL:-0}
LPL=$(lvl $PL 0 5)
PGV=$((PL*2)); [ $PGV -gt 100 ] && PGV=100
row 丢包 "${PL}%" $PGV $LPL
RT=${RT:-0}
LRT=$(lvl $RT 60 120)
RGV=$((RT/3)); [ $RGV -gt 100 ] && RGV=100
row 延迟 "${RT}ms" $RGV $LRT
LCV=$(awk -v l="$L" 'BEGIN{v=l*100/4; if(v>100)v=100; printf "%d", v}')
LL=$(lvl $(( ${L%.*} * 10 )) 7 10)
row 负载 "$L" $LCV $LL

row 终端 "${W5}+${W2}" $((WN*10)) g
RC=0
DCT2=$((DC+RC)); [ "$DCT2" -gt 0 ] || DCT2=1
for c in $(docker ps -aq --filter status=exited 2>/dev/null); do
  ec=$(docker inspect -f '{{.State.ExitCode}}' "$c" 2>/dev/null)
  [ -n "$ec" ] && [ "$ec" != "0" ] && RC=$((RC+1))
done
if [ "$RC" -gt 0 ]; then
  CV=$(( DC*100 / DCT2 )); LC=o
else
  CV=100; LC=g
fi
row 容器 "${DC}运行" $CV $LC
row 失联 "${LR}次" $((LR*10)) $(lvl $LR 0 3)
row 变动 "${WT}次" $((WT*10)) $(lvl $WT 3 10)
[ "$D" = "1" ] && DST=正常 && LDF=g || { DST=失败; LDF=r; }
cnt "$LDF"
OUT="$OUT
解析 $(bar 100 $LDF) $DST"

if [ "$E" -gt 0 ]; then
  V="🔴 需要处理 ${E} 项"; [ "$W" -gt 0 ] && V="$V · 需注意 ${W} 项"
elif [ "$W" -gt 0 ]; then
  V="🟠 需要注意 ${W} 项"
else
  V="🟢 运行正常"
fi

SUG=""
[ "$MU" -gt 85 ] && SUG="$SUG
- 内存 ${MU}%，可用 ${MA}kB，排查容器占用"
[ "${DKV:-0}" -gt 85 ] && SUG="$SUG
- 系统盘已用 ${DK}，overlay 接近上限"
[ "$CT" -gt 70 ] && SUG="$SUG
- CPU ${CT}°C 偏高，检查散热"
[ "$PL" -gt 0 ] && SUG="$SUG
- 丢包 ${PL}%，5G 空口不稳或基站拥塞"
[ -n "$RS" ] && [ "$SGN" -gt 95 ] && SUG="$SUG
- RSRP ${RS} dBm 偏弱，可调整机器朝向或高度"
[ -n "$SN" ] && [ "$((30 - ${SN%%.*}))" -gt 20 ] && SUG="$SUG
- SINR ${SN} dB 偏低，同频干扰明显"
[ -n "$RQ" ] && [ "${RQ#-}" -gt 15 ] && SUG="$SUG
- RSRQ ${RQ} dB 偏差，小区负载可能较高"
[ "$LR" -gt 3 ] && SUG="$SUG
- 今日失联 ${LR} 次，链路存在反复中断"
[ "$U" -lt 24 ] && SUG="$SUG
- 近 24 小时重启过，当前在线 ${U} 小时"
[ "$D" = "0" ] && SUG="$SUG
- DNS 解析失败，检查 AdGuardHome"
[ "$RC" -gt 0 ] && SUG="$SUG
- ${RC} 个容器近期退出，执行 docker ps -a 查看"
[ -z "$SUG" ] && SUG="
- 各项指标均在正常区间，无需处理。"

{
  printf '## 📡 zzXGP 巡检 · %s\n' "$(date '+%m-%d %H:%M')"
  printf '%s　在线 **%s 天 %s 小时**\n' "$V" "$DAY" "$HR"
  printf '%s\n' "$OUT"
  printf '\n**巡检建议**%s\n' "$SUG"
} > "$BODY"

cat "$BODY" > /tmp/last_report.txt
/usr/local/bin/wpush.sh "$BODY"