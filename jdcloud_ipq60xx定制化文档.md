# 京东云亚瑟路由器（jdcloud_ipq60xx）定制化文档

## 项目关系

- **本项目**: lymwhen/wrt_release（Fork）
- **上游项目**: ZqinKing/wrt_release（原始仓库）

本文档描述**本项目相对于上游 ZqinKing/wrt_release 的定制化**。

**定制化原则**: 本项目不主动进行结构性改动，为的是更好地跟进上游，而不是不接受上游来的重大变更。

---

## 上游项目简介

### 仓库地址
- **GitHub**: https://github.com/ZqinKing/wrt_release.git
- **分支**: main

### 上游文件结构
```
wrt_release/
├── .github/workflows/          # GitHub Actions 工作流
│   ├── build_wrt.yml          # 构建工作流
│   └── release_wrt.yml        # 发布工作流
├── wrt_core/                   # 核心模块
│   ├── compilecfg/            # 编译配置文件 (.ini)
│   ├── deconfig/              # 默认配置文件 (.config)
│   │   └── fragments/        # 配置片段目录
│   ├── modules/               # 模块化脚本
│   │   ├── custom_feed.sh    # custom_feed 管理
│   │   ├── verify.sh         # 验证脚本
│   │   ├── feed_source_fixes.sh  # feed 源修复
│   │   ├── package_source_updates.sh  # 包源更新
│   │   ├── service_fixes.sh  # 服务修复
│   │   └── packages.sh       # 入口脚本（加载上述模块）
│   ├── patches/               # 补丁文件
│   ├── scripts/               # 辅助脚本
│   ├── update.sh              # 更新逻辑
│   └── pre_clone_action.sh    # 预克隆操作
├── build.sh                    # 主编译脚本
└── README.md                   # 说明文档
```

### 上游目标设备
上游支持以下设备：
- 京东云系列：雅典娜(02)、亚瑟(01)、太乙(07)、AX5(JDC版)、百里
- 阿里云：AP8220
- 领势：MX4200v1、MX4200v2、MX4300
- 奇虎：360v6
- 红米：AX5、AX6
- CMCC：RAX3000M
- 斐讯：N1
- 兆能：M2
- Gemtek：W1701K
- Cudy：TR3000
- Nokia：040G-MD
- SuperGateway：S20M
- X64

### 上游软件包配置

上游通过 `custom_feed` 从以下仓库添加软件包：

1. **kenzok8/small-package** - 第三方软件包集合
   - 科学上网：xray-core、sing-box、hysteria、naiveproxy 等
   - 广告过滤：adguardhome
   - 工具：ddns-go、cups 等
   - LuCI 应用：luci-app-adguardhome、luci-app-ddns-go 等

2. **EasyTier/luci-app-easytier** - EasyTier 官方核心包与 LuCI 应用
   - 每次构建从 GitHub `/releases/latest` 获取最新正式版，严格接受 `vX.Y.Z`
   - `/releases/latest` 排除草稿和预发布，解析结果再次拒绝 `rc`、`beta`、`nightly` 等标签

3. **sbwml/luci-app-mosdns** - MosDNS DNS 工具
4. **Openwrt-Passwall/openwrt-passwall** - Passwall 科学上网工具
5. **nikkinikki-org/OpenWrt-nikki** - Nikki 科学上网工具
6. **adminchenyu/eMMC-Health** - eMMC 健康监控
7. **huchd0/luci-app-netwiz** - 上游新增的网络向导（本项目按定制优先不引入）
8. **rchen14b/luci-app-airoha-npu** - Airoha NPU 支持

### 上游配置片段系统

上游引入了配置片段（config fragments）系统：

**配置片段目录**: `wrt_core/deconfig/fragments/`
- `nss.config` - 高通 NSS 加速配置
- `nss_nowifi.config` - 无 WiFi 版本的高通有线 NSS 加速配置
- `docker_deps.config` - Docker 依赖配置
- `proxy.config` - 代理配置

**工作方式**:
- 在 `compilecfg/*.ini` 中通过 `CONFIG_FRAGMENTS` 参数指定片段
- 构建时自动从 `fragments/` 目录加载配置
- 支持通过工作流参数动态添加/移除片段

### 上游 GitHub Actions 工作流

#### 构建工作流 (`build_wrt.yml`)
- **触发方式**: 手动触发 (`workflow_dispatch`)
- **输入参数**:
  - `model`: 设备型号（下拉选择）
  - `add_fragments`: 添加配置片段（逗号分隔）
  - `remove_fragments`: 移除默认配置片段（逗号分隔）
- **构建环境**: Ubuntu 24.04

#### 发布工作流 (`release_wrt.yml`)
- 自动创建 GitHub Release
- 上传编译好的固件

---

## 本项目对上游的定制化

### 定制化概览

本项目跟进上游更新，同时保持以下定制化：

1. **配置片段**: 跟进上游配置片段系统，但不引入 docker 片段
2. **模块重构**: 跟进上游模块拆分结构
3. **新增软件包**: 添加 luci-app-emmc-health
4. **保持定制化**: 保留本项目已有的定制化内容

---

### 1. 配置片段系统跟进

本项目跟进上游的配置片段系统，但不引入 docker 片段：

