# MY固件

基于作者 zzzz0317 的 XiGuaPi V3 ImmortalWrt 自动构建配置（https://github.com/zzzz0317/immortalwrt-xgp-auto-build），最小改动：剔除不要的包、加入需要的包与预置，其余与作者基线一致。ImmortalWrt 25.12 分支，GitHub Actions 云编译，每月 1 日 11:17（北京时间）自动构建，也可手动触发；产物在 Releases（sysupgrade img.gz + manifest + sha256sums.txt）。

仓库：https://github.com/shabi-6/MY-firmware

## 适配硬件

**仅适配 NLnet XiGuaPi V3（RK3568）**，含 MT7916 WiFi、MT5700M-CN 5G 模块、小屏幕、风扇与三实体按键。系统分区 1GB。

> **⚠️ 警告：硬件不合适的设备切勿强刷，变砖风险自负。** 本固件只为上述硬件编译，其他设备刷入可能无法启动，且无 factory 救砖镜像，救砖依赖 TF 卡。

## 功能 / 插件清单

保留作者基线：PassWall + sing-box、Docker、appfilter（应用过滤/家长控制整机断网）、ttyd 网页终端、小屏幕、风扇、三实体按键。

加入 / 预置：

- **AdGuardHome** + luci-app-adguardhome（DNS 过滤）
- **smartdns** + luci-app-smartdns（中文）+ PassWall SmartDNS 选项
- **Lucky**（二进制预置，首启自动安装并启用；个人 lkcf 配置不内置）——本版起默认关闭 Lucky DNS 53 劫持（dns_redirect），LAN 自设 DNS 不再被强制改回路由器；需要时在 Lucky 里自行开启
- **mt5700d**（5G 模块守护，二进制预置 + init/hotplug/rpcd 接口，首启自动安装并启用；qmodem 已剔除，串口无争抢）+ LuCI 页面；8765 接口本版起首启自动生成随机钥匙存本机，5700 页面/App/小屏幕自动携带，无钥匙的局域网请求会被拒绝，用户无需手动输入
- **maofan 主题**（品牌名 MY固件）+ 猫咪动画（点猫弹卡：节点/延迟/流量）+ App CGI 接口；全新刷默认 maofan 主题
- **小屏幕**程序（首启安装）+ 天气（IP 自动定位，或填 `/usr/zz/weather.conf`）+ 亮度控制；全新刷小屏自启
- **风扇温控 fanctl**（默认 auto，全新刷自启）
- **watchcat**（脚本/init/页面内置，默认不启用，配好 `/etc/config/watchcat` 后启用）
- 通用守护/通知脚本：monitor_loop（WiFi 上下线等巡检，推送密钥读 `/root/.wecom_key`，不内置）、dns_guard、bootdnslog、logsnap 每日日志快照等；无个人配置时自动门控不运行，不会崩溃循环
- **frpc** 二进制（首启安装）+ 隧道守护/代理网关脚本：个人配置/账号/密钥不内置，conf 齐了才自启（示例见 `/usr/zz/*.conf.example`）
- PassWall Clash API 127.0.0.1:9090 补丁首启自动打（幂等）
- `/etc/my-firmware` 内置本仓库地址

剔除：qmodem 全套、mwan3、OpenClash、bandix、diskman、upnp/miniupnpd、Ruby 全套。

未内置（个人设置）：代理节点/分流、账号密码、DDNS、Lucky 个人配置、frp 配置、推送密钥、WiFi 通知忽略名单、锁小区、SSH 密钥、Docker 容器。全新刷功能齐全、设置需自行填；PassWall/AdGuardHome/smartdns 默认关闭，配好节点/DNS 后自行开启。

## 访客 WiFi（MY-guest，默认打开）

- 全新刷首启自动建访客网络：SSID **`MY-guest`**，5G 频段，网段 192.168.2.0/24，默认广播、默认打开。
- **客户端隔离**开启，访客之间互不可见；防火墙只放行上网（WAN），**阻断访问路由器后台与主局域网**（访客连上后打不开 192.168.1.1）；访客流量直连，不走 PassWall 代理。
- **每 5 天凌晨 2 点自动随机换密码**；密码每台机器首启随机生成，不写死、不同机器不同。当前密码与二维码在配套 App 第一页查看（需先用后台账号登录 App，见下），也可立即手动换密。
- 保留配置升级时访客配置与换密到期状态原样保留，不会被重置。
- 换密只踢访客设备，**主 WiFi 不断线**。

