#!/bin/bash
# MY固件构建：昨晚已验证流程（run#15），只加修复预置。作者上游固定到已核对版本，每月构建前先看作者变更再决定是否跟进（改下面 AUTHOR_COMMIT）。
AUTHOR_COMMIT=127c70512101b870ea481850cb6357311a65f8ac
# ImmortalWrt本体与feeds同样钉死（2026-12-29取各分支最新，与作者同款分支），跟进时一起改这组commit
IMM_COMMIT=8ad73ba681cad9344e94cd4ca2093d681fe28471
FEED_PACKAGES=d9d90fbce5d96da98e82d631cdc9601fca70882b
FEED_LUCI=5dac2a419ba34bf1c300a7aa54e0afc09489515d
FEED_ROUTING=373928afa46e63cbe273d037397b7ba52a47fb23
FEED_TELEPHONY=c58ec5a6703966dcccb53d0919698c8aba3a9ef5
FEED_VIDEO=7a151c415af6b67f6715af2fdd2ef00179eaf1fb
# 配套App当前Release tag，App发新版只改这里（README下载段同步改）
APP_TAG=app-v3.7
FEED_ISTORE=326d21c5a9246f7828db4314349fb2483faf10b0
set -Eeux
trap 'echo "::error::FAILED at line $LINENO: $BASH_COMMAND"' ERR
umask 022
cd "$(dirname "$0")"

# 每月定时：本提交已发布过固件则跳过，避免重复发布相同固件（手动/push触发不跳过）
if [ "${GITHUB_EVENT_NAME:-}" = "schedule" ] && [ -n "${GITHUB_SHA:-}" ]; then
  latest=$(gh release list --limit 30 --json tagName -q '.[].tagName' 2>/dev/null | grep '^build-' | head -1 || true)
  if [ -n "$latest" ] && gh release view "$latest" --json body -q .body 2>/dev/null | grep -q "$GITHUB_SHA"; then
    echo "本提交 $GITHUB_SHA 已发布于 $latest，每月构建跳过"
    exit 0
  fi
fi

export CCACHE_DIR="$HOME/.ccache"
mkdir -p "$CCACHE_DIR" dl-cache
git clone -b openwrt-25.12 --single-branch --filter=blob:none https://github.com/immortalwrt/immortalwrt.git immortalwrt
cd immortalwrt
git checkout "$IMM_COMMIT"
# OpenWrt forces CCACHE_DIR=$(TOPDIR)/.ccache when CONFIG_CCACHE_DIR is empty;
# symlink it to the workflow-cached $HOME/.ccache or the cache is never saved.
rm -rf .ccache
ln -s "$HOME/.ccache" .ccache
[ "$(readlink .ccache)" = "$HOME/.ccache" ] || { echo "::error::ccache symlink failed"; exit 1; }
sed -E "s#^(src-git packages [^;^]+)(;.*)?\$#\1^$FEED_PACKAGES#; s#^(src-git luci [^;^]+)(;.*)?\$#\1^$FEED_LUCI#; s#^(src-git routing [^;^]+)(;.*)?\$#\1^$FEED_ROUTING#; s#^(src-git telephony [^;^]+)(;.*)?\$#\1^$FEED_TELEPHONY#; s#^(src-git video [^;^]+)(;.*)?\$#\1^$FEED_VIDEO#" feeds.conf.default > feeds.conf
echo "src-git istore https://github.com/linkease/istore^$FEED_ISTORE" >> feeds.conf
cat feeds.conf
# sed改写校验：任一feed没钉上立即失败，不带病构建
for pair in "packages $FEED_PACKAGES" "luci $FEED_LUCI" "routing $FEED_ROUTING" "telephony $FEED_TELEPHONY" "video $FEED_VIDEO" "istore $FEED_ISTORE"; do
  set -- $pair
  grep -Eq "^src-git $1 .*\^$2$" feeds.conf || { echo "::error::feed $1 未钉到 $2，sed改写失败"; exit 1; }
