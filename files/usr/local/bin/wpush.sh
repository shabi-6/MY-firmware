#!/bin/sh
# 企业微信 markdown 推送：$1 = 正文文件（UTF-8，多行）
KEY=$(cat /root/.wecom_key 2>/dev/null)
[ -z "$KEY" ] && { echo PUSH_FAIL no_key; exit 1; }
[ -s "$1" ] || { echo PUSH_FAIL empty_body; exit 1; }
sed 's/\\/\\\\/g; s/"/\\"/g' "$1" \
  | awk 'BEGIN{ORS=""}{if(NR>1)printf "\\n";printf "%s",$0}' > /tmp/.pl.tmp
printf '{"msgtype":"markdown","markdown":{"content":"' > /tmp/.pl
cat /tmp/.pl.tmp >> /tmp/.pl
printf '"}}' >> /tmp/.pl
R=$(curl -s -m 20 -H 'Content-Type: application/json' --data-binary @/tmp/.pl "https://qyapi.weixin.qq.com/cgi-bin/webhook/send?key=${KEY}" 2>&1)
echo "$R" > /tmp/wpush.last
echo "$R" | grep -q '"errcode":0' && echo PUSH_OK || echo "PUSH_FAIL $R"