**配置片段**:
- `nss.config` - 高通 NSS 加速配置
- `nss_nowifi.config` - 无 WiFi 版本，仅保留有线 NSS 加速
- `proxy.config` - 代理配置

**未引入的片段**:
- `docker_deps.config` - Docker 依赖配置（按精简原则不引入）

**compilecfg 文件现状**（三个变体的源码定位字段必须完全一致，见 AGENTS.md「变体一致性原则」）:

```ini
# jdcloud_ipq60xx_immwrt.ini（完整版）
REPO_URL=https://github.com/VIKINGYFY/immortalwrt.git
REPO_BRANCH=owrt
BUILD_DIR=imm-nss
CONFIG_FRAGMENTS=nssppe,usb,emmc,docker_deps,proxy

# jdcloud_ipq60xx_immwrt_mini.ini（精简版）
REPO_URL=https://github.com/VIKINGYFY/immortalwrt.git
REPO_BRANCH=owrt
BUILD_DIR=imm-nss
CONFIG_FRAGMENTS=nss,proxy

# jdcloud_ipq60xx_immwrt_nowifi_mini.ini（无 WiFi 精简版）
REPO_URL=https://github.com/VIKINGYFY/immortalwrt.git
REPO_BRANCH=owrt
BUILD_DIR=imm-nss
CONFIG_FRAGMENTS=nss_nowifi,proxy
```

---

### 2. 模块重构跟进

本项目跟进上游的模块拆分结构：

**新增模块文件**:
- `wrt_core/modules/custom_feed.sh` - custom_feed 管理
- `wrt_core/modules/verify.sh` - 验证脚本
- `wrt_core/modules/feed_source_fixes.sh` - feed 源修复
- `wrt_core/modules/package_source_updates.sh` - 包源更新
- `wrt_core/modules/service_fixes.sh` - 服务修复
- `wrt_core/modules/packages.sh` - 入口脚本（加载上述模块）

**更新的文件**:
- `wrt_core/update.sh` - 更新逻辑，加载新模块
- `build.sh` - 主编译脚本，支持配置片段

---

### 3. 新增软件包

本项目跟进上游新增的软件包：

**新增软件包**: `luci-app-emmc-health`
- **作用**: eMMC 健康监控，监控 eMMC 存储寿命
- **来源**: adminchenyu/eMMC-Health.git
- **风险点**: 轻量级工具，无明显风险
- **可能的冲突**: 无

---

### 4. 保持本项目已有的定制化

本项目已有的定制化内容已保留，并根据本次 upstream 跟进调整主题：

#### 保留的软件包
- `luci-app-wolplus` - 网络唤醒工具（保留 `update_wolplus`）
- `quickstart`、`luci-app-quickstart`、`luci-app-store`、`luci-app-istorex` - 保留现有软件包源和修复逻辑

#### 主题调整
- 默认主题由 Argon 切换为 Vantage，2026-12-07 起再切换为 MaoFan（猫点饭）
- 使用 `huladabang/luci-theme-maofan` 提供 `luci-theme-maofan`、`luci-app-maofan`、`maofan-data`、`maofan-stun` 四个包
- 主题激活由 `wrt_core/files/uci-defaults/993_set-maofan-theme` 在首次启动时完成（构建中已移除 bootstrap 主题，出厂 `mediaurlbase` 会悬空）
- 不再使用 base-files `etc/init.d/boot` 迁移补丁；`luci-theme-vantage-bootstrap-migration.patch` 与 `luci-theme-vantage-padavanonly-migration.patch` 已删除
- 移除 Argon 主题源、`luci-app-argon-config` 和 `990_set_argon_primary`
- 移除 Vantage 主题源与 `update_vantage()`，`THEME_SET` 现为 `maofan`
#### 不引入的软件包
- 不引入 `luci-app-netwiz` 和 `luci-i18n-netwiz-zh-cn`
- 不同步 `huchd0/luci-app-netwiz`，避免替换现有 quickstart/store/istorex 定制

#### 新增的配置文件
- `jdcloud_ipq60xx_immwrt_nowifi_mini.config` - 无 WiFi 精简版配置
- `jdcloud_ipq60xx_immwrt_mini.config` - 精简版配置
- `wrt_core/deconfig/fragments/nss_nowifi.config` - 无 WiFi 有线 NSS 配置片段

---

### 5. 无 WiFi 与 WiFi 版本互刷

两个版本通过各自的 `992` 初始化脚本处理无线配置：

- **Nowifi_mini**: 安装 `992_remove-wifi-uci.sh`，首次启动时删除 `/etc/config/wireless`，包括 `radio0/radio1` 及其上配置的无线网络，然后重新加载网络。
- **WiFi 版本**: 安装 `992_set-wifi-uci.sh`，执行 `/sbin/wifi config` 重新探测 Radio，并按设备型号自动填充 SSID、加密方式和 Radio 参数。
- 使用 `sysupgrade` 保留配置时也支持互刷；无需强制使用 `-n` 清空全部配置。

无 WiFi 版本仍保留 `rpcd-mod-iwinfo` 和 `ucode-mod-nl80211` 等主题运行依赖，但不会安装无线驱动、无线固件或 hostapd/wpa_supplicant，也不会生成无线配置。

#### 无 WiFi 版本减少的软件包