done
echo "feeds pin verify OK"
./scripts/feeds update -a
./scripts/feeds install -a
cd ..

git clone https://github.com/zzzz0317/immortalwrt-xgp-auto-build.git author-repo
cd author-repo
git checkout "$AUTHOR_COMMIT"
git submodule update --init --depth 1 zz-packages/kmod-fb-tft-gc9307 zz-packages/xgp-v3-screen zz-packages/theme/luci-theme-aurora zz-packages/theme/luci-app-aurora-config zz-packages/theme/luci-theme-glass
cd ..
cp -r author-repo/zz-packages immortalwrt/package/zz-packages
rm -rf immortalwrt/package/zz-packages/others/luci-app-bandix immortalwrt/package/zz-packages/others/openwrt-bandix
ls immortalwrt/package/zz-packages

cp xgp.config immortalwrt/.config
cp -r files immortalwrt/files
mkdir -p immortalwrt/files/usr/zz/handle_reset_button immortalwrt/files/www/luci-static/argon/background
for f in info.raw reboot.raw reset.raw; do curl -fsSL "https://raw.githubusercontent.com/zzzz0317/immortalwrt-xgp-auto-build/$AUTHOR_COMMIT/files/usr/zz/handle_reset_button/$f" -o "immortalwrt/files/usr/zz/handle_reset_button/$f"; done
curl -fsSL "https://raw.githubusercontent.com/zzzz0317/immortalwrt-xgp-auto-build/$AUTHOR_COMMIT/files/www/luci-static/argon/background/wallhaven-16830.png" -o immortalwrt/files/www/luci-static/argon/background/wallhaven-16830.png
mkdir -p immortalwrt/files/lib/wifi
cp immortalwrt/package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc immortalwrt/files/lib/wifi/mac80211.uc
sed -i 's/const bands_order = \[ "60G", "6G", "5G", "2G" \];/const bands_order = [ "2G", "5G", "6G", "60G" ];/' immortalwrt/files/lib/wifi/mac80211.uc
grep -Fq 'const bands_order = [ "2G", "5G", "6G", "60G" ];' immortalwrt/files/lib/wifi/mac80211.uc || { echo "::error::mac80211 bands_order sed改写失败"; exit 1; }
# 版本号与Release tag日期同源（构建开始日，Asia/Shanghai）：
# 跨午夜构建时版本名与tag不再差一天（2026-12-31 build-261231显示MY-261230）
VERSION_DATE=$(TZ=Asia/Shanghai date +%y%m%d)
cat > immortalwrt/files/etc/uci-defaults/zzzz-version <<EOF2
#!/bin/sh
sed -i "/^ZZ_DISTRIB_/d" /etc/openwrt_release
sed -i "1i ZZ_DISTRIB_NAME='MY固件 for XGPv3'" /etc/openwrt_release
sed -i "2i ZZ_DISTRIB_VERSION='MY-$VERSION_DATE'" /etc/openwrt_release
/bin/sync
EOF2
grep -Fq "MY-$VERSION_DATE" immortalwrt/files/etc/uci-defaults/zzzz-version || { echo "::error::版本号生成失败"; exit 1; }
chmod +x immortalwrt/files/etc/uci-defaults/zzzz-version
cp 999-add-TD-TECH-option-id.patch immortalwrt/target/linux/rockchip/patches-6.12/999-add-TD-TECH-option-id.patch
cd immortalwrt && make defconfig

grep -Fxq "CONFIG_TARGET_rockchip_armv8_DEVICE_nlnet_xiguapi-v3=y" .config
for p in kmod-fb-tft-gc9307 xgp-v3-screen luci-app-xgp-v3-screen-brightness adguardhome luci-app-adguardhome smartdns luci-app-smartdns luci-app-passwall sing-box chinadns-ng; do
  grep -Fxq "CONFIG_PACKAGE_${p}=y" .config || { echo "MISSING critical package: $p"; exit 1; }