## 默认账号（首启立即改密）

- 默认主机名 / WiFi 名：`MY-XGP`
- 默认后台账号：`root`，默认 root / WiFi 密码：`myxgpxgp`（公开默认值，非个人密码）
- **首启后请立即修改 root 密码与主 WiFi 密码**，否则同局域网/WiFi 范围内任何人都能登录后台。访客 WiFi 密码为随机生成，不受此影响。

## 接口鉴权（本版起需后台登录）

本版起全部 CGI 接口（访客密码查看/换密、切代理节点、风扇控制、猫状态、流量统计、小屏帧等）统一改为**认 LuCI 后台登录凭证**：未登录的局域网请求一律拒绝，访客网段与 WAN 仍拒绝。改后台密码后旧凭证自动失效，App 重新登录即可。mt5700d 8765 接口另有本机随机钥匙（见上），同样拒绝无钥匙直连。

## 配套 App：西瓜皮管家

- 下载：本仓库 Releases 中 `app-vX.Y` 的 APK 附件（App 独立 tag、不设 Latest，Latest 留给固件）；路由器后台「APP下载」菜单亦可达。当前配套版本 **v3.9（`app-v3.9`）**，仓库只保留最新一版 App，旧版已删除。
- 登录方式：安装后填路由器地址（局域网地址或你自己的外网入口），用**后台账号 root + 你改过的后台密码**登录；凭证跟随后台密码，换密码后在 App 重新登录。
- 功能：访客 WiFi 二维码与立即换密（第一页）、5G 信号、节点切换与地图、风扇、亮度、家长控制（整机断网 + 每台设备限速滑杆：不限/500K/1M/2M/5M/10M，上下行一起限，访客设备带「访客」标识）等。
- **⚠️ 旧 App 必须同步升级**：本版固件接口已加后台登录验证，旧版 App（v3.8 及更早）在新固件上接口会被拒绝、数据刷不出来。请先装新版 App 或与固件同步升级，不要只升固件留旧 App。

## 刷机说明

1. 只下载与你硬件匹配的 sysupgrade 镜像，刷前用 Release 附带的 `sha256sums.txt` 校验文件完整性。
2. **推荐不保留配置刷机 + 恢复备份**：刷前先在旧系统做完整备份（LuCI 系统→备份，或 `sysupgrade -b`）并把备份文件存到电脑/SD 卡；刷机时**不勾选「保留配置」**；首启改默认密码后，再恢复备份里的个人配置，恢复后逐项验收（后台登录、WiFi、5G 拨号、PassWall/DNS、Lucky、App 接口、小屏、按键）。只备个人配置即可，接口与脚本用新固件自带的，避免旧脚本覆盖新修复。
3. 保留配置刷机也能用，但旧 overlay 可能带回旧版接口/脚本覆盖新固件修复（如本版接口鉴权），且历史上有服务自启链接丢失等问题；出问题优先按上面不保留配置重刷 + 恢复备份。
4. 刷机过程不断电、耐心等重启完成；刷机后 5G 模块无需断电，自动拨号（实机验证）。
5. 回滚：保留配置刷回上一版可用固件，或恢复刷前备份；系统起不来时用 TF 卡救砖（无 factory 镜像）。

## 上游固定与每月构建

- 三层上游全钉死在 `build.sh` 头部一组 commit：作者仓库（AUTHOR_COMMIT）、ImmortalWrt 本体（IMM_COMMIT）、feeds（packages/luci/routing/telephony/video/istore），不随上游发布自动漂移。
- 每月 1 日 11:17（北京时间）自动构建；每月定时若本提交已发布过固件则自动跳过。不自动刷机、不删旧 Release。
- 跟进上游新版：先核对与本固件预置无冲突，再把 `build.sh` 头部整组 commit 一起更新并构建校验；关键包校验失败不发布、旧 Release 保留。
- 每个 Release 简介写清本版升级、修复、已知问题、配套 App 版本与 SHA256（见下方更新日志与各 Release）。

