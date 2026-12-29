# MY固件

基于作者 zzzz0317 的 XiGuaPi V3 ImmortalWrt 自动构建配置（https://github.com/zzzz0317/immortalwrt-xgp-auto-build），最小改动：剔除不要的包、加入需要的包与预置，其余与作者基线一致。ImmortalWrt 25.12 分支，GitHub Actions 云编译。

## 适配硬件

**仅适配 NLnet XiGuaPi V3（RK3568）**，含 MT7916 WiFi、MT5700M-CN 5G 模块、小屏幕、风扇与三实体按键。

> **警告：硬件不合适的设备切勿强刷，变砖风险自负。** 本固件只为上述硬件编译，其他设备刷入可能无法启动。

## 相对作者基线的改动

剔除：qmodem 全套（mwan3/sms 残留仍在，待下版评估）、OpenClash、bandix、diskman、upnp/miniupnpd、Ruby 全套。

加入：

- AdGuardHome + luci-app-adguardhome
- smartdns + luci-app-smartdns（中文）+ PassWall SmartDNS 选项
- Lucky（与现用版本一致的二进制预置，首启自动安装并启用；个人 lkcf 配置不内置，保留配置刷机带回）
- mt5700d（与现用版本一致的二进制预置 + init/hotplug/rpcd 接口，首启自动安装并启用；qmodem 已剔除，串口无争抢）
- 猫咪动画 JS 与 App CGI 预置（cat-status / cat-proxy / clash-stats / node-switch / screen-frame）、xgp-app ACL、家长控制 nft 空链
- maofan 主题本体（CSS/JS/模板/collector/菜单/ACL，品牌名已脱敏为 MY固件）+ 小屏程序（zz_xgp_screen 二进制首启安装、screen_data/weather 脚本、亮度控制），全新刷默认 maofan 主题、小屏自启；天气坐标不内置，IP 自动定位或填 `/usr/zz/weather.conf`
- `/etc/my-firmware` 内置本仓库地址

保留作者基线：PassWall + sing-box、Docker、appfilter、ttyd、小屏幕/风扇/按键、默认主机名/WiFi 名 MY-XGP，默认 root/WiFi 密码 myxgpxgp（首启后请立即改密）、系统分区 1GB。

未内置：个人配置、节点、密码、frpc 二进制、WiFi 通知/推送密钥、Lucky 个人配置——保留配置刷机时由旧 overlay 带回；全新刷需自行配置。

## 说明

- 云编译：GitHub Actions（`.github/workflows/build.yml`），产物在 Releases（sysupgrade img.gz + manifest + sha256sums.txt）
- 刷机后 5G 模块无需断电（2026-12-28 实机验证自动拨号）
- 仓库：https://github.com/shabi-6/MY-firmware

## 2026-12-28 刷机后修复

- 预置 `/etc/sysupgrade.conf` 保留清单（含 maofan/mt5700d/lucky/watchcat 页面目录与中文包），保留配置刷机不再丢页面 404
- 保留配置刷机时不覆盖用户 root 密码与 LuCI 主题（全新刷默认 maofan 主题）
- mt5700 rpcd 插件换成与预置 mt5700d 二进制匹配的版本（8765 RPC）

## 上游固定与每月构建（2026-12-29 起）

- 三层上游全钉死在 `build.sh` 头部一组 commit：作者仓库（AUTHOR_COMMIT）、ImmortalWrt 本体（IMM_COMMIT）、feeds（packages/luci/routing/telephony/video/istore），不随上游发布自动漂移；其余为已验证旧流程，只加修复预置与关键包校验。
- 每月 1 日 11:17（北京时间）自动构建，也可手动触发；不自动刷机、不删旧 Release。每月定时若本提交已发布过固件则自动跳过，不重复发布相同固件。
- 跟进上游新版：先看作者/上游变更，核对与本固件预置（猫/App CGI/修复）无冲突，再把 `build.sh` 头部整组 commit 一起更新并构建校验；关键包校验失败不发布、旧 Release 保留。
- Release 附 manifest 包清单与 `sha256sums.txt` 校验文件，简介含构建提交号。
- 同步修复：keep 清单补 `/root/.wecom_key`（推送密钥保留配置刷机不丢）；猫咪延迟只认 204 实测值，超时显示空，不再误显 4000ms。

## 2026-12-29 必须改项

- 清首启 qmodem/bandix 残留，Modem 工具栏改指 mt5700d 页面
- 默认主机名/WiFi 名 MY-XGP，默认 root/WiFi 密码 myxgpxgp（非作者公开值，首启后请立即改密）
- 固件信息改 MY固件，版本号按构建日期生成（MY-YYMMDD）
- PassWall Clash API 127.0.0.1:9090 补丁首启自动打（幂等）

## 配套 App：西瓜皮管家

- 当前版本由 `build.sh` 的 `APP_TAG` 指定（现为 `app-v3.3`），发新版改该变量并同步本段。
- 下载：[xiguapi-v3.3.apk](https://github.com/shabi-6/MY-firmware/releases/download/app-v3.3/xiguapi-v3.3.apk)（Release `app-v3.3` 附件）
- 版本：v3.3，修复切屏后会话过期导致亮度设置失败、数据不更新（自动重登重试）
- sha256：`b2610826132d282f108c651555630350c21df3be6a90e80c4e24d8323fa5afe7`
- 安装后填路由器地址（局域网或外网入口）登录使用；与本固件配套。