done
for p in qmodem luci-app-qmodem luci-app-openclash luci-app-bandix bandix luci-app-diskman luci-app-upnp miniupnpd-nftables ruby libruby; do
  if grep -Fxq "CONFIG_PACKAGE_${p}=y" .config; then echo "REMOVED package came back: $p"; exit 1; fi
done
echo "config verify OK"

mkdir -p dl && cp -rn ../dl-cache/. dl/ 2>/dev/null || true
make download -j"$(nproc)" || make download -j1 V=s || true
mkdir -p ../dl-cache && cp -rn dl/. ../dl-cache/ 2>/dev/null || true
make -j"$(nproc)" || make -j1 V=s
ccache -s 2>/dev/null || true
cd ..

IMG=$(ls immortalwrt/bin/targets/rockchip/armv8/*sysupgrade*.img.gz)
MANIFEST=$(ls immortalwrt/bin/targets/rockchip/armv8/*.manifest)
(cd "$(dirname "$IMG")" && sha256sum "$(basename "$IMG")" "$(basename "$MANIFEST")" > "$OLDPWD/sha256sums.txt") || sha256sum "$IMG" "$MANIFEST" > sha256sums.txt
# ===== 成品校验：任一不过不发布Release =====
echo "== artifact verify =="
[ "$(ls immortalwrt/bin/targets/rockchip/armv8/*sysupgrade*.img.gz | wc -l)" = 1 ] || { echo "::error::sysupgrade镜像不是恰好1个"; exit 1; }
[ -s "$IMG" ] && [ -s "$MANIFEST" ] || { echo "::error::镜像或manifest为空"; exit 1; }
IMG_SIZE=$(stat -c%s "$IMG")
[ "$IMG_SIZE" -gt 104857600 ] && [ "$IMG_SIZE" -lt 314572800 ] || { echo "::error::镜像大小异常: $IMG_SIZE"; exit 1; }
# sysupgrade img.gz may carry trailing metadata; verify gzip magic + decompress head instead of strict gzip -t
[ "$(head -c2 "$IMG" | od -An -tx1 | tr -d ' \n')" = "1f8b" ] || { echo "::error::镜像不是gzip格式"; exit 1; }
[ "$(gzip -dc "$IMG" 2>/dev/null | head -c 1048576 | wc -c)" = 1048576 ] || { echo "::error::镜像gzip解压异常"; exit 1; }
(cd "$(dirname "$IMG")" && sha256sum -c "$OLDPWD/sha256sums.txt") || sha256sum -c sha256sums.txt
PKG_COUNT=$(grep -c ' - ' "$MANIFEST")
[ "$PKG_COUNT" -ge 550 ] && [ "$PKG_COUNT" -le 650 ] || { echo "::error::manifest包数异常: $PKG_COUNT"; exit 1; }
for p in luci-app-passwall sing-box chinadns-ng adguardhome smartdns uhttpd; do
  grep -Eq "^$p - " "$MANIFEST" || { echo "::error::manifest缺关键包: $p"; exit 1; }
done
for p in qmodem luci-app-qmodem luci-app-openclash luci-app-bandix bandix luci-app-diskman luci-app-upnp ruby; do
  if grep -Eq "^$p - " "$MANIFEST"; then echo "::error::已删包回到manifest: $p"; exit 1; fi
done
ROOTFS=$(ls -d immortalwrt/build_dir/target-*/root-* 2>/dev/null | head -1)
[ -n "$ROOTFS" ] && [ -d "$ROOTFS" ] || { echo "::error::找不到rootfs目录"; exit 1; }
for f in etc/sysupgrade.conf etc/board.d/99-zz etc/uci-defaults/01-install-lucky-mt5700d etc/uci-defaults/40-preserve-root-passwd etc/uci-defaults/50-passwall-clash-api etc/uci-defaults/60-my-hardening etc/uci-defaults/zzzz-version usr/share/my-firmware/mt5700d.gz.b64 usr/share/my-firmware/lucky.gz.b64.00 usr/share/rpcd/ucode/mt5700.uc usr/share/rpcd/acl.d/xgp-app.json www/cgi-bin/cat-status www/cgi-bin/cat-proxy www/cgi-bin/node-switch www/luci-static/maofan/mwrt-catcage.js www/luci-static/maofan/cascade.css www/luci-static/resources/maofan/dashboard.js www/luci-static/resources/view/maofan/overview.js usr/share/ucode/luci/template/themes/maofan/footer.ut usr/share/maofan/collector.uc etc/config/maofan etc/init.d/maofan-collector etc/init.d/zz_xgp_screen etc/init.d/screen_data_loop usr/zz/screen_data.py usr/zz/weather_data.py usr/share/my-firmware/zz_xgp_screen.gz.b64.00 usr/share/my-firmware/maofan-stun.gz.b64.00 etc/uci-defaults/02-install-screen-maofan-bin lib/wifi/mac80211.uc usr/zz/fanctl.sh etc/init.d/fanctl etc/fanctl.conf www/cgi-bin/fan-state www/cgi-bin/fan-set www/cgi-bin/at-ws-info www/cat.html usr/local/bin/logsnap.sh etc/crontabs/root usr/zz/bootdnslog.sh usr/zz/dns_guard.sh usr/bin/watchcat.sh www/luci-static/resources/view/watchcat.js www/luci-static/resources/view/lucky/index.js usr/share/luci/menu.d/luci-app-mt5700.json usr/share/my-firmware/mt5700d-pages.gz.b64.00 etc/uci-defaults/03-install-mt5700d-pages usr/share/my-firmware/frpc.gz.b64.00 etc/uci-defaults/04-install-frpc usr/local/bin/monitor_loop.sh usr/local/bin/wifi_notify.sh usr/local/bin/wpush.sh usr/zz/authproxy.py usr/zz/basic_gw.py usr/zz/tunnel_guard.sh etc/init.d/monitor_loop etc/init.d/frpc2 etc/init.d/dns2tun www/cgi-bin/at-log-clear www/cgi-bin/clash-stats www/cgi-bin/fan-set www/cgi-bin/guest-wifi www/cgi-bin/screen-frame usr/lib/my-firmware/cgi-auth.sh usr/lib/my-firmware/guest-rotate.sh usr/lib/my-firmware/guest-bypass.sh etc/uci-defaults/63-guest-wifi etc/uci-defaults/64-mt5700d-auth-key; do
  [ -s "$ROOTFS/$f" ] || { echo "::error::预置未进rootfs: $f"; exit 1; }
