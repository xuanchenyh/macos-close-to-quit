# macOS Close to Quit · 关闭即退出

一个 Windows 风格的 macOS 窗口管理小工具：关闭某个应用的**最后一个窗口**时，正常退出该应用，而不是让进程一直驻留。可以通过原生 AppKit 面板对每个应用单独开启或关闭。

## 功能

- 搜索本机安装的应用，逐个设置「关闭即退出」，默认全部关闭，只有你明确勾选的应用才纳入规则。
- 保留最小化窗口、其他打开窗口以及原生保存确认；不强杀进程。
- 保留 Finder、Hammerspoon 等必要系统组件运行；聊天、音乐、VPN 等后台软件建议不勾选。
- 兼容部分窗口事件通知不可靠的系统：事件监听 + 低频检测；息屏及系统睡眠时暂停检测。
- 设置保存在本地，即时读取，无账号、无遥测、无网络请求。没有自动最大化或全屏功能。

## 安装（源码构建）

要求：macOS 12 或以上，Xcode Command Line Tools（`xcode-select --install`），[Hammerspoon](https://www.hammerspoon.org/)（需要在系统设置 → 隐私与安全性 → 辅助功能中自行授权）。已在 ARM64 OPPO Pad Mini macOS 移植环境验证核心功能；其他系统及 Intel 设备尚未实机验证。

```sh
git clone https://github.com/xuanchenyh/macos-close-to-quit.git
cd macos-close-to-quit
bash install.sh
```

安装脚本不需要 sudo，会编译本地原生应用、验证自测、将应用放到 `~/Applications/CloseToQuit.app`，并将 Hammerspoon 模块安装在 `~/.hammerspoon/close-to-quit/`。原有 `init.lua` 会先备份，安装脚本仅追加一个有标记的加载区块，不会覆盖已有快捷键设置。

1. 在 Hammerspoon 菜单选择 **Reload Config**，如需要开机使用，请自行启用 Hammerspoon 的登录启动。
2. 打开「关闭即退出」，在列表中启用指定应用。
3. 点击红色 × 关闭最后一个窗口，规则会在短暂等待后请求正常退出。黄色 − 仅最小化。

只构建不安装：`bash install.sh --build-only`。

### 注意事项

退出使用 Hammerspoon 的正常退出接口，并非强制终止。多桌面、隐藏窗口或特殊应用窗口可能由于系统 API 限制而被保守跳过，个别程序自己的后台服务也可能独立于主应用继续运行。不要将有重要后台任务的应用加入规则。对于自带关闭后退出行为的应用，不需要额外启用。

引擎仅查询已启用应用的窗口状态、处理关闭按钮或关闭窗口快捷键；不会保存输入内容或窗口标题。设置及状态文件均留在 `~/.hammerspoon/close-to-quit/`。不同安装初次启动全部选项关闭，不包含任何作者设备的配置。

### 卸载

退出面板，在 `~/.hammerspoon/init.lua` 删除 `# CLOSE_TO_QUIT_MANAGED BEGIN` 与 `END`（含区块），Reload Config。将 `~/Applications/CloseToQuit.app` 移入废纸篓；若不再需要规则配置，可自行移除 `~/.hammerspoon/close-to-quit/`。

## English

A lightweight, per-app **close-last-window-to-quit** preference panel with a Hammerspoon backend. All rules are opt-in. Uses graceful termination and preserves minimized windows; no forced process kills, automatic maximizing, or telemetry. Build from source with `bash install.sh` on macOS 12+ with Hammerspoon and Xcode Command Line Tools. Reload Hammerspoon and choose individual applications in the panel.

## License

MIT.
