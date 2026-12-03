# OneGram 1克

**轻如 1 克的 Mac 菜单栏监控工具。**

**界面简洁，操作简单，常驻超省资源。**

菜单栏一眼看清 CPU、GPU、内存占用、网络状态。

遇到卡顿或网速变慢，点一下就能查到谁在后台下载、各进程用了多少 CPU 和内存（进程监控数据只在监控界面打开时进行采集，其他时候不占用任何资源）。

**[下载最新版][release]** · Apple 芯片 Mac · macOS 27 或更新版本

**菜单栏看指标：**

[![OneGram 的 CPU、GPU、内存和网络速率指标显示在 macOS 菜单栏中](docs/images/menu-bar.png)](docs/images/menu-bar.png)

**进程监控界面：**

![OneGram 独立进程监控窗口，显示下载速度、CPU 使用率、内存占用和端口号](docs/images/menu-bar-process-monitor.png)

![OneGram 的退出进程确认弹窗，可选择退出、强制退出或取消](docs/images/menu-bar-process-monitor-close.png)

## 看指标，找进程

- **按需显示指标。** 菜单栏指标分两行紧凑展示，每一项都可以单独开启或关闭。
- **卡顿或下载占满带宽时，点开进程监控。** 列表按下载速度、CPU 使用率、内存占用依次降序排列，默认显示前 20 个。可以按进程名或 App 名搜索，查看 PID 和本地端口，并退出或强制退出允许操作的进程。也可以在偏好设置中选择用独立窗口打开。
- **分别设置刷新频率。** 菜单栏指标和进程列可以配置自己的刷新间隔。

## 后台常驻实测

实测五项菜单栏指标全开，每 2 秒刷新，采样持续 3 分钟。

| 指标 | 本次实测 |
| --- | ---: |
| 平均 CPU 占用（单核满载为 100%） | **1.30%** |
| 物理内存占用（每秒采样，取中位数） | **48.5 MiB** |

## 支持 OneGram

如果 OneGram 帮你省下了一点排查卡顿的时间，欢迎随心请我喝杯咖啡。每一份支持，都是我继续维护和打磨它的动力。

<p align="center">
  <img src="docs/images/wechat-pay.png" alt="微信收款码" width="400">
</p>

## 反馈

欢迎[提交 GitHub Issue][issues]，或联系 `meiyoudidedizhu@gmail.com`。

开源协议为 [GPL v3](LICENSE)。

[release]: https://github.com/divingleee/OneGram/releases/latest
[issues]: https://github.com/divingleee/OneGram/issues
