#!/bin/sh
CONF=/etc/fanctl.conf
[ -f "$CONF" ] && . "$CONF"
MODE=${MODE:-auto}
MANUAL=${MANUAL:-45}
INTERVAL=${INTERVAL:-1}
PWM=$(ls /sys/devices/platform/pwm-fan/hwmon/hwmon*/pwm1 2>/dev/null | head -1)
[ -n "$PWM" ] || PWM=/sys/devices/platform/pwm-fan/hwmon/hwmon2/pwm1
STATE=/tmp/fan_state.json
CMD=/tmp/fanctl_cmd
alarm_state=0
log(){ logger -t fanctl "$1"; }
read_cmd(){
  [ -f "$CMD" ] || return 0
  set -- $(cat "$CMD")
  rm -f "$CMD"
  case "$1" in
    mode)
      case "$2" in
        auto) MODE=auto ;;
        manual) MODE=manual; MANUAL=${3:-$MANUAL} ;;
      esac ;;
  esac
}
get_temp(){
  tmax=0; tsrc=none
  for z in /sys/class/thermal/thermal_zone*; do
    t=$(cat "$z/temp" 2>/dev/null); ty=$(cat "$z/type" 2>/dev/null)
    case "$t" in ''|*[!0-9-]*) continue;; esac
    [ "$t" -gt 0 ] || continue
    if [ "$t" -gt "$tmax" ]; then tmax=$t; tsrc=$ty; fi
  done
  for d in /sys/class/hwmon/hwmon*; do
    t=$(cat "$d/temp1_input" 2>/dev/null); n=$(cat "$d/name" 2>/dev/null)
    case "$t" in ''|*[!0-9-]*) continue;; esac
    [ "$t" -gt 0 ] || continue
    if [ "$t" -gt "$tmax" ]; then tmax=$t; tsrc=$n; fi
  done
  echo "$tmax $tsrc"
}
calc(){
  t=$1
  if [ $t -le 500 ]; then echo 20
  elif [ $t -le 550 ]; then echo $((20+(t-500)/10))
  elif [ $t -le 600 ]; then echo $((25+(t-550)/10))
  elif [ $t -le 650 ]; then echo $((30+(t-600)/10))
  elif [ $t -le 700 ]; then echo $((35+(t-650)/2))
  elif [ $t -le 750 ]; then echo $((60+(t-700)/2))
  elif [ $t -le 800 ]; then echo $((85+(t-750)*3/10))
  else echo 100
  fi
}
pct2pwm(){ echo $(( ($1*255+50)/100 )); }
cur=-1; last=0
while :; do
  read_cmd
  set -- $(get_temp); tdec=$(( $1 / 100 )); tsrc=$2
  if [ "$MODE" = manual ]; then target=$MANUAL; else target=$(calc $tdec); fi
  if [ $alarm_state -eq 0 ] && [ $tdec -ge 850 ]; then alarm_state=1; log "ALARM ${tdec}dc"; fi
  if [ $tdec -lt 800 ]; then alarm_state=0; fi
  if [ $cur -lt 0 ]; then cur=$target; else
    diff=$((target-cur))
    if [ $diff -ge 2 ]; then s=$diff; [ $s -gt 8 ] && s=8; cur=$((cur+s))
    elif [ $diff -le -2 ]; then s=$((0-diff)); [ $s -gt 4 ] && s=4; cur=$((cur-s)); fi
  fi
  if [ $last -eq 0 ] && [ $cur -gt 5 ]; then echo 102 > $PWM; sleep 1.5; fi
  p=$(pct2pwm $cur); echo $p > $PWM
  printf '{"ts":%s,"temp":"%s.%s","src":"%s","duty":%s,"pwm":%s,"mode":"%s","alarm":%s}\n' $(date +%s) $((tdec/10)) $((tdec%10)) "$tsrc" "$cur" "$p" "$MODE" "$alarm_state" > $STATE
  last=$cur; sleep $INTERVAL
done