## 更新日志

> 依据 `~/workspace/firmware_build/` 构建/检查记录回溯；查不到的标「未记录」，不编造。同一天多版按发布时间排序。

### build-261228-121041（2026-12-28）
- 升级：首个云编译版（run #8）。基于作者基线剔除 qmodem/OpenClash/bandix/diskman/upnp/Ruby，加入 AdGuardHome、smartdns LuCI、猫咪 JS、App CGI、xgp-app ACL、家长控制 nft 链；uhttpd 为已修复版，PassWall 26.12.13、sing-box 1.12.25，592 包。
- 修复：无（首版）。
- 已知问题：5 个作者脚本与 5 个预置 CGI 丢执行位（恢复键、小屏控制、猫/App 接口会失效）；Lucky/frpc/mt5700d 二进制未烘焙，不保留配置刷无 5G 拨号守护。已被后续版本取代。
- 证据：`CLOUD-v4-vs-author.md`。

### build-261228-161717（2026-12-28）
- 升级：云编译最终版（run #14，commit 43c79f1）。Lucky 四片 b64 预置齐全、首启通配解码安装，mt5700d 预置解码哈希一致，00-fix-exec-bits 覆盖 14 个文件恢复执行位；592 包，系统目录权限正常。
- 修复：上一版执行位丢失、Lucky/mt5700d 未烘焙问题。
- 已知问题：全新刷页面本体（maofan/mt5700d/lucky）靠保留配置带回；默认密码为作者公开默认值（后续版本已改 MY-XGP/myxgpxgp）；CGI 无鉴权。2026-12-28 晚实机刷入验证，5G 无需断电自动拨号。
- 证据：`CLOUD-final-check.md`、`next-version-issues-2026-12-29.md`、现 README「2026-12-28 刷机后修复」段。

### build-261228-165158（2026-12-28）⛔ 勿刷
- 说明：分段推送中间轮产物（run #11 后完成，16:52 发布），不是最终版。
- 已知问题：**Lucky 只含 b64 分片 00、缺 01/02/03，首启脚本仍指向不存在的单文件，Lucky 首启安装必失败。**
- 证据：`CLOUD-v5-check.md`、`CLOUD-final-check.md`。

### build-261229-001838（2026-12-29）
- 升级/修复：**未记录**（记录中仅确认该 tag 存在，无构建/检查报告）。
- 已知问题：未记录。已被 build-261229-160028 取代，不建议刷。
- 证据：`deep-check-repo-2026-12-29.md`（仅 tag 存在性）。

### build-261229-160028（2026-12-29）
- 升级：默认主机名/WiFi 名改 MY-XGP、默认 root/WiFi 密码改 myxgpxgp（非作者公开值）；固件信息改 MY固件，版本号按构建日期生成（MY-YYMMDD）；关于链接改本仓库；上游三层 commit 钉死 + 每月构建机制确立（2026-12-29 起）。
- 修复：keep 保留清单补页面目录/中文包，保留配置刷不再丢页面 404；保留配置刷不覆盖 root 密码与 LuCI 主题；mt5700 rpcd 插件与预置二进制匹配（8765 RPC）；清首启 qmodem/bandix 残留，Modem 工具栏改指 mt5700d 页面；PassWall Clash API 9090 补丁首启自动打；keep 清单补推送密钥文件；猫延迟只认 204 实测、超时显示空（不再误显 4000ms）；zzzz-custom 不再覆盖已恢复主题。592 包，与上版包差异仅 glass 中文包时间戳。
- 已知问题：保留配置刷后 6 个服务（maofan-collector、gw_panel、watchcat、frpc2、dns2tun、monitor_loop）自启链接丢失、未自启（下版 61-enable-kept-services 修复）；mt5700d 开机初期子进程 core（根源未证实）；CGI 无鉴权、mt5700d RPC 密钥为空；全新刷仍缺部分页面本体靠保留配置带回。2026-12-29 晚保留配置实机刷入，主体功能验收通过。
- 证据：`preflash-check-261229-160028.md`、`flash-160028-2026-12-29.md`、`postflash-deep-check-2026-12-29.md`、`postflash-fix-2026-12-29-evening.md`、`next-version-issues-2026-12-29.md`、现 README。

