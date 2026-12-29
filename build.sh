#!/bin/bash
# MY固件每月构建：固定上一版基线（baseline.env），只同步白名单安全/必要包。
# 不自动刷机、不删旧 Release；构建失败不发布，旧版保留。
set -eux
umask 022
cd "$(dirname "$0")"
. ./baseline.env

CHANGES="$PWD/allowlist-changes.txt"
: > "$CHANGES"

# --- 同步白名单目录：$1=仓库目录 $2=上游分支 其余=路径 ---
sync_allowlist() {
  local dir="$1" branch="$2"; shift 2
  git -C "$dir" fetch --quiet origin "$branch"
  local head
  head=$(git -C "$dir" rev-parse FETCH_HEAD)
  local p
  for p in "$@"; do
    if ! git -C "$dir" diff --quiet HEAD FETCH_HEAD -- "$p" 2>/dev/null; then
      if git -C "$dir" restore --source=FETCH_HEAD --worktree -- "$p" 2>/dev/null; then
        echo "$dir $p -> $head" >> "$CHANGES"
      else
        echo "WARN sync failed, keep baseline: $dir $p" >> "$CHANGES"
      fi
    fi
  done
}

# --- 固定基线克隆 ImmortalWrt ---
git clone --filter=blob:none https://github.com/immortalwrt/immortalwrt.git immortalwrt
git -C immortalwrt checkout --quiet "$IMMORTALWRT_COMMIT"

# 核心白名单（安全相关）
sync_allowlist immortalwrt openwrt-25.12 \
  package/network/services/uhttpd \
  package/libs/openssl \
  package/network/services/dropbear \
  package/network/services/dnsmasq \
  package/network/services/hostapd

# --- feeds 固定基线 ---
cat > immortalwrt/feeds.conf <<EOF
src-git packages https://github.com/immortalwrt/packages.git;openwrt-25.12^$FEED_PACKAGES_COMMIT
src-git luci https://github.com/immortalwrt/luci.git;openwrt-25.12^$FEED_LUCI_COMMIT
src-git routing https://github.com/openwrt/routing.git;openwrt-25.12^$FEED_ROUTING_COMMIT
src-git telephony https://github.com/openwrt/telephony.git;openwrt-25.12^$FEED_TELEPHONY_COMMIT
src-git video https://github.com/openwrt/video.git;openwrt-25.12^$FEED_VIDEO_COMMIT
src-git istore https://github.com/linkease/istore;main^$ISTORE_COMMIT
EOF
(cd immortalwrt && ./scripts/feeds update -a && ./scripts/feeds install -a)

# feeds 白名单（代理/DNS/安全相关，其余不追新）
sync_allowlist immortalwrt/feeds/packages openwrt-25.12 \
  net/curl net/sing-box net/chinadns-ng net/smartdns net/adguardhome
sync_allowlist immortalwrt/feeds/luci openwrt-25.12 \
  applications/luci-app-passwall \
  applications/luci-app-adguardhome \
  applications/luci-app-smartdns
# 白名单包可能新增依赖，重新 install 一次
(cd immortalwrt && ./scripts/feeds install -a)

echo "=== allowlist changes ==="
cat "$CHANGES"
if [ "${GITHUB_EVENT_NAME:-}" = "schedule" ] && [ ! -s "$CHANGES" ]; then
  echo "每月构建：白名单无更新，跳过构建与发布，保留上一版。"
  exit 0
fi

# --- 作者 zz-packages 固定基线 ---
git clone https://github.com/zzzz0317/immortalwrt-xgp-auto-build.git author-repo
git -C author-repo checkout --quiet "$AUTHOR_COMMIT"
git -C author-repo submodule update --init --depth 1 \
  zz-packages/kmod-fb-tft-gc9307 zz-packages/xgp-v3-screen \
  zz-packages/theme/luci-theme-aurora zz-packages/theme/luci-app-aurora-config \
  zz-packages/theme/luci-theme-glass
cp -r author-repo/zz-packages immortalwrt/package/zz-packages
rm -rf immortalwrt/package/zz-packages/others/luci-app-bandix \
       immortalwrt/package/zz-packages/others/openwrt-bandix

# --- 应用配置与预置 ---
cp xgp.config immortalwrt/.config
cp -r files immortalwrt/files
mkdir -p immortalwrt/files/usr/zz/handle_reset_button \
         immortalwrt/files/www/luci-static/argon/background
for f in info.raw reboot.raw reset.raw; do
  curl -fsSL "https://raw.githubusercontent.com/zzzz0317/immortalwrt-xgp-auto-build/$AUTHOR_COMMIT/files/usr/zz/handle_reset_button/$f" \
    -o "immortalwrt/files/usr/zz/handle_reset_button/$f"
done
curl -fsSL "https://raw.githubusercontent.com/zzzz0317/immortalwrt-xgp-auto-build/$AUTHOR_COMMIT/files/www/luci-static/argon/background/wallhaven-16830.png" \
  -o immortalwrt/files/www/luci-static/argon/background/wallhaven-16830.png
