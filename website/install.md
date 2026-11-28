---
title: 安装 FileMint
description: 在 M 系列 Mac 上用 DMG 或 Homebrew 安装 FileMint，设置 Finder 菜单与文件夹授权，并了解后续更新方式。
---

# 安装 FileMint

当前正式版适用于 **M 系列 Mac，macOS 13.0 或更新版本**。快捷指令和启动器集成单独要求 macOS 13.3 或更新版本。[查看快捷指令与启动器说明](https://github.com/FileMintApp/FileMint/blob/main/docs/SHORTCUTS_AND_LAUNCHERS.zh-CN.md)

<LatestRelease lang="zh" />

## 首次安装

### 下载安装包

1. 在 [GitHub Releases](https://github.com/FileMintApp/FileMint/releases/latest) 下载最新正式版的 DMG。正式安装包使用 Developer ID 签名，并随包附带 Apple 公证票据。
2. 打开 DMG，把 **FileMint** 拖入 **应用程序**，然后推出安装磁盘。
3. 从「应用程序」启动 FileMint。点击侧栏的 **新建文件…** 可以直接开始。

### 使用 Homebrew 安装

全新安装可运行以下命令。已经手动安装的用户可继续使用应用内更新。[FileMint Homebrew tap](https://github.com/FileMintApp/homebrew-tap)

```sh
brew install --cask filemintapp/tap/filemint
```

### 在 Finder 里开始使用

打开 FileMint 的 **Finder 与文件夹** 启用扩展，并选择哪些目录显示菜单。然后在 Finder 中打开一个工作文件夹，在空白处右键选择 **新建文件**。首次写入需要授权时，在 macOS 选择器中确认工作目录。Homebrew 安装同样需要这些步骤。[查看首次设置指南](./guide#先完成首次设置)

文档模板和剪贴板操作都可直接试用。导入 Word 或 Excel 文档时会在本机保存独立副本；拷贝一张截图后，只有选择 **图片粘贴为文件…** 才会读取图片，核对预览后点击 **创建** 即保存为 PNG。[查看创建与模板用法](./guide#在当前位置创建文件)

## 后续更新

打开 **关于 → 检查更新**。有新版时，先完成手头的创建或编辑，再选择 **更新并重启**。安装过程中 macOS 可能要求管理员授权。

**通用** 中的自动检查默认开启。FileMint 运行时，每七天最多请求一次版本信息；安装包在你选择更新时才会下载。关闭自动检查后仍可手动检查。

**旧版本与 Intel Mac。** 从 0.5.7 或 0.5.8 升级需先手动安装 0.5.9 或更新版本一次。Intel 支持止于 0.5.10，各旧版本保留原有的系统要求。完整的旧版更新说明和 DMG 校验命令见 [GitHub 安装文档](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)。
