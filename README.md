# OneGram 1克

**在 Mac 菜单栏看性能，点一下找出哪些进程在下载、哪些进程占用 CPU。**

**[下载最新版][release]** · Apple 芯片 Mac · macOS 27 或更新版本

[![OneGram 的 CPU、GPU、内存和网络速率指标显示在 macOS 菜单栏中](docs/images/menu-bar.png)](docs/images/menu-bar.png)

![OneGram 独立进程监控窗口，显示下载速度、CPU 使用率、内存占用和端口号](docs/images/menu-bar-process-monitor.png)

## 看指标，找进程

- **日常看菜单栏。** CPU、GPU、内存和网络上下行速率分两行显示。可按需选择显示的指标。
- **卡顿或下载占满带宽时，点开进程监控。** 列表按下载速度、CPU 使用率、内存占用依次降序排列，默认显示前 20 个。可以按进程名或 App 名搜索，查看 PID 和本地端口，并退出或强制退出允许操作的进程。也可以在偏好设置中选择用独立窗口打开。
- **看完随手关掉。** 进程采样只在监控界面打开时运行。菜单栏指标和进程列表的刷新频率可以分别设置。

## 后台常驻实测

在 Apple M4 Pro（24 GB 内存）、macOS 27.2.1 上测试 OneGram v0.0.8 的 Release 构建。五项菜单栏指标全开，每 2 秒刷新，进程监控关闭，自动更新检查关闭。采样持续 3 分钟。

| 指标 | 本次实测 |
| --- | ---: |
| 平均 CPU 占用（单核满载为 100%） | **1.30%** |
| 物理内存占用（每秒采样，取中位数） | **48.5 MiB** |

## 安装与更新

1. 在[最新版发布页][release]的 **Assets** 下下载 `OneGram-版本号.dmg`。
2. 打开 DMG，把 OneGram 拖到「应用程序」，然后启动。点击 macOS 菜单栏的 OneGram 图标打开进程监控。

在「偏好设置 → 通用」可切换简体中文和 English。默认使用简体中文，菜单栏指标始终使用英文缩写。

更新入口在「偏好设置 → 通用 → 软件更新」。默认在启动时和每天检查，也可以手动检查。有新版本时，「检查更新」会变成带红点的「立即更新」。安装包通过 SHA-256 校验后保存到「下载」并自动打开。退出 OneGram 后，把新版拖到「应用程序」替换。

## 反馈

欢迎[提交 GitHub Issue][issues]，或联系 `meiyoudidedizhu@gmail.com`。

<details>
<summary>采样机制与版本配置</summary>

- 菜单栏指标通过 Darwin、Mach 和 IOKit 系统接口读取。关闭的指标会跳过采集，全部关闭后停止菜单栏采样。
- 进程监控打开时使用 `ps`、`nettop` 和 `lsof` 采集数据。常驻菜单栏指标的采集不启动这些进程。
- 发布包显示完整的 Git tag。本地 Xcode 构建的默认版本由 [OneGramVersion.xcconfig](OneGramVersion.xcconfig) 配置。

</details>

开源协议为 [GPL v3](LICENSE)。

[release]: https://github.com/divingleee/OneGram/releases/latest
[issues]: https://github.com/divingleee/OneGram/issues
