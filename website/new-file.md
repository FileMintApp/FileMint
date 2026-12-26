---
title: Mac Finder 右键新建文件
description: 在 Mac 的 Finder 右键菜单直接新建 TXT、Markdown、Word 或 Excel 文件，把剪贴板中的截图保存为 PNG 或 JPEG。查看 FileMint 的实机菜单和模板用法。
pageClass: new-file-page
aside: false
---

<script setup>
import { withBase } from 'vitepress'
import { LATEST_RELEASE_URL } from './.vitepress/theme/release.mjs'
</script>

<!--@include: ./guide.md#doc-pages-->

# Mac Finder 右键新建文件

在 Finder 的文件夹空白处右键，从 **新建文件** 里选 TXT、Markdown、Word 或 Excel。新文件会直接出现在当前目录。

<div class="doc-actions">
  <a class="new-file-download" :href="LATEST_RELEASE_URL">下载 macOS 版</a>
  <a :href="withBase('/install.html')">查看安装步骤</a>
</div>

<p class="doc-meta">M 系列 Mac · macOS 13.0 及以上 · 个人及非商业使用免费</p>

<figure id="finder-demo" class="new-file-menu">
  <video controls playsinline preload="none" width="1920" height="1080" aria-label="Finder 右键新建、批量重命名、图片压缩和 OCR" aria-describedby="finder-description"
    :poster="withBase('/images/current/finder-poster.webp')">
    <source :src="withBase('/videos/filemint-finder-zh.mp4')" type="video/mp4">
    <a :href="withBase('/videos/filemint-finder-zh.mp4')">MP4</a>
  </video>
  <figcaption id="finder-description">25 秒 · 中文界面，无声。先右键新建 Markdown 文件，再批量重命名照片、压缩图片、提取图片文字。后三段结合 Finder 菜单截图与开发版窗口实录。请先在「文件（夹）工具」和「资源工具」中启用相应菜单。</figcaption>
</figure>

<figure class="new-file-menu">
  <a :href="withBase('/images/finder-create-menu-zh.jpg')" target="_blank" rel="noopener noreferrer">
    <img :src="withBase('/images/finder-create-menu-zh.jpg')" width="920" height="365" fetchpriority="high" alt="查看原图。Finder 右键菜单展开了「新建文件」子菜单，其中有文本和 Markdown 选项。">
  </a>
  <figcaption>示例菜单显示文本和 Markdown。可在「模板与类型」中选择菜单里出现的格式。</figcaption>
</figure>

## 创建第一份文件

1. 打开 FileMint，在 **Finder 与文件夹** 按提示启用 Finder 扩展，并确认当前文件夹在菜单显示范围内。
2. 回到 Finder，在该文件夹的**空白处**右键，选择 **新建文件 → Markdown (.md)** 或其他已启用的格式。
3. 如果 macOS 提示授权，在系统选择器中确认该文件夹。创建完成后，文件会出现在你刚才右键的位置。

想先写好名字和内容，可以选 **新建文件…**，填写文件名、格式与正文。按 <span class="doc-chord"><kbd>⌘</kbd> <kbd>↩</kbd></span> 创建，按 <kbd>Esc</kbd> 放弃草稿。

[查看 Finder 首次设置](./guide#先完成首次设置) · [制作自己的模板](./guide#保存常用模板)

在 NAS 的共享目录工作？先在 Finder 连接共享目录，再手动添加菜单位置。[查看 SMB 共享目录的使用提示](./guide#smb)

## 把剪贴板内容保存到当前文件夹

- **文字**　拷贝一段文字，在 Finder 右键选择 **新建文件 → 从剪贴板新建…**。可以改成 `.md` 等文本格式，核对正文后点击 **创建**。
- **截图**　拷贝一张截图，选择 **新建文件 → 图片粘贴为文件…**。默认的 PNG 保留透明区域，改选 JPEG 会将透明区域填成白色。核对图片尺寸、名称和位置后点击 **创建**。

[查看剪贴板图片用法](./guide#clipboard-image) · [按大小上限导出 JPEG](./guide#jpeg-limit)

## 用 Word 或 Excel 模板

右键选择 **Word 文档** 或 **Excel 工作簿**，即可创建空白文档或含一个空白工作表的工作簿。两项在全新安装时默认启用。生成这些文件无需安装 Microsoft Office。

也可以在 **模板与类型 → 管理 → 导入文档模板…** 导入自己的 `.docx` 或 `.xlsx`。FileMint 会在本机保存模板副本，下次右键新建时沿用它的内容和格式。[查看文档模板用法](./guide#create-word-excel-in-finder)

## 从一份简报到整个项目

只需要一份简报时，给模板设置[文件名规则](./guide#filename-rules)。从 Finder 选择它，文件名就能带上项目名和 UTC 日期。缺少项目名时会先打开草稿，等你填好再创建。

还需要资料目录和预算表时，在 FileMint 的 **模板与类型 → 项目目录** 保存[项目目录模板](./guide#project-folders)。开启[项目变量](./guide#project-variables)，输入客户和项目名，预览路径和起始文本后一次创建。
