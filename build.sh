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
APP_TAG=app-v3.3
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

git clone -b openwrt-25.12 --single-branch --filter=blob:none https://github.com/immortalwrt/immortalwrt.git immortalwrt
cd immortalwrt
git checkout "$IMM_COMMIT"
sed -E "s#^(src-git packages [^;^]+)(;.*)?\$#\1^$FEED_PACKAGES#; s#^(src-git luci [^;^]+)(;.*)?\$#\1^$FEED_LUCI#; s#^(src-git routing [^;^]+)(;.*)?\$#\1^$FEED_ROUTING#; s#^(src-git telephony [^;^]+)(;.*)?\$#\1^$FEED_TELEPHONY#; s#^(src-git video [^;^]+)(;.*)?\$#\1^$FEED_VIDEO#" feeds.conf.default > feeds.conf
echo "src-git istore https://github.com/linkease/istore^$FEED_ISTORE" >> feeds.conf
cat feeds.conf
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
sed -i 's/const bands_order = \[ "6G", "5G", "2G" \];/const bands_order = [ "2G", "5G", "6G" ];/' immortalwrt/files/lib/wifi/mac80211.uc
# 版本号按构建日期
cat > immortalwrt/files/etc/uci-defaults/zzzz-version <<EOF2
#!/bin/sh
sed -i "/^ZZ_DISTRIB_/d" /etc/openwrt_release
sed -i "1i ZZ_DISTRIB_NAME='MY固件 for XGPv3'" /etc/openwrt_release
sed -i "2i ZZ_DISTRIB_VERSION='MY-$(date +%y%m%d)'" /etc/openwrt_release
/bin/sync
EOF2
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

make download -j"$(nproc)" || make download -j1 V=s || true
make -j"$(nproc)" || make -j1 V=s
cd ..

IMG=$(ls immortalwrt/bin/targets/rockchip/armv8/*sysupgrade*.img.gz)
MANIFEST=$(ls immortalwrt/bin/targets/rockchip/armv8/*.manifest)
(cd "$(dirname "$IMG")" && sha256sum "$(basename "$IMG")" "$(basename "$MANIFEST")" > "$OLDPWD/sha256sums.txt") || sha256sum "$IMG" "$MANIFEST" > sha256sums.txt
tag="build-$(date +%y%m%d-%H%M%S)"
gh release create "$tag" "$IMG" "$MANIFEST" sha256sums.txt --title "MY固件 $tag" --notes "MY固件云编译产物。仅适配 NLnet XiGuaPi V3 (RK3568)，硬件不合适切勿强刷。首启请立即改默认密码。配套App见 $APP_TAG Release。构建提交 ${GITHUB_SHA:-unknown}。"