mkdir -p immortalwrt/files/lib/wifi
cp immortalwrt/package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc \
   immortalwrt/files/lib/wifi/mac80211.uc
sed -i 's/const bands_order = \[ "6G", "5G", "2G" \];/const bands_order = [ "2G", "5G", "6G" ];/' \
  immortalwrt/files/lib/wifi/mac80211.uc
# 版本号按构建日期生成（不再写死）
cat > immortalwrt/files/etc/uci-defaults/zzzz-version <<EOF2
#!/bin/sh
sed -i "/^ZZ_DISTRIB_/d" /etc/openwrt_release
sed -i "1i ZZ_DISTRIB_NAME='MY固件 for XGPv3'" /etc/openwrt_release
sed -i "2i ZZ_DISTRIB_VERSION='MY-$(date +%y%m%d)'" /etc/openwrt_release
/bin/sync
EOF2
chmod +x immortalwrt/files/etc/uci-defaults/zzzz-version
cp 999-add-TD-TECH-option-id.patch \
   immortalwrt/target/linux/rockchip/patches-6.12/999-add-TD-TECH-option-id.patch
(cd immortalwrt && make defconfig)

# --- 验证：关键包不丢、剔除包不回、已知修复在内 ---
cd immortalwrt
grep -Fxq "CONFIG_TARGET_rockchip_armv8_DEVICE_nlnet_xiguapi-v3=y" .config
for p in kmod-fb-tft-gc9307 xgp-v3-screen luci-app-xgp-v3-screen-brightness \
         adguardhome luci-app-adguardhome smartdns luci-app-smartdns \
         luci-app-passwall sing-box chinadns-ng; do
  grep -Fxq "CONFIG_PACKAGE_${p}=y" .config || { echo "MISSING critical package: $p"; exit 1; }
done
for p in qmodem luci-app-qmodem luci-app-openclash luci-app-bandix bandix \
         luci-app-diskman luci-app-upnp miniupnpd-nftables ruby libruby; do
  if grep -Fxq "CONFIG_PACKAGE_${p}=y" .config; then
    echo "REMOVED package came back: $p"; exit 1
  fi
done
grep -Fxq "/root/.wecom_key" files/etc/sysupgrade.conf
grep -q -- "--max-time 8" files/www/cgi-bin/cat-status
grep -q -- "--max-time 8" files/www/cgi-bin/cat-proxy
if grep -q -- "--max-time 4" files/www/cgi-bin/cat-status files/www/cgi-bin/cat-proxy; then
  echo "cat latency old logic came back"; exit 1
fi
# 9090 补丁目标格式校验：上游改格式则构建失败，不静默失效
PW_LUA=$(find feeds/luci/applications/luci-app-passwall -name 'util_sing-box.lua' | head -1)
[ -n "$PW_LUA" ] || { echo "passwall util_sing-box.lua not found"; exit 1; }
grep -q 'experimental = experimental,' "$PW_LUA" || grep -q '127.0.0.1:9090' "$PW_LUA" || { echo "9090 patch pattern gone in $PW_LUA"; exit 1; }
grep -q 'bands_order = \[ "2G", "5G", "6G" \]' files/lib/wifi/mac80211.uc || { echo "mac80211 bands_order patch failed"; exit 1; }
echo "config verify OK"

# --- 下载与编译 ---
make download -j"$(nproc)" || make download -j1 V=s || true
make -j"$(nproc)" || make -j1 V=s
cd ..

# --- 与基线 manifest 对比，发布 Release（不删旧版、不刷机） ---
IMG=$(ls immortalwrt/bin/targets/rockchip/armv8/*sysupgrade*.img.gz)
MANIFEST=$(ls immortalwrt/bin/targets/rockchip/armv8/*.manifest)
diff baseline-manifest.txt "$MANIFEST" > manifest-diff.txt || true
tag="build-$(date +%y%m%d-%H%M%S)"
( cd "$(dirname "$IMG")" && sha256sum "$(basename "$IMG")" "$(basename "$MANIFEST")" ) > sha256sums.txt
cat sha256sums.txt
{
  echo "MY固件每月构建（固定基线 build-261229-001838，只同步白名单安全/必要包）。"
  echo "仅适配 NLnet XiGuaPi V3 (RK3568)，硬件不合适切勿强刷。首启请立即改默认密码。"
  echo "未真机验证，刷机前请全量备份并备救援卡。"
  echo ""
  echo "白名单同步："
  cat "$CHANGES"
  echo ""
  echo "包清单变化见 manifest-diff.txt。"
} > release-notes.txt
gh release create "$tag" "$IMG" "$MANIFEST" manifest-diff.txt allowlist-changes.txt sha256sums.txt \
  --title "MY固件 $tag" --notes-file release-notes.txt
echo "released $tag"