done
grep -Fq "MY-$VERSION_DATE" "$ROOTFS/etc/uci-defaults/zzzz-version" || { echo "::error::成品版本号与tag日期不一致"; exit 1; }
grep -Fq "MT5700Mv6" "$ROOTFS/etc/uci-defaults/60-my-hardening" || { echo "::error::LAN IPv6 ip6class修复不在成品"; exit 1; }
grep -Fq "rm -f /etc/config/mwan3" "$ROOTFS/etc/uci-defaults/60-my-hardening" || { echo "::error::mwan3死config清理不在成品"; exit 1; }
[ -s "$ROOTFS/etc/uci-defaults/62-appfilter-defaults" ] || { echo "::error::appfilter默认键修复不在成品"; exit 1; }
grep -Fq 'passwall.@global[0].enabled' "$ROOTFS/etc/init.d/dns2tun" || { echo "::error::dns2tun门控不在成品"; exit 1; }
grep -Fq 'pw_on()' "$ROOTFS/usr/zz/tunnel_guard.sh" || { echo "::error::tunnel_guard门控不在成品（crond周期重启）"; exit 1; }
grep -Fq 'ZZ_ROT=3' "$ROOTFS/etc/init.d/zz_xgp_screen" || { echo "::error::小屏方向修复不在成品"; exit 1; }
cmp files/etc/sysupgrade.conf "$ROOTFS/etc/sysupgrade.conf"
cmp files/www/cgi-bin/cat-status "$ROOTFS/www/cgi-bin/cat-status"
grep -Fq -- '--max-time 8' "$ROOTFS/www/cgi-bin/cat-status" || { echo "::error::cat-status延迟修复不在成品"; exit 1; }
grep -Fq '"--max-time", "8"' "$ROOTFS/www/cgi-bin/cat-proxy" || { echo "::error::cat-proxy延迟修复不在成品"; exit 1; }
grep -Fq 'const bands_order = [ "2G", "5G", "6G", "60G" ];' "$ROOTFS/lib/wifi/mac80211.uc" || { echo "::error::bands_order不在成品"; exit 1; }
# 默认密码/主机名（全新刷）
grep -Fq 'ucidef_set_hostname "MY-XGP"' "$ROOTFS/etc/board.d/99-zz" || { echo "::error::默认主机名不对"; exit 1; }
[ "$(grep -c 'myxgpxgp' "$ROOTFS/etc/board.d/99-zz")" = 2 ] || { echo "::error::默认root/WiFi密码不对"; exit 1; }
# keep清单
KEEP_COUNT=$(grep -vc '^[[:space:]]*\(#\|$\)' "$ROOTFS/etc/sysupgrade.conf")
[ "$KEEP_COUNT" -ge 50 ] || { echo "::error::keep清单条目过少: $KEEP_COUNT"; exit 1; }
for k in /root/.wecom_key /root/.ntfy_key /usr/zz/gw_panel.conf; do
  grep -Fxq "$k" "$ROOTFS/etc/sysupgrade.conf" || { echo "::error::keep清单缺: $k"; exit 1; }
