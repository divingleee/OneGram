# OneGram 1克

**在 Mac 菜单栏一眼看清 CPU、GPU、内存（MEM）、网络上行和下行速率。遇到卡顿或网速变慢，点一下就能查到谁在后台下载、各进程用了多少 CPU 和内存。**

**[下载最新版][release]** · Apple 芯片 Mac · macOS 27 或更新版本

[![OneGram 的 CPU、GPU、内存和网络速率指标显示在 macOS 菜单栏中](docs/images/menu-bar.png)](docs/images/menu-bar.png)

![OneGram 独立进程监控窗口，显示下载速度、CPU 使用率、内存占用和端口号](docs/images/menu-bar-process-monitor.png)

## 看指标，找进程

- **日常看菜单栏。** CPU、GPU、内存和网络上下行速率分两行显示。可按需选择显示的指标。
- **卡顿或下载占满带宽时，点开进程监控。** 列表按下载速度、CPU 使用率、内存占用依次降序排列，默认显示前 20 个。可以按进程名或 App 名搜索，查看 PID 和本地端口，并退出或强制退出允许操作的进程。也可以在偏好设置中选择用独立窗口打开。
- **看完随手关掉。** 进程采样只在监控界面打开时运行。菜单栏指标和进程列表的刷新频率可以分别设置。

![OneGram 的退出进程确认弹窗，可选择退出、强制退出或取消](docs/images/menu-bar-process-monitor-close.png)

## 后台常驻实测

实测使用 OneGram v0.0.8 的 Release 构建。五项菜单栏指标全开，每 2 秒刷新，进程监控关闭，自动更新检查关闭。采样持续 3 分钟。

| 指标 | 本次实测 |
| --- | ---: |
| 平均 CPU 占用（单核满载为 100%） | **1.30%** |
| 物理内存占用（每秒采样，取中位数） | **48.5 MiB** |

## 反馈

欢迎[提交 GitHub Issue][issues]，或联系 `meiyoudidedizhu@gmail.com`。

开源协议为 [GPL v3](LICENSE)。

[release]: https://github.com/divingleee/OneGram/releases/latest
[issues]: https://github.com/divingleee/OneGram/issues
