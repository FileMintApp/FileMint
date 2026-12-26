---
title: 安装 FileMint
description: 在 M 系列 Mac 上用 DMG 或 Homebrew 安装 FileMint，设置 Finder 菜单与文件夹授权，并了解后续更新方式。
pageClass: install-page
---

<!--@include: ./guide.md#doc-pages-->

# 安装 FileMint

正式版适用于 **M 系列 Mac，macOS 13.0 或更新版本**。首次安装可以下载安装包，也可以用 Homebrew。

<div class="doc-actions">
  <LatestRelease lang="zh" />
  <a href="#使用-homebrew-安装">用 Homebrew 安装</a>
  <a href="#后续更新">升级已有版本</a>
</div>

[快捷指令与启动器](https://github.com/FileMintApp/FileMint/blob/main/docs/SHORTCUTS_AND_LAUNCHERS.zh-CN.md)需 macOS 13.3 或更新版本。Intel Mac 请查看[旧版兼容说明](#后续更新)。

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

两种安装方式都需要手动启用 Finder 扩展。

1. 打开 FileMint 的 **Finder 与文件夹**，按提示启用扩展并选择哪些目录显示菜单。
2. 在 Finder 打开工作文件夹，在空白处右键选择 **新建文件**。首次写入需要授权时，在 macOS 选择器中确认工作目录。

[查看首次设置指南](./guide#先完成首次设置) · [查看右键菜单示例](./new-file)

文档模板和剪贴板操作也可以直接在主应用里试用。导入 Word 或 Excel 文档时，FileMint 会在本机保存独立副本。拷贝截图后，只有选择 **图片粘贴为文件…** 才会读取图片。选择 PNG 或 JPEG，核对预览后点击 **创建**。[查看创建与模板用法](./guide#在当前位置创建文件)

## 后续更新

打开 **关于 → 检查更新**。有新版时，先完成手头的创建或编辑，再选择 **更新并重启**。安装过程中 macOS 可能要求管理员授权。

**通用** 中的自动检查默认开启。FileMint 运行时，每七天最多请求一次版本信息；安装包在你选择更新时才会下载。关闭自动检查后仍可手动检查。

**旧版本与 Intel Mac。** 从 0.5.7 或 0.5.8 升级需先手动安装 0.5.9 或更新版本一次。Intel 支持止于 0.5.10，各旧版本保留原有的系统要求。完整的旧版更新说明和 DMG 校验命令见 [GitHub 安装文档](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)。