done
# 无个人密钥/节点：预置目录扫私钥/代理URI/个人域名，成品不得带凭据文件
if grep -RInE 'BEGIN [A-Z ]*PRIVATE KEY|(vless|vmess|trojan|hysteria2?)://|dashabi\.v6\.army|zzxgp-tun|hk1\.afrp\.net' files; then
  echo "::error::预置含私钥/节点/个人域名，禁止发布"; exit 1
fi
for f in root/.wecom_key root/.ssh/id_ed25519 etc/frp/frpc.toml; do
  [ ! -e "$ROOTFS/$f" ] || { echo "::error::成品带个人凭据文件: $f"; exit 1; }
done
# menu->view / JS require断链校验（2026-12-30主页overview2/dashboardv2漏检）
if grep -RInE 'overview2|dashboardv2' "$ROOTFS/usr/share/luci/menu.d" "$ROOTFS/www/luci-static/resources/view/maofan" 2>/dev/null; then
  echo "::error::主页断链引用仍在成品"; exit 1
fi
[ -s "$ROOTFS/www/luci-static/resources/view/maofan/overview.js" ] || { echo "::error::maofan overview view缺失"; exit 1; }
[ -s "$ROOTFS/www/luci-static/resources/maofan/dashboard.js" ] || { echo "::error::maofan dashboard缺失"; exit 1; }
grep -Fq 'maofan/overview' "$ROOTFS/usr/share/luci/menu.d/zzz-luci-app-maofan.json" || { echo "::error::maofan菜单未指向overview"; exit 1; }
# 2027-01-02 安全/访客预置断言：CGI全带登录验证、访客默认开、8765钥匙、DNS劫持关、AT竞态重试
for cgi in at-log-clear at-ws-info cat-proxy cat-status clash-stats fan-set fan-state guest-wifi node-switch screen-frame; do
  grep -Fq 'cgi-auth' "$ROOTFS/www/cgi-bin/$cgi" || { echo "::error::CGI未带登录验证: $cgi"; exit 1; }
