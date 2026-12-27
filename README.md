# MY固件

精简 ImmortalWrt 固件，基于 ImmortalWrt 25.12 分支。

## 适配硬件

**仅适配 NLnet XiGuaPi V3（RK3568）**，含 MT7916 WiFi、MT5700M-CN 5G 模块、小屏幕、风扇与三实体按键。

> ⚠️ **警告：硬件不合适的设备切勿强刷，变砖风险自负。** 本固件只为上述硬件编译，其他设备刷入可能无法启动。

## 插件清单

- PassWall + sing-box（代理分流，含猫咪节点卡片/养猫攻略）
- AdGuardHome + smartdns + chinadns-ng（DNS 与广告过滤）
- Lucky、frpc（内网穿透/反向代理）
- maofan 主题 + 猫咪动画
- mt5700d（5G 模块管理）
- Docker、appfilter（家长控制）、ttyd、watchcat
- 小屏幕显示、zram-swap（防 OOM）

精简砍掉：qmodem 全套、OpenClash、bandix、diskman、upnp、Ruby、vim 及无关驱动。

## 说明

- 系统分区 1GB，保留配置 sysupgrade 安全刷机
- WiFi 默认开启
- 云编译：GitHub Actions（`.github/workflows/build.yml`），产物在 Actions Artifacts
- 仓库：https://github.com/shabi-6/MY-firmware
