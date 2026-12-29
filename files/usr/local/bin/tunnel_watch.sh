#!/bin/sh
# 隧道地址监控：变了就推新地址
ST=/root/.tunnel_urls
UP=$(cut -d. -f1 /proc/uptime); [ "$UP" -lt 300 ] && exit 0
NAME1=cf-luci2
NAME2=cf-ttyd2

: > /tmp/.tw

geturl(){
  docker logs --tail 500 "$1" 2>&1 | grep -o 'https://[a-z0-9-]*\.trycloudflare\.com' | tail -1
}

U1=$(geturl $NAME1)
U2=$(geturl $NAME2)
[ -z "$U1" ] && [ -z "$U2" ] && exit 0

P1=""; P2=""
[ -f "$ST" ] && P1=$(awk -F'|' -v n=$NAME1 '$1==n{print $2}' "$ST")
[ -f "$ST" ] && P2=$(awk -F'|' -v n=$NAME2 '$1==n{print $2}' "$ST")

FIRST=0
[ -f "$ST" ] || FIRST=1

[ "$U1" = "$P1" ] && [ "$U2" = "$P2" ] && exit 0

printf '%s|%s\n%s|%s\n' "$NAME1" "$U1" "$NAME2" "$U2" > "$ST"

# 只报有变化的，首次运行报全部
B=""
if [ "$FIRST" = "1" ] || { [ -n "$U1" ] && [ "$U1" != "$P1" ]; }; then
  [ -n "$U1" ] && printf '**管理面板 LuCI**\n%s\n' "$U1" >> /tmp/.tw
fi
if [ "$FIRST" = "1" ] || { [ -n "$U2" ] && [ "$U2" != "$P2" ]; }; then
  [ -n "$U2" ] && printf '**命令行 TTYD**\n%s\n' "$U2" >> /tmp/.tw
fi
# 之前有、现在没了 = 容器挂了
if [ -n "$P1" ] && [ -z "$U1" ]; then
  printf '<font color="warning">%s 容器无输出，隧道可能已断</font>\n' "$NAME1" >> /tmp/.tw
fi
if [ -n "$P2" ] && [ -z "$U2" ]; then
  printf '<font color="warning">%s 容器无输出，隧道可能已断</font>\n' "$NAME2" >> /tmp/.tw
fi

[ -s /tmp/.tw ] || exit 0

{
  if [ "$FIRST" = "1" ]; then
    printf '## 🔗 隧道地址已登记 · %s\n' "$(date '+%m-%d %H:%M')"
    printf '地址变动时会自动推给你。\n\n'
  else
    printf '## 🔗 隧道地址已变更 · %s\n' "$(date '+%m-%d %H:%M')"
    printf '<font color="warning">旧地址已失效，请更新书签</font>\n\n'
  fi
  cat /tmp/.tw
} > /tmp/.tw.msg
rm -f /tmp/.tw

/usr/local/bin/wpush.sh /tmp/.tw.msg