### build-261230-103059（2026-12-30）⛔ 全新刷勿刷
- 升级：maofan 主题本体、mt5700d/Lucky/watchcat 页面本体、小屏程序、风扇 fanctl、frpc 二进制、通用守护/通知脚本、App 下载菜单等预置进固件，全新刷默认 maofan 主题、小屏/风扇自启（此前靠保留配置带回）；61-enable-kept-services 首启启用 kept 服务；首启二进制/页面 b64+sha256 校验。592 包。
- 修复：全新刷功能不完整问题（主题/页面/小屏/frpc 本体缺失）。
- 已知问题：**maofan 主页菜单指向不存在的 overview2/dashboardv2，全新刷点主页 404**；无配置的个人服务（gw_panel/authproxy/reader_proxy/tunnel_guard/tunnel_pushd/dns_guard 等）烘焙 rc.d 自启，全新刷崩溃循环/每 2 分钟重启干扰、dns_guard 有重启循环风险；dns2tun 无条件启用空转；CGI 无鉴权、mt5700d 密钥空；默认密码公开。
- 证据：`verify-261230-103059-report.md`、`selfcheck-261230-103059.md`、`fresh-check-261230-103059.md`。

### build-261230-151503（2026-12-30）⛔ 全新刷勿刷
- 升级：无记录中的新功能（修复版）。
- 修复：maofan 主页断链（菜单改 maofan/overview、require 改 dashboard，build.sh 加断链校验）；keep 清单精简为 53 项、去掉整目录代码保留；60-hardening 凭据路径改对（/usr/zz/*.conf）；ccache 配置加入（缓存未进远端 workflow，提速未验证）。
- 已知问题：**61 服务门控 disable 代码在中段 exit 0 之后不可达，无配置服务仍全新刷自启崩溃环/干扰（修复实际未生效）**；CGI 无鉴权、mt5700d 密钥空；小屏首启替换版真机未验。
- 证据：`selfcheck-261230-151503.md`、`fullcheck-261230-151503.md`。

### build-261230-191253（2026-12-30）
- 升级：ccache 软链路径对齐（首次填充缓存，构建约 3h03）。
- 修复：服务 conf 门控（init 内门控 + 61 去中段 exit 0，gw_panel respawn 改有限）；首启脚本失败 exit 1 下次开机重试（不再吞错删除）；zzzz-custom 引号/幂等/挂载成功才写 fstab 与 dockerd/不清 mwan3/主题不覆盖用户选择；小屏 weather/screen_data flock 单例防孤儿累积、zz_screen_control restart 真重启、无 fb0 不死循环；keep 清单补 /etc/apk、watchcat.user.sh、basic_gw.conf、ca_state、tunnel_urls、/etc/lucky 等并去掉代码遮蔽项（51 项）。
- 已知问题（真机实测）：03 首启脚本 stamp 路径错误永远重试；mt5700d 与 hotplug 孤儿进程抢 8765 崩溃环；ttyd network reload 后假死白屏；watchcat/lucky 页 RPCError（config 不存在）；小屏方向反、猫手机端占满屏、haproxy 空转监听、mwan3 噪音；CGI 无鉴权、mt5700d 密钥空。以上 1–8 项在下一版修复。
- 证据：`fix-191253-2026-12-30.md`、`selfcheck-261230-191253.md`、`deepcheck-live-191253-2026-12-30.md`、`deepcheck-full-191253-2026-12-30.md`。

### build-261231-020959（2026-12-31）
- 升级：mwan3 三包彻底去除（589 包）。
- 修复（上版待修 1–8）：03 stamp 改 /etc/.mt5700d-pages.sha 不再永远重试；mt5700d hotplug 加 ACTION 过滤/8765 已监听跳过/timeout，防抢端口；新增 98-ttyd hotplug 防 ttyd 假死；watchcat/lucky 空 config 烘焙消 RPCError；小屏 init 写 rotate=90（真机未生效，见已知问题）；猫手机端尺寸上限 180px；haproxy 首启 disable 不再空转；mwan3 包/init/menu/view 全去。
- 已知问题（真机实测）：版本名仍显示 MY-261230 与 tag 差一天；小屏方向修复未生效（fb0 仍 270、上下颠倒黑带）；crond 开机多次 started；oafd 报错；dns2socks 空转 7913；全新刷 LAN 无全球 IPv6（ip6class 缺 MT5700Mv6）；保留配置带回 mwan3 死 config；CGI 无鉴权、mt5700d 密钥空。以上 7 项在下一版修复。
- 证据：`build-261231-020959-report.md`、`fullcheck-261231-020959.md`、`flash-261231-020959-2026-12-31.md`、`deepcheck-261231-020959-live-2026-12-31.md`、`next-version-issues-2026-12-29.md`（2026-12-31 段）。

### build-270101-192258（MY-270101，2027-01-01）
- 升级：无新功能（修复版）；月度定时构建未触发，手动补跑构建（含 a30f5fe 七项修复），不保留配置实机刷入验证。
- 修复（七项）：小屏 ZZ_ROT=3 转正居中（侧黑边为 160 画布上限）；版本名与 tag 同源同日（MY-270101 生效）；crond 周期重启根治（tunnel_guard 按 enabled 门控）；oafd 默认 config 补 user_mode/app_filter_mode 不再报错；dns2tun 按 PassWall enabled 门控不再空转 7913；LAN IPv6 默认 ip6class 含 MT5700Mv6、ip6assign=64，全新刷 LAN 有全球 IPv6；mwan3 死 config 首启清理。
- 已知问题：Lucky 默认 DNS 53 劫持全新默认生效（下版默认关）；mt5700d AT 通道开机 by-id 竞态，特定个人配置下信号全空（下版根治）；CGI 接口免登录、mt5700d 8765 无钥匙（下版加后台登录验证+随机钥匙）；小屏 PCI 字段为空；crond 恢复重启窗口内仍多起几次（观察中）；App 地图节点名无国家关键词不显示（下版 App 修）。
- 配套 App：西瓜皮管家 v3.3（Release `app-v3.7`，修复切屏会话过期自动重登），SHA256 `b2610826132d282f108c651555630350c21df3be6a90e80c4e24d8323fa5afe7`。
- 证据：`precheck-fix-2026-12-31.md`、`deepcheck-270101-fresh-2027-01-01.md`、`deepcheck-270101-full-2027-01-01.md`、`blindspot-audit-270101-2027-01-01.md`、`next-version-issues-2026-12-29.md`（2027-01-01 段）、现 README。

---

## 旧版本可刷性

> 口径：✅ 可刷（仍可用，但优先刷最新版）／⚠️ 不建议（已被取代或有已知问题）／⛔ 勿刷（刷了必现故障）。
> 标注方式：把下表「标注文案」追加到各 Release 简介顶部；旧 Release 不删除，清理须用户确认清单后手动删。
> 注意：本清单按本地构建记录整理，协调者发布前请与 GitHub Releases 实际列表逐项核对（记录外版本如存在，按「未记录、已被取代」标注）。

| Release | 标注 | 理由 |
|---|---|---|
| build-261228-121041 | ⛔ 勿刷 | 首个云编译版，脚本/CGI 执行位丢失（恢复键/小屏/猫/App 接口失效），Lucky/mt5700d 未烘焙 |
| build-261228-161717 | ⚠️ 不建议 | 当时最终版、实机验证可开机，但全新刷页面靠保留配置带回、默认密码为作者公开值、CGI 无鉴权，已被后续多版取代 |
| build-261228-165158 | ⛔ 勿刷 | 中间轮残缺产物，Lucky 分片缺 01/02/03，首启安装必失败 |
| build-261229-001838 | ⚠️ 不建议 | 内容未记录，已被 build-261229-160028 取代 |
| build-261229-160028 | ⚠️ 不建议 | 实机验证主体可用，但保留配置刷丢 6 个服务自启、全新刷不完整、CGI 无鉴权，已被取代 |
| build-261230-103059 | ⛔ 勿刷（全新刷） | maofan 主页 404、无配置服务自启崩溃环/重启干扰 |
| build-261230-151503 | ⛔ 勿刷（全新刷） | 61 门控修复未生效，无配置服务仍自启崩溃环/干扰 |
| build-261230-191253 | ⚠️ 不建议 | 门控已修，但 03 永远重试、mt5700d 抢 8765、ttyd 假死、小屏方向反等 8 项问题，已被取代 |
| build-261231-020959 | ⚠️ 不建议 | 8 项已修，但版本名差一天、小屏方向未生效、全新刷 LAN 无全球 IPv6 等 7 项问题，已被取代 |
| build-270101-192258 | ✅ 可刷 | 当前最新已发布版，七项修复实机验证；已知 Lucky DNS 劫持默认开、接口免登录，下版修复。优先等/刷下版 |
| app-v3.7 | ⚠️ 配套旧固件 | 配套 build-270101 及更早固件；下版固件起接口加后台登录验证，须同步升级新 App，旧 App 接口会被拒 |

标注文案草稿（追加到对应 Release 简介顶部）：

- ⛔ 勿刷版：`> ⛔ **勿刷**：<理由一句话>。请刷最新版固件（见 Releases 最新 build-*）。本版保留仅作存档。`
  - build-261228-121041：`> ⛔ **勿刷**：首个云编译版，脚本/CGI 执行位丢失、Lucky/mt5700d 未烘焙，恢复键/小屏/猫/App 接口失效。请刷最新版固件。本版保留仅作存档。`
  - build-261228-165158：`> ⛔ **勿刷**：中间轮残缺产物，Lucky 预置分片缺失，首启安装必失败。请刷最新版固件。本版保留仅作存档。`
  - build-261230-103059：`> ⛔ **勿刷（尤其全新刷）**：maofan 主页 404、无配置服务自启崩溃循环。请刷最新版固件。本版保留仅作存档。`
  - build-261230-151503：`> ⛔ **勿刷（尤其全新刷）**：服务门控修复未生效，无配置服务自启崩溃循环。请刷最新版固件。本版保留仅作存档。`
- ⚠️ 不建议版：`> ⚠️ **已被新版取代，不建议刷**：<已知问题一句话>。请优先刷最新版固件（见 Releases 最新 build-*）。`
  - build-261228-161717：`> ⚠️ **已被新版取代，不建议刷**：全新刷页面靠保留配置带回、默认密码为作者公开值、接口无鉴权。请优先刷最新版固件。`
  - build-261229-001838：`> ⚠️ **已被新版取代，不建议刷**：本版内容未记录。请优先刷最新版固件。`
  - build-261229-160028：`> ⚠️ **已被新版取代，不建议刷**：保留配置刷丢部分服务自启、全新刷不完整、接口无鉴权。请优先刷最新版固件。`
  - build-261230-191253：`> ⚠️ **已被新版取代，不建议刷**：mt5700d 抢端口、ttyd 假死、小屏方向反等问题。请优先刷最新版固件。`
  - build-261231-020959：`> ⚠️ **已被新版取代，不建议刷**：版本名差一天、小屏方向未生效、全新刷 LAN 无全球 IPv6。请优先刷最新版固件。`
  - app-v3.7：`> ⚠️ **配套旧固件**：适用于 build-270101 及更早固件。下版固件起接口需后台登录，请同步升级新版 App，旧 App 接口会被拒绝。`
- ✅ 可刷版（build-270101-192258）：`> ✅ **当前可刷版**：七项修复已实机验证。已知问题：Lucky DNS 劫持默认开、接口免登录（下版修复）；首启请立即改默认密码。配套 App：西瓜皮管家 v3.3（app-v3.7）。`

---

**勿刷版本不要下载刷机。**

---

### 本版（2027-01-02 晚，配套 App v3.9）
- 升级：家长控制每台设备限速滑杆（不限/500K/1M/2M/5M/10M，上下行一起限，访客设备逐台带「访客」标识），路由器 parental-rate 接口 + nft 限速，规则存 /etc/nftables.d/xgp-parent.nft 与 /etc/xgp-parent-rate.json（备份须带这两文件）。
- 修复：主页风扇/猫接口鉴权误挡（sysauth_http + X-Sysauth）；App 下载入口改指 app-v3.9；访客换密只踢访客、主 WiFi 不断。
- 已知问题：限速为超速丢包式，流量加速下准确度待实机校准；随机 MAC 可绕过按 MAC 限速。
