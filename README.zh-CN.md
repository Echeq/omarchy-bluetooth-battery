[English](README.md) | 简体中文

# 蓝牙电池

> 一款第三方 Omarchy 栏小组件，按设备显示蓝牙电池标签、充电状态和最近连接记录。

## 演示

![蓝牙电池弹出面板](demo/preview-crop.png)

使用示例数据的静态预览。安装后的小组件会跟随当前 Omarchy 主题。

## 功能

- 每个已连接设备在栏中显示一个电池标签，最多 `maxBarDevices` 个，电量最低的排在最前，低于 `lowThreshold` 时变红。
- 按类别区分的图标和名称：耳机、真无线耳机、鼠标、键盘、麦克风、手机、音箱、游戏手柄、手表、电视，以及通用回退图标。
- 弹出面板展示已连接、已记住和附近的设备。
- 实时电池电量，带充电动画；粗略值或缓存值会以 `~` 标记。
- 为已记住的设备保留最近连接记录。
- 友好名称：当 BlueZ 报告的是 MAC、UUID 或类序列号名称时，回退为类别加短地址。
- 内联重命名，写入 BlueZ alias，因此名称会在各应用间保留。
- 详情视图，展示型号、地址、电池组件、充电状态、降噪模式、充电盒盖、适配器以及配对/受信任状态。
- 支持刷新、蓝牙开关，以及从弹出面板扫描/配对。

## 环境要求

- 搭载 `omarchy-shell`（Quickshell 0.3.x）及其栏的 Omarchy quattro。
- BlueZ，Omarchy 已自带。
- 可选：兼容 librepods 的守护进程，用于获取 AirPods 的 AACP 电池和降噪数据。

## 安装

克隆本仓库并运行安装脚本：

```bash
git clone https://github.com/Echeq/omarchy-bluetooth-battery.git
cd omarchy-bluetooth-battery
./scripts/install.sh
```

也可以直接用一条命令从仓库安装：

```bash
omarchy plugin add https://github.com/Echeq/omarchy-bluetooth-battery.git
omarchy plugin enable echeq.bluetooth-battery
omarchy bar put echeq.bluetooth-battery --section right
```

开发时如需符号链接，使用 `./scripts/install.sh --link`。手动步骤、持久化、更新和带注释的命令见[详细英文安装指南](docs/INSTALL.md)。

安装按用户进行：启用状态、栏位置和设置保存在 `~/.config/omarchy/shell.json` 中，重启和 Omarchy 更新后依然保留；见[持久化与更新](docs/INSTALL.md#persistence-and-updates)。

安装后的文件夹必须命名为 `echeq.bluetooth-battery`。

社区插件，与 Omarchy 项目无隶属关系。

## 替换系统自带的蓝牙小组件

本插件可以与 `omarchy.bluetooth` 并存，也可以替换它：

```bash
omarchy plugin disable omarchy.bluetooth --yes
```

系统自带的小组件会被禁用并从栏中移除；本插件保持启用和已放置状态。用以下命令还原：

```bash
omarchy plugin enable omarchy.bluetooth
omarchy bar put omarchy.bluetooth --section right
```

> 系统自带面板还提供忘记设备、音频输出切换和键盘导航。本插件侧重于电池、详情和连接。

## 使用

- **左键单击**栏小组件打开弹出面板；**右键单击**设备标签打开其详情。
- **单击设备行**（左右键均可）查看详情；用返回箭头返回。
- 在详情视图中**重命名**，即可设置 BlueZ alias。
- **刷新**会重新启动发现并重新加载守护进程和历史状态。
- **扫描 / 停止**和**配对 / 连接 / 断开**用于附近设备和已知设备。
- 弹出面板标题栏中的**电源开关**用于开关蓝牙。

## 配置

设置按栏小组件实例保存，存放在栏布局条目中。

| 键 | 类型 | 默认值 | 用途 |
| --- | --- | --- | --- |
| `lowThreshold` | 整数，1–80 | `20` | 低于该电量百分比的标签会变红。 |
| `maxBarDevices` | 整数，1–10 | `3` | 栏中最多显示的设备标签数。 |
| `showBarDevices` | 布尔值 | `true` | 每个设备显示一个标签；`false` 时只显示一个图标，取最低电量。也可在弹出面板中切换。 |

栏布局条目示例：

```json
{"id":"echeq.bluetooth-battery","lowThreshold":20,"maxBarDevices":3,"showBarDevices":true}
```

例如，可通过以下命令在 shell 中修改某个值：

```bash
omarchy bar set echeq.bluetooth-battery lowThreshold 25 --json
```

## 电池准确性

- BlueZ 只有在设备提供 `org.bluez.Battery1` 时才暴露电量；许多设备以 10% 为步长报告粗略值，且很少更新。
- 已记住的设备会以 `~` 显示最后已知值；详情视图会显示来源和时间（`AACP (librepods)`、`BlueZ` 或 `Last known`）。
- 由采样值上升推断出的充电状态只是近似值，15 分钟后失效；AACP 的充电状态是权威的。
- 任何软件都无法让设备报告得比其固件允许的更精确。

## AirPods 电池

BlueZ 对 AirPods 可能只暴露一个 `Battery1` 电量。兼容 librepods 的守护进程会通过 AACP 提供耳机、左右耳和充电盒电量以及降噪模式，只要耳机已连接，本插件就会优先使用这些数据。该守护进程是独立的，不随本插件打包。安装和安全说明见[详细英文安装指南](docs/INSTALL.md#airpods-and-the-librepods-daemon)。

## 故障排查

- `br-connection-page-timeout`：耳机无法访问。先将其从 iPhone 或 Mac 断开，开机并进入配对模式。
- 没有电量：BlueZ 可能没有暴露电量，AirPods 需要 librepods。`~` 值表示最后已知读数，并非实时值。
- 名称异常：重命名设备，或接受按类别和短地址的回退。
- AirPods Pro 显示两条组件电池条是刻意为之（左耳、右耳、充电盒）；AirPods Max 只显示一条。
- 插件缺失：运行 `omarchy-shell shell reloadPlugins`，再运行 `omarchy-shell shell rescanPlugins`，并检查 `omarchy plugin list`。

更多修复方法（包括还原到系统自带小组件）见[详细英文安装指南](docs/INSTALL.md#troubleshooting)。

## 开发

```bash
npm test
qmllint Panel.qml DeviceDetail.qml
omarchy plugin validate .
omarchy agent look plugin "$PWD"
```

使用 `./scripts/install.sh --link` 创建实时符号链接。在浏览器中打开 `demo/index.html` 查看静态预览。

## 贡献

提交拉取请求前请阅读 [CONTRIBUTING.md](CONTRIBUTING.md)，并遵守 [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)。安全漏洞请按 [SECURITY.md](SECURITY.md) 所述私下报告。

## 许可证

MIT。见 [LICENSE](LICENSE)。