done
grep -Fq 'session access' "$ROOTFS/usr/lib/my-firmware/cgi-auth.sh" || { echo "::error::cgi-auth session校验不在成品"; exit 1; }
grep -Fq "ssid='MY-guest'" "$ROOTFS/etc/uci-defaults/63-guest-wifi" || { echo "::error::访客SSID预置不在成品"; exit 1; }
grep -Fq "192.168.2.1/24" "$ROOTFS/etc/uci-defaults/63-guest-wifi" || { echo "::error::访客网段预置不在成品"; exit 1; }
grep -Fq "isolate='1'" "$ROOTFS/etc/uci-defaults/63-guest-wifi" || { echo "::error::访客客户端隔离不在成品"; exit 1; }
grep -Fq 'guest-rotate' "$ROOTFS/etc/uci-defaults/63-guest-wifi" || { echo "::error::访客换密cron不在成品"; exit 1; }
grep -Fq 'websocket_auth_key' "$ROOTFS/etc/uci-defaults/64-mt5700d-auth-key" || { echo "::error::mt5700d钥匙生成不在成品"; exit 1; }
grep -Fq "dns_redirect='0'" "$ROOTFS/etc/uci-defaults/60-my-hardening" || { echo "::error::DNS53劫持默认关不在成品"; exit 1; }
grep -Fq 'sync_serial_by_id' "$ROOTFS/etc/hotplug.d/usb/99-mt5700d" || { echo "::error::AT by-id hotplug补sync不在成品"; exit 1; }
grep -Fq 'custom 串口路径' "$ROOTFS/etc/init.d/mt5700d" || { echo "::error::AT by-id开机重试不在成品"; exit 1; }
for k in /root/guest-wifi.json /root/.mt5700d-auth-key; do
  grep -Fxq "$k" "$ROOTFS/etc/sysupgrade.conf" || { echo "::error::keep清单缺: $k"; exit 1; }
done
if grep -Fxq '/www/cgi-bin/' "$ROOTFS/etc/sysupgrade.conf"; then echo "::error::keep清单带回旧CGI会覆盖登录验证"; exit 1; fi
echo "artifact verify OK: size=$IMG_SIZE pkgs=$PKG_COUNT keep=$KEEP_COUNT rootfs=$ROOTFS"
tag="build-$VERSION_DATE-$(TZ=Asia/Shanghai date +%H%M%S)"
# Release notes 模板（2027-01-02）：升级/修复/已知问题文案由协调者填写，
# 可用环境变量 RELEASE_UPGRADE_NOTES / RELEASE_FIX_NOTES / RELEASE_KNOWN_ISSUES 注入。
cat > release-notes.md <<EOF3
MY固件 $tag。仅适配 NLnet XiGuaPi V3 (RK3568)，硬件不合适切勿强刷。首启请立即改默认密码。

## 本版升级
${RELEASE_UPGRADE_NOTES:-- 访客 WiFi 预置默认开：全新机 MY-guest（5G、隔离、只放行 WAN、直连不走代理、每 5 天凌晨 2 点随机换密、App 第一页二维码）
- 全部 CGI 接口加 LuCI 后台登录凭证验证，未登录拒绝
- mt5700d 8765 首启随机钥匙，页面/App/小屏自动带
- 配套 App v3.7 同步发布}

## 本版修复
${RELEASE_FIX_NOTES:-- Lucky 默认 DNS 53 劫持改默认关
- mt5700d AT by-id 开机竞态根治（hotplug 补 sync + 开机重试）
- App 地图当前节点修复、家长控制列表修复、去掉写死的个人外网地址}

## 已知问题
${RELEASE_KNOWN_ISSUES:-- 旧 App 接口会被拒绝，须同步升级 v3.7
- 访客换密时主 5G 客户端短暂断开重连
- 全新刷访客广播/隔离、接口验证、8765 钥匙强制待真机验收}

## 配套 App
西瓜皮管家见 $APP_TAG Release。本版接口需后台登录凭证，旧 App 接口会被拒绝，请先装新 App 或与固件同步升级。

## SHA256
\`\`\`
$(cat sha256sums.txt)
\`\`\`

构建提交 ${GITHUB_SHA:-unknown}。
EOF3
gh release create "$tag" "$IMG" "$MANIFEST" sha256sums.txt --title "MY固件 $tag" --notes-file release-notes.md