**减少软件包**: `ath11k-firmware-ipq6018-ddwrt`、`ath11k-firmware-qcn9074-ddwrt`、`ipq-wifi-*`
- **作用**: 提供 ath11k 无线固件和设备无线校准数据
- **移除原因**: 无 WiFi 版本不需要无线硬件初始化
- **影响范围**: 无法启用或使用无线功能，不影响有线网络和 NSS 加速

**减少软件包**: `wpad-mesh-openssl`、`hostapd-common`
- **作用**: 提供 hostapd、wpa_supplicant 和无线接入/认证功能
- **移除原因**: 无 WiFi 版本不需要无线接入和认证服务
- **影响范围**: 无法创建无线 AP 或无线客户端，不影响 DHCP、路由、NAT、PPPoE

**减少软件包**: `wifi-scripts`
- **作用**: 提供无线 Radio 探测、UCI 初始化和 netifd 无线脚本
- **移除原因**: 避免启动时重新生成 Radio 配置
- **影响范围**: 无 WiFi 版本不提供无线配置生成；WiFi 版本继续保留该软件包

#### 有线 NSS 保留项

`nss_nowifi.config` 保留以下有线加速能力：

- IPv4/IPv6 转发和 NAT 加速
- PPPoE、PPTP、L2TPv2
- Bridge、VLAN、LAG
- NSS SQM、multicast snooping 和 SKB recycling

仅移除 ATH11K、MAC80211 Mesh 和 WiFi NSS offload 相关配置。

---

## 变更记录

### 2026-12-26：EasyTier 改用官方 LuCI 仓库并自动跟踪最新正式版

- **源码调整**：`easytier` 与 `luci-app-easytier` 不再从 `kenzok8/small-package`
  获取，改由 `EasyTier/luci-app-easytier` 官方仓库的 `main` 分支稀疏同步；
  两个包的启用配置和 `CONFIG_EASYTIER_INCLUDE_WEBCONSOLE=n` 保持不变。
- **版本获取**：每次执行 `install_custom_feed()` 前访问
  `https://github.com/EasyTier/EasyTier/releases/latest`。GitHub 该端点只返回
  非草稿、非预发布的最新 Release，随后严格解析 `vX.Y.Z`，拒绝 `-rc`、
  `-beta`、`nightly` 及异常标签。
- **版本注入**：将解析结果写入 `custom_feed/version.mk` 与
  `custom_feed/luci-app-easytier/version.mk`，并修正官方 Makefile 中
  `$(lastword $(MAKEFILE_LIST))` 在 OpenWrt 下误指向 `include/verbose.mk` 的
  包含路径，显式改为 `$(TOPDIR)/custom_feed/version.mk`；当前构建结果为
  `2.7.2`，后续新正式版无需修改本仓库即可自动跟进。
- **一致性检查**：`required_feed_dirs` 与 `verify_custom_feed_installed_paths`
  增加 `easytier`，防止官方源同步缺失或被其他 feed 覆盖时静默回退。
- **验证**：按要求不执行本地构建测试；提交后直接触发 GitHub Actions 的
  `jdcloud_ipq60xx_immwrt_nowifi_mini` 构建，以 CI 验证正式版解析、官方源同步、
  包索引与固件产出。

**软件包名称**: `easytier`、`luci-app-easytier`
**作用**: 去中心化内网组网核心程序及其 LuCI 管理界面
**风险点**: 软件包名称与启用配置不变，但源由第三方聚合仓库改为官方仓库，
  且版本会随每次构建变化；若最新正式版引入不兼容参数或资源缺失，可能导致
  构建或运行异常，需在发布前检查构建日志与真机服务状态
**可能的冲突**: 不新增其他 EasyTier 包；`easytier-noweb` 未启用，现有
  `CONFIG_EASYTIER_INCLUDE_WEBCONSOLE` 配置继续生效

### 2026-12-26：跟进 upstream/main c9596d2 并改用上游 SmartDNS feed

- **上游跟进**：无冲突合并 `493207c`、`c9596d2` 两项 NetWiz 修复（跳过 DHCP 触发的 DNS 重启、
  跳过自动代理检查与重启），本次不涉及软件包增减。
- **NetWiz 补丁适配**：上游新补丁按精简 fixture 的空白行编写，实际
  `huchd0/luci-app-netwiz` 源码对应行带尾随空格，首次 CI 在 `netwiz_dev` hunk 失败；
  已按实际源码重新生成补丁，并同时通过真实源码 dry-run 与 `tests/netwiz.sh`。
- **SmartDNS 根因**：`immortalwrt/packages` 的 `3a9f8b5d` 已删除 `lang/rust`，
  改由 OpenWrt 核心提供 `tools/rust`、`include/rust-values.mk` 与 `include/rust-package.mk`；
  旧 `ZqinKing/openwrt-smartdns`（`0dde11d6`，2026-12-16）仍在 Makefile 第 35 行
  include 已删除的 `feeds/packages/lang/rust/rust-package.mk`，导致 nowifi_mini CI 在
  `package/feeds/packages/smartdns/compile` 阶段失败。
- **处理方式**：`update_smartdns()` 不再用旧 fork 覆盖上游 feed，保留
  `immortalwrt/packages/net/smartdns` 的核心 Rust 构建方式，仅继续安装本项目
  `100-smartdns-optimize.patch`；`luci-app-smartdns` 仍按原方式从 pymumu 上游同步。
  已验证该补丁可直接应用于 feed 当前 SmartDNS `48.5` 源码。

**软件包名称**: `smartdns`
**作用**: 本地 DNS 服务，提供分流、缓存、DNS over HTTPS/TLS 等能力
**风险点**: 软件包本身不增减，但源码跟踪由 ZqinKing 固定提交改为 immortalwrt feed 的
  `Release 48.5` 打包；当前三个 jdcloud 变体均未启用可选的 `smartdns-ui`，
  基础 SmartDNS 与 LuCI 集成功能路径保持不变
**可能的冲突**: 若后续启用 `smartdns-ui`，需单独验证核心 Rust 工具链下的 UI 构建与安装路径

### 2026-12-23：合并 upstream/main 2340a1b（21 提交，12-04 ~ 12-22）

- **上游要点**：
  - `9598227` 移除 legacy `smp_affinity` IRQ 覆盖（qualcommax 保留上游 qca-nss-drv 原生亲和性），
    本项目同步删除 `wrt_core/files/init.d/smp_affinity` 与 `update_affinity_script` 引用；
  - `d61d70b` 重构 Wi-Fi 默认值下发：VIKINGYFY owrt 改经 mac80211.uc 生成的
    `10-wifi-detect --hotplug <新建radio列表>` 钩子调用 `/usr/libexec/992_set-wifi-uci.sh`，
    并以零模糊补丁注入 mac80211.uc；本项目 nowifi 互刷所需的 `ensure_wifi_config` 与
    自定义保护 `has_custom_wifi` 守卫并入新流程（hotplug 模式仅在 created 列表内且射频就绪时下发，
    非 hotplug 模式保留自定义 SSID/加密检测跳过覆盖）；
  - `537fae9` 配置装配顺序翻转为 compile_base → 机型 config → 片段（机型覆盖 base），
    mini 版的 `=n` 精简仍生效，`tests/build_config.sh` 契约测试 PASS；
  - `74d1594` pbr/luci-app-pbr 成对同步 OpenWrt master 快照；`9a97834` OAF 改直连 OpenAppFilter 源
    并新增 `oaf-default-off.patch` 默认关闭补丁；`8df5dc9` usteer 应用替换为 usteer-plus；
  - `a63e08b`/`1101e39` 新增 zte_zx27913x_zwrt 机型与 ZWRT 主题清理（有 `is_zwrt_build` 守卫，不影响本机）；
  - `d87d0ed` CI 预编译 Rust host 工具复用（新增 wrt_core/ci/*，仅 CI 侧）。
- **软件包增加**：
  - `autocore`：compile_base 新增。immortalwrt 自带核心调度/温度采集组件，本项目 tempinfo
    覆盖逻辑本就依赖其存在，风险低；
  - `luci-app-usteer-plus`：nss/nssppe 片段新增，无线 AP 引导管理，替代旧 usteer，与 MaoFan 主题无冲突；
  - `block-mount`/`kmod-fs-ext4`：usb/emmc 片段新增，挂载管理依赖，随上游。
- **软件包减少**：
  - `mii-tool`、`xl2tpd`：上游从机型 config 集中清理后，完整版（nssppe 片段链）不再包含。
    xl2tpd 仍保留在 nss 片段中，mini 版不受影响；如需完整版 L2TP 客户端可经 `add_fragments`
    或机型 config 显式加回；
  - `init.d/smp_affinity`：上游删除，qualcommax IRQ 分布改由内核/NSS 驱动默认管理。
- **冲突解决**（15 个双方改动文件，7 处内容冲突 + 1 处 modify/delete）：
  - `tests/runtime_files.sh`：取上游全新 owrt fixture 套件，保留本地 993/994 check_install 与 maofan 文案；
  - `compile_base.config`：采纳上游 autocore/adguardhome/xz-utils，保留本地 easytier 移出（仅 mini 启用）与 MaoFan 定制；
  - `992_set-wifi-uci.sh`：上游 hotplug created-list 流程 × 本地 ensure_wifi_config/has_custom_wifi 融合；
  - `luci_fixes.sh`：保留本地 MaoFan 清理（含 data/stun 路径），并入上游 ZWRT 守卫块；
    上游 `update_vantage` 已不在合并树被调用，vantage 迁移补丁维持删除（modify/delete 取删除）；
  - `source_sync.sh`：本地 `update_wolplus`/`build_wolplus_rdp_login` 与上游 `update_pbr` 双保留，update.sh 阶段表已同时调用；
  - `lib/common.sh` validate 清单：随上游删 smp_affinity，保留 993/994。
- **验证**：全部 shell `bash -n` 通过；`build_config/oaf/pbr_sync/tempinfo/wifi_defaults/feed_sync/runtime_files`
  测试在 Git Bash + Linux 权限模拟下全 PASS（覆盖 owrt mac80211.uc 补丁、legacy hook 移除、993/994 安装校验）。
  `repo_safety` 因 MSYS 把 /tmp 规范化为盘符路径而失败，合并前 HEAD 同样失败，属既有环境差异，预期 Linux CI 通过。
- **风险提示**：`d61d70b` 改变了无线默认值下发时机（首刷 radio 生成后即经 hotplug 钩子配置），
  建议下个构建周期真机验证亚瑟 AX1800 Pro / RE-CS-02 首刷与 nowifi↔wifi 互刷场景；
  `sysupgrade` 保留配置刷机不受影响（992 已配置过则跳过）。

### 2026-12-07：新增 994_enable_flow_offload，构建期强制开启流量卸载

- 需求：性能优先。硬件加速必须开启，接受看板流量统计精度下降。
- 问题定位：新固件 `/rom/etc/config/firewall` 已带上游新默认值 `flow_offloading=1 /
  flow_offloading_hw=1`，但 `sysupgrade` 保留配置时 `/etc/config/firewall` 作为 conffile
  沿用旧值 `0/0`，因此看板「流量加速」仍显示未开启。**改镜像默认值对保留配置刷机无效**。
- 方案：新增 `wrt_core/files/uci-defaults/994_enable_flow_offload`，在 `uci_apply_defaults`
  阶段主动把两个值抬到 1。uci-defaults 每次刷入后执行一次并自删，所以用户之后在 LuCI 里
  手动关闭可以长期保持，不会被每次开机覆盖（这是不用 `etc/init.d/boot` 补丁的原因）。
- 安全约束：脚本只升不降；`flow_offloading_hw` 仅在探测到硬件卸载后端
  （`qca_ppe`/`qca_nss_drv`/`qca_ssdk`/`mtk_ppe`/`gsw_ipq8000`）时才置 1，避免无后端机型
  因 flowtable `flags offload` 建不起来导致防火墙启动失败。探测时机安全：boot 序列中
  `kmodloader` 先于 `uci_apply_defaults`。
- 真机验证（RE-SS-01，r0-b516c96）：置 `0/0` 后执行脚本 -> `1/1`；重复执行幂等；
  探测到 `qca_ppe`；开启后 `flowtable ft { ... flags offload; counter }` 建立，
  fullcone 规则保留，网关/外网/DNS/HTTPS 全部正常，防火墙 running。
- 同期发现：owrt 分支有线路径已由 NSS-ECM 切换为 PPE（新增 `qca-ppe-qos`、
  `luci-app-qca-ppe-qos`，`/sys/module/qca_ppe` 为内核内建；不再有 `kmod-qca-nss-ecm`、
  `kmod-qca-mcs`、`kmod-qca-nss-drv*`），内核 6.18.55 -> 6.18.60。
  `/proc/kallsyms` 中 flow_offload 相关符号 49 个（含 `qca_ppe_cls_flower_stats`），
  可确认 PPE 已注册 flowtable 卸载回调。
- 未证实项：PPE 卸载后是否仍向 conntrack 回写字节计数。本机链路基本空闲，且测试机并不在这台路由器
  LAN 侧（其默认路由指向另一网段的上级网关），无法制造受控转发流量，故未测得。
  若看板速率明显低于实际，即为此项影响，属已接受的取舍。

### 2026-12-07：修复 MaoFan 源码构建丢失 init.d 可执行位

- 现象：真机刷入 nowifi_mini 新固件后，看板流量统计全空，`/etc/init.d/maofan-collector status`
  返回 `rc=126 Permission denied`，采集器未启动且未开机自启，`/tmp/maofan*` 历史文件不存在。
- 根因：上游仓库把 `packages/maofan-data/root/etc/init.d/maofan-collector` 记录为 git 模式
  `100644`（同目录其它脚本均为 `100755`）。`maofan-data/Makefile` 用 `$(CP) ./root/.` 安装，
  `CP` 保留源权限，故源码构建出的 ipk 内该脚本不可执行；而官方 release ipk 由
  `scripts/build-ipk.py` 打包时修正过权限，所以手工安装 release 包时一切正常。
- 修复：`update_maofan()` 在移入包目录后 `chmod 755` 该脚本，并加 `[ ! -x ]` 守卫，
  权限异常时直接终止构建，避免产出静默失效的固件。
- 同时确认的刷机注意事项：新固件 `/rom/etc/config/firewall` 已带上上游新默认值
  `flow_offloading=1 / flow_offloading_hw=1`，但因本次 `sysupgrade` 保留了旧配置，
  实际生效的 `/etc/config/firewall` 仍是 `0/0`，硬件加速因此显示为“未开启”。
  凡依赖上游默认值的行为，验证时都要对比 `/rom/etc/config/*` 与 `/etc/config/*`。
- 附带发现：切到 `owrt` 分支后有线路径由 NSS-ECM 改为 PPE（新增 `qca_ppe`、`qca-ppe-qos`、
  `luci-app-qca-ppe-qos`，不再有 `kmod-qca-nss-ecm`/`kmod-qca-mcs`/`kmod-qca-nss-drv*`），
  内核 `6.18.55 -> 6.18.60`。实测在临时表中使用 `flags offload` 可被内核接受，
  即硬件卸载后端可用。

### 2026-12-07：默认主题由 Vantage 替换为 MaoFan（猫点饭）

- 主题源由 `anothaDev/luci-theme-vantage` 换为 `huladabang/luci-theme-maofan`（v1.2.0），
  `wrt_core/modules/luci_fixes.sh` 的 `update_vantage()` 重写为 `update_maofan()`：克隆后从仓库
  `packages/` 子目录取包（Vantage 是仓库根目录），并校验主题 CSS、`menu-maofan.js` 与
  ucode 模板目录齐全后落入 `feeds/luci/themes/` 与 `feeds/luci/applications/`。
- 新增软件包（4 个）：

  **软件包名称**: `luci-theme-maofan`
  **作用**: LuCI 主题模板与 CSS（header/footer/sysauth ucode 模板、登录页、深浅模式、移动端样式）
  **风险点**: 非 OpenWrt/ImmortalWrt 官方包，独立仓库发版，跟进依赖上游作者；卸载脚本 `postrm`
  会在移除时把 `mediaurlbase` 重置回 bootstrap/argon
  **可能的冲突**: 与 `luci-theme-vantage`/`luci-app-vantage` 功能重叠，本项目已移除后者

  **软件包名称**: `luci-app-maofan`
  **作用**: 家庭网络仪表盘前端（看板视图、菜单、ACL），依赖 `luci-base` + `maofan-data`
  **风险点**: 自绘侧栏 `menu-maofan.js` 会改变原生菜单呈现方式
  **可能的冲突**: 与其它主题自带 dashboard 冲突；与 `luci-app-vantage` 的 dashboard 互斥

  **软件包名称**: `maofan-data`
  **作用**: ucode 遥测采集器 + NAT 探测 + 静态 IP 后端，开机自启 `maofan-collector`
  **风险点**: 常驻进程实测约占单核 3.6%（四核总 0.9%）、RSS 约 2MB；默认 `wallpaper_mode=bing`、
  `update_check=1`、`auto_nat=1` 会产生到 cn.bing.com / mao.fan / stun6.gou.fan 的外联；
  每 6 小时最多写一次 `/etc/maofan/daily-stats.json`（约 1.3KB）
  **可能的冲突**: 与硬件流卸载（NSS/PPE）互斥——被卸载的流量绕过 conntrack 字节计数，
  导致按设备与近 7 天流量统计偏低；依赖 `nf_conntrack_acct=1`（本项目固件默认已开启）

  **软件包名称**: `maofan-stun`
  **作用**: 单文件纯 C 的 RFC 5780 NAT 类型探测工具，供看板 NAT 卡片本地检测
  **风险点**: 随 `auto_nat=1` 每 12 小时向外部 STUN 服务器发起探测；如不需要可关闭 `auto_nat`
  **可能的冲突**: 无（`maofan-data` 未将其列为依赖，缺失时看板降级为在线检测链接）

- 移除软件包：

  **软件包名称**: `luci-theme-vantage`、`luci-app-vantage`
  **作用**: 此前的默认主题与 dashboard
  **移除原因**: 按需求替换为 MaoFan 主题
  **影响范围**: 旧固件保留配置升级到新固件时，`luci.main.mediaurlbase` 仍指向已不存在的
  `/luci-static/vantage`，由 `993_set-maofan-theme` 在首次启动改写回 MaoFan

- 工程改动清单：`wrt_core/update.sh`（`THEME_SET=maofan`、调用 `update_maofan`）、
  `wrt_core/modules/luci_fixes.sh`、`wrt_core/modules/feeds.sh`（feeds install 四个包）、
  `wrt_core/modules/default_settings.sh`（安装 993 脚本）、`wrt_core/modules/lib/common.sh`
  （运行时文件校验清单加入 993）、新增 `wrt_core/files/uci-defaults/993_set-maofan-theme`、
  `compile_base.config` 与 mini/nowifi_mini 配置各 1 行换 4 行、
  `tests/runtime_files.sh` 与 `tests/feed_index.sh` 同步、删除两个 Vantage 迁移补丁。
- 影响范围：`compile_base.config` 为全机型基础配置，本次主题替换对**所有机型**生效，
  非仅 jdcloud_ipq60xx。
- 验证：shell 语法检查与 `tests/runtime_files.sh` 通过情况见提交说明；真机 MaoFan v1.2.0
  已在 RE-SS-01 上完成 ipk 安装验证（46 页面扫描与 Vantage 基线一致、console 无报错）。

### 2026-12-07：统一 mini 变体的上游源码分支（main -> owrt）

- `jdcloud_ipq60xx_immwrt_mini.ini`、`jdcloud_ipq60xx_immwrt_nowifi_mini.ini` 的 `REPO_BRANCH`
  由 `main` 改为 `owrt`，与完整版 `jdcloud_ipq60xx_immwrt.ini` 对齐。仅改字段值，文件字节数不变。
- 原因：`VIKINGYFY/immortalwrt` 的 `main` 分支自 2026-10-15（`f9b0ce7`，即当前 mini 固件的构建基线）
  后停止更新，落后 `owrt` 2159 个提交、同时含 535 个 `owrt` 已不存在的旧 QCA 提交。mini 版继续
  锁 `main` 会与完整版在内核补丁、驱动基线、上游默认配置上静默分叉。
- 规范落地：AGENTS.md 新增「核心原则 4. 变体一致性原则」——mini 版仅允许在完整版基础上精简
  驱动与组件；`REPO_URL`/`REPO_BRANCH`/`BUILD_DIR` 必须跟随完整版，差异只允许出现在
  `CONFIG_FRAGMENTS` 与软件包增删。
- 同步修正本文档「1. 配置片段系统跟进」小节：原记录 `REPO_BRANCH=main` +
  `CONFIG_FRAGMENTS=nss,proxy` 与完整版实际内容（`owrt` + `nssppe,usb,emmc,docker_deps,proxy`）
  不符，属 2026-12-03 采纳上游新片段集合后未回写的遗留。
- **待观察的行为翻转**：`owrt` 分支上 firewall4 的 `002-default-enable-fullcone.patch` 已于
  2026-11-11 将默认值由 `flow_offloading=0 / flow_offloading_hw=0` 改为 `1 / 1`，即切换分支后
  **下次构建起三个变体都会默认开启硬件流卸载（NSS/PPE）**。被卸载的流量绕过内核 conntrack
  字节计数，而本机构建不具备硬件侧计数回写能力（`ecm.ko` 内无 conntrack sync / acct 相关符号，
  `qca_nss_drv` 参数中亦无对应开关），故看板的按设备速率、今日与近 7 天流量将明显偏低。
  若需保留统计精度，应新增 uci-defaults 显式关闭 flow offloading；否则接受精度下降换取转发性能。
- 验证：本次为 ini 字段替换 + 文档改动，未触发构建；未提交。

### 2026-12-03：合并 upstream/main e6f909a（14 提交，11-19 ~ 12-01）

- 上游要点：构建模块重构（package_source_updates.sh→source_sync.sh、新增 default_settings.sh/lib）、
  deconfig 统一 common 目录并拆分 usb/emmc/nssppe 片段、CI 缓存按源标识共享 + 自动清理工作流、
  新增 philips_ly1800_libwrt 机型、**重新启用 fix_rust_compile_error**（即上文 x64 host rust 404
  的上游修复，随本次合并自动带入，无需另行处理）。
- 本项目适配（合并提交 26ec87a）：
  - build.sh 采用上游 BUILD_ROOT 传参，保留第 5 参 `$Dev`（wolplus 的 GOARCH 注入依赖 BUILD_VARIANT）；
  - custom_feed/feed_fixes/verify 采纳上游清单（quickstart→netwiz、tcping 改由 passwall 直接源同步）；
  - compile_base 采纳上游 vlmcsd=y，保留本项目 luci-app-wol=n（与 wolplus 二选一）；
  - 非 mini 的 jdcloud_ipq60xx_immwrt.ini 采纳上游新片段集合 nssppe,usb,emmc,docker_deps,proxy；
  - nowifi 分支逻辑移植到上游新 default_settings.sh，`992_remove-wifi-uci.sh` 迁至
    `wrt_core/files/uci-defaults/`；992_set-wifi-uci.sh 同时保留上游 hotplug 就绪守卫与
    本项目 has_custom_wifi 守卫；
  - wolplus 集成的片段路径随目录统一改指 `deconfig/common/`，`wolplus.config` 片段经目录改名并入。
- 验证：全部 shell 语法检查通过；上游新增 tests/build_config.sh 等测试全 PASS；
  仿真 nowifi_mini 与 philips_ly1800_libwrt+fragment 场景 wol-rdp-login 注入正常。
### 2026-12-03：wolplus 端到端刷机验证与 add_fragments 支持

- 新增 `deconfig/fragments/wolplus.config`：任意机型可经 `add_fragments=wolplus` 启用 WolPlus，
  `build_wolplus_rdp_login()` 已支持识别 `ADD_CONFIG_FRAGMENTS` 环境变量（commit 605a31e）。
- **端到端验证通过**：RE-SS-01 真机刷入 run 46926138908 的 mini 固件（`luci-app-wolplus 2.2-20261203`，
  Go 版 wol-rdp-login 由 CI 自动注入），rtoken、rapi、NLA 会话创建功能全部正常。
- **amd64 分支 CI 验证**：run 47016237587（x64_immwrt + wolplus fragment）日志确认注入成功
  （`linux/amd64 5.1M`）；该 run 最终失败原因为 x64 配置下 host rustc-1.96.0 工具链编译错误
  （update.sh 中长期注释的 `fix_rust_compile_error` 相关），与 wolplus 集成无关，另行处理。
- **操作教训**：固件请从 Actions run 页面底部 Artifacts 下载（zip 名含构建日期）；
  GitHub Releases 页面条目可能严重过时（误刷 11-15 release 时 wolplus 回退为 feed 版 2.0、无 rtoken 功能）。

### 2026-12-03：wolplus RDP 登录组件改为 CI 现编注入（方式一）

**变更内容**：
- `wrt_core/modules/package_source_updates.sh`：`update_wolplus()` 克隆源码后新增
  `build_wolplus_rdp_login()`——按机型 deconfig 的 `CONFIG_TARGET_*` 推断 GOARCH，
  以 `CGO_ENABLED=0 go build` 现场编译 luci-app-wolplus 内置的 Go 版 RDP 登录组件
  （wol-rdp-go），产物注入 `root/usr/share/wolplus/wol-rdp-login`；
  无 go / 架构未知 / 编译失败时仅警告跳过，不阻断固件构建。
- `.github/workflows/build_wrt.yml`：补充 `jdcloud_ipq60xx_immwrt_mini`、
  `jdcloud_ipq60xx_immwrt_nowifi_mini` 机型选项（与 release_wrt.yml 对齐）。
- 依赖的上游改动（lymwhen/luci-app-wolplus 6977d60）：新增 Go 实现（grdp，纯交叉编译、
  覆盖 mips 等 Rust+ring 编不了的架构），`LUCI_PKGARCH` 恢复 `all`，postinst 移至
  `include luci.mk` 之前修复被 buildroot 忽略的问题；Rust 版保留可用。

**验证**：Actions run 46926138908（mini，无缓存冷构建）success，注入日志 `linux/arm64 4.7M`（8 秒）；
京东云亚瑟真机替换后 NLA 会话创建回归成功。

**影响范围**：仅 jdcloud_ipq60xx mini 两个配置启用了 luci-app-wolplus，其余机型行为不变；
RDP 登录组件自此随机型架构自动构建，不再依赖人工提交二进制。

### 2026-11-15：合并 upstream/main 63703f9

- 合并上游 `545dfed` 与 `63703f9`，无冲突
- x64 ImmortalWrt 构建分支由 `master` 调整为 `openwrt-25.12`
- 更新 Vantage 源码完整性检查，增加主题运行时资源目录校验
- 跟进 `luci-theme-vantage-bootstrap-migration.patch`，系统升级后自动修正残留的 Bootstrap 主题指针
- 本次上游合并未增加或减少软件包

### 2026-11-15：完善 Nowifi_mini 与 WiFi 互刷

- 新增 `nss_nowifi.config`，无 WiFi 版本保留有线 NSS，移除无线 Mesh/WiFi offload 配置
- 修正 Nowifi_mini 设备包配置，显式排除 ath11k 固件、ipq-wifi、wifi-scripts、wpad 和 hostapd
- 新增 `992_remove-wifi-uci.sh`，刷入 Nowifi_mini 后清除旧的 `radio0/radio1` 和无线网络配置
- 更新 `992_set-wifi-uci.sh`，刷回 WiFi 版本时自动重新探测并填充无线配置
- 构建脚本向 `update.sh` 传递版本名称，使 no-WiFi 初始化脚本只进入 Nowifi_mini 固件
- 保留 Vantage 所需的 `rpcd-mod-iwinfo` 与 `ucode-mod-nl80211` 运行依赖

### 2026-11-12：跟进 upstream/main

- 合并至 upstream/main `0624835`，包括新设备配置、Passwall/SmartDNS 修复、miniupnpd 同步和 Lucky 3.4.1
- 保留 `jdcloud_ipq60xx_immwrt_mini` 与 `jdcloud_ipq60xx_immwrt_nowifi_mini` 定制配置
- 保留 EasyTier、Zerotier、WolPlus 和无 WiFi 精简配置
- 默认主题切换为 Vantage，移除 Argon 主题源和相关初始化补丁
- 不引入 NetWiz，继续保留 quickstart/store/istorex 软件包源与修复逻辑
- 修正 Vantage 主题安装路径为 `$BUILD_DIR/feeds/...`，避免写入根目录 `/feeds`

---

## 版本说明

### WiFi 版本 (`jdcloud_ipq60xx_immwrt`)
- **配置文件**: `wrt_core/deconfig/jdcloud_ipq60xx_immwrt.config`
- **特点**: 包含完整无线驱动和固件，支持 WiFi 功能

### Nowifi_mini 版本 (`jdcloud_ipq60xx_immwrt_nowifi_mini`)
- **配置文件**: `wrt_core/deconfig/jdcloud_ipq60xx_immwrt_nowifi_mini.config`
- **NSS 配置**: `wrt_core/deconfig/fragments/nss_nowifi.config`
- **特点**: 移除无线驱动、固件、hostapd/wpa_supplicant 和无线配置生成，保留有线 NSS 加速，适合纯有线环境
- **互刷行为**: 刷入时清除已有无线配置；刷回 WiFi 版本时自动重建并填充无线配置

### Mini 版本 (`jdcloud_ipq60xx_immwrt_mini`)
- **配置文件**: `wrt_core/deconfig/jdcloud_ipq60xx_immwrt_mini.config`
- **特点**: 精简版，包含基本功能

---

## 后续跟进上游指南

### 1. 关注上游更新
- 定期检查上游 ZqinKing/wrt_release 的提交
- 特别关注 `wrt_core/` 目录的变化

### 2. 配置文件同步
- 对比上游 `jdcloud_ipq60xx_immwrt.config` 的变化
- 同步更新本项目的配置文件

### 3. 软件包更新
- 关注上游 `custom_feed` 的包列表变化
- 同步更新本项目的包配置

### 4. 新增设备支持
- 关注上游新增的设备支持
- 评估是否需要添加到本项目

### 5. 合并上游更新
```bash
# 获取上游更新
git fetch upstream

# 合并上游更新
git merge upstream/main

# 解决冲突（如有）
# ...

# 提交合并
git commit
```

---

## 相关链接

- **本项目**: https://github.com/lymwhen/wrt_release.git
- **上游项目**: https://github.com/ZqinKing/wrt_release.git
- **immortalwrt**: https://github.com/VIKINGYFY/immortalwrt.git
- **三方插件**: https://github.com/kenzok8/small-package.git
- **EasyTier 官方 LuCI**: https://github.com/EasyTier/luci-app-easytier
