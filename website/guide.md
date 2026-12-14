---
title: FileMint 使用指南
description: 设置 FileDraw 和 Finder 菜单，拖出文件、从模板创建项目、复用重命名预设、扫描二维码，或一次导出多种图片尺寸。
pageClass: guide-page
---

<script setup>
import { withBase } from 'vitepress'
</script>

<!-- #region doc-pages -->
<nav class="doc-pages" aria-label="FileMint 文档">
  <a href="./install.html" :aria-current="$frontmatter.pageClass === 'install-page' ? 'page' : undefined">安装与更新</a>
  <a href="./new-file.html" :aria-current="$frontmatter.pageClass === 'new-file-page' ? 'page' : undefined">新建文件</a>
  <a href="./guide.html" :aria-current="$frontmatter.pageClass === 'guide-page' ? 'page' : undefined">使用指南</a>
  <a href="./privacy.html" :aria-current="$frontmatter.pageClass === 'privacy-page' ? 'page' : undefined">隐私</a>
</nav>
<!-- #endregion doc-pages -->

# FileMint 使用指南

从屏幕边缘打开文件夹，在 Finder 里新建文档，或用键盘找到一份模板。选择你手头的任务，从对应步骤开始。

<small class="doc-build-note">部分截图来自开发版，使用示例文件和设置。</small>

<nav class="doc-jumps" aria-label="常用任务">
  <a href="#file-drawer">浏览文件</a>
  <a href="#先完成首次设置">启用 Finder 菜单</a>
  <a href="#保存常用模板">设置模板</a>
  <a href="#project-folders">项目目录</a>
  <a href="#批量重命名">批量改名</a>
  <a href="#处理图片与提取文字">处理图片</a>
  <a href="#scan-qr-code">扫描二维码</a>
  <a href="#遇到问题时">排查问题</a>
</nav>

## 从屏幕边缘打开 FileDraw {#file-drawer}

还没安装？[在线体验 FileDraw](./filedraw-demo)，用示例文件试试八个抽屉位置、名称筛选和快速查看。演示不会读取 Mac 上的文件。

1. 在 **扩展功能 → 文件抽屉** 开启抽屉。它默认关闭。
2. 点击 **打开文件抽屉**，或在 FileMint 运行时按 <span class="doc-chord"><kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>D</kbd></span>（Control + Option + D）。也可以在快捷搜索中输入 **FileDraw** 后按回车。
3. 在左侧选择文件夹。如果 macOS 请求授权，在选择器中确认要访问的目录。

<a class="doc-shot" :href="withBase('/images/current/drawer-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/drawer-zh.webp')" width="1312" height="1136" fetchpriority="high" alt="文件抽屉打开「海岸手记」文件夹，位置列表在左，文件和子文件夹在右">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

| 想做什么 | 在抽屉中这样做 |
| --- | --- |
| 进入或离开文件夹 | 用 ↑ ↓ 选择，→ 进入文件夹，← 返回上一级。⌘0 可以跳到其他位置。 |
| 按文件名查找 | ⌘F 输入当前文件夹里的文件名，Return 选中第一条结果。Esc 回到列表并保留筛选。 |
| 连续预览文件 | 选中文件后按空格打开大预览，用 ↑ ↓ 切换文件。Tab 进入预览内容，Esc 回到列表。 |
| 重命名 | 选中单个项目后按 Return 原地编辑名称，再按 Return 保存。 |
| 拷贝路径、移动或用 App 打开 | 选中项目后按 ⌘K，按操作名称筛选，再按 Return 执行。 |

在 **文件抽屉 → 外观 → 出现位置** 选择屏幕边缘或角落，宽度和高度可分别调整。抽屉默认记住上次位置，也可以设定每次打开时的目录。在文件列表按 ⌘⌥1、⌘⌥2、⌘⌥3 可切换图标、列表和紧凑列表。

### 从 FileDraw 直接拖到 App {#drawer-drag}

<p class="doc-tip">仅在 Mac 版 FileDraw 中提供</p>

在图标、列表或紧凑列表中，按住文件或文件夹就能拖出，无需先加入收集区。多选后，从任一选中项开始拖动即可拖出整组。从未选中的项目开始拖动，只会拖出这一项。

| 拖到哪里 | 会发生什么 |
| --- | --- |
| App 图标 | 用该 App 打开它支持的项目。例如，把 PNG 图片拖到 Finder 里的「预览」图标上打开。 |
| 已打开的 App 窗口 | 拖到窗口内接受文件的区域。能否打开、预览或导入，取决于接收 App 和放下的位置。 |
| Finder 目标文件夹的空白处 | 拷贝到目标文件夹，原件留在原处。 |
| FileDraw 内的子文件夹 | 将所选项目移入该文件夹。 |

直接拖出支持本机可用的普通文件和文件夹。选区里有替身、符号链接、程序包或未下载项时，整组都无法拖到其他 App。请先取消选择这些项目，或等下载完成后再拖。拖动时按 **Esc** 可取消。

### 跨文件夹收集 {#drawer-collection}

<p class="doc-tip">仅在 Mac 版 FileDraw 中提供，网页演示不含收集区</p>

1. 在文件列表中选中项目，按 ⇧⌘S 或选择 **加入收集区**。切换到其他文件夹继续添加。点击抽屉底部的收集数量可展开名称和来源。建议固定抽屉，方便在多个窗口之间操作。
2. 要在 Finder 中拷贝，先打开目标文件夹，再按住抽屉底部的 **整组拖出**，拖到 Finder 窗口的空白处。拖放后原件和收集区中的项目都会保留。
3. 也可以在抽屉里进入一个与来源不同的文件夹，选择 **拷贝到此处**（窄窗口下为双文档图标）。若有同名项、目标已存在或来源被替换，先移除冲突项或换目录。拷贝成功的项目会离开收集区，未完成的项目会保留。

同一会话最多 100 项，重复加入同一项只保留一份。支持本地可用的普通文件与文件夹，排除替身、链接、应用包和未下载项。关闭抽屉即清空收集区。移除或清空收集项不会删除原件。

**等待下载完成时**，可以让抽屉停在「下载」目录。文件名变化后，当前列表会自动刷新，并保留筛选和排序。切换目录或关闭抽屉后就会停止关注原目录。

## 让 Finder 显示 FileMint 菜单 {#先完成首次设置}

1. 从「应用程序」打开 FileMint。在 **Finder 与文件夹** 查看扩展状态，按提示进入系统设置并启用 FileMint。macOS 15 及以后通常在 **通用 → 登录项与扩展 → Finder**，较早版本在 **隐私与安全性 → 扩展**。
2. 回到 **Finder 与文件夹**，确认工作目录在菜单显示范围内。切到 Finder，在该文件夹的**空白处**右键，应能看到 **新建文件**。
3. 创建或处理文件时，若 macOS 要求授权，在选择器中确认提示的文件夹。也可以在 **文件访问 → 授权其他文件夹…** 提前选好工作目录。菜单显示位置与实际读写授权分别管理。

**磁盘根目录授权** 是可选项。只处理一个工作目录时，授权该目录即可。如果选择根目录授权，请在系统选择器中选择磁盘根目录 `/`。macOS 自身的访问限制仍然适用。

只用主应用时，可以从侧栏打开 **新建文件…**，也可以在 **资源工具 → 使用工具** 中选图。[查看 Finder 右键菜单示例](./new-file)

### 在外接磁盘上使用 Finder 菜单 {#external-disks}

<p class="doc-tip">默认关闭</p>

在 **Finder 与文件夹** 打开 **在外接磁盘显示右键菜单**。接入支持的本地外接硬盘或 U 盘后，在 Finder 打开盘上的文件夹并右键。Finder 可能会更改磁盘的侧栏图标。

这个开关只控制菜单显示范围。处理文件时仍可能需要授权。磁盘映像和网络共享不会自动加入，可按需手动添加工作目录。关闭开关后，手动添加的位置仍然保留。

### 创建第一个文件 {#first-file}

在 **通用 → 创建第一个文件** 查看步骤。已有配置的用户点击 **查看步骤** 即可展开。按提示去系统设置启用 Finder 扩展，回到 FileMint 查看实际状态。若现在不方便设置，可点击 **稍后继续**。

选择 **授权**，只选需要的工作文件夹。FileMint 会核对已保存的授权和当前写入权限。授权不会把文件夹加入 Finder 菜单范围，需要时请在 **Finder 与文件夹** 添加。

在 Finder 里新建文件，或直接点击引导中的 **新建文件…** 打开草稿。核对保存位置，点击 **创建**。引导展开期间首次保存成功后会显示实际文件名。取消或写入失败时可以重试。关闭应用后，创建结果会清空，已保存的设置和授权会保留。

## 在当前位置创建文件

### 一步创建常用格式

在 Finder 文件夹空白处或桌面右键，选择 **新建文件 → Markdown (.md)** 等已启用的格式。文件立即出现在刚才右键的位置，同名时默认自动编号。

### 自己填写名称与内容

选择 **新建文件 → 新建文件…**，输入完整名称，例如 `项目简报.md`。核对格式和保存位置，写下正文，再点击 **创建**。从主应用、菜单栏或快捷搜索进入时也会直接打开草稿，可以在面板内改目的地。

<a class="doc-shot doc-portrait" :href="withBase('/images/current/create-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/create-zh.webp')" width="1160" height="1108" loading="lazy" alt="Markdown 草稿中的默认文件名、保存位置及可编辑正文">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

- **文件名。** 输入完整名称会同步后缀，改选格式会更新文件名。文本会按原文保存。需要 Word 或 Excel 时请选用对应的文档模板。
- **键盘。** Tab 和 Shift-Tab 切换控件，正文里的 Return 插入换行。按 <span class="doc-chord"><kbd>⌘</kbd> <kbd>↩</kbd></span> 创建，按 <kbd>Esc</kbd> 放弃草稿。

### 从剪贴板新建文本文件

拷贝一段纯文本，在 Finder、菜单栏或主应用选择 **从剪贴板新建…**。FileMint 读取一次并填入草稿。检查文件名和正文后点击 **创建**。这个入口接受一项非空纯文本。粘贴拷贝的文件时，请用 Finder 自身的粘贴操作。

### 把剪贴板图片变成 PNG

拷贝截图或位图后，在侧栏的新建菜单或 Finder 的 **新建文件** 中选择 **图片粘贴为文件…**。确认预览、名称和目的地后点击 **创建**，同名 PNG 会自动编号。取消会丢弃预览。

### 保存常用模板

在 **文件创建 → 模板与类型** 中选择一个模板，在右侧查看默认文件名、编辑内容和 Finder 菜单位置。有多个同后缀模板时，可在左侧 **管理** 中指定默认项。顶部筛选器只改变眼前显示的列表。

<a class="doc-shot" :href="withBase('/images/current/templates-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/templates-zh.webp')" width="2080" height="1440" loading="lazy" alt="在模板库中选中「项目简报」，右侧显示正文预览、默认文件名和 Finder 菜单位置">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

要做一份自己的项目简报模板，点击 **新建模板**，把后缀填为 `md`，填写默认文件名与正文，保存并启用。在 Finder 菜单中选它会直接创建，在快捷搜索中选它则先打开草稿。要分享或备份模板，可在 **管理** 中选择导出，导入时先核对预览。

### 给模板分组、置顶和搜索 {#template-library}

<a class="doc-shot" :href="withBase('/images/current/library-zh.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/library-zh.png')" width="2080" height="1440" loading="lazy" alt="项目简报已置顶，模板库上方显示搜索和分组筛选">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

1. 在 **模板与类型 → 编辑模板** 填写分组名，或点击 **选择已有分组** 后保存。文本和 Office 模板都能分组。改分组只影响当前模板。
2. 在模板库输入名称或后缀，比如 `.md`。可叠加分组和启用状态筛选。同一后缀的不同模板分别显示。
3. 选中已启用的模板，点击 **置顶**。用拖动手柄或 **管理 → 上移 / 下移** 调整置顶项之间的顺序。置顶不会改变 Finder 顺序和默认模板。停用或移除模板会取消置顶。

### 一次创建项目目录和起始文件 {#project-folders}

打开 **模板与类型 → 项目目录**。首次使用会直接进入编辑器，已有目录模板时选择 **新建结构**。在 **目录模板名称** 中填入「采风项目」，修改示例行，用 **添加一行** 补齐下表内容。

| 相对路径 | 起始模板 |
| --- | --- |
| `资料` | 文件夹 |
| `笔记/简报.md` | Markdown |
| `预算.xlsx` | Excel 工作簿 |

1. 点击 **保存**。只填写相对路径，文件夹末尾不加斜杠。缺少的父目录会自动补齐。文件要写全后缀并选择对应的已启用模板。
2. 将新文件夹命名为「海岸手记」，名称不要以点号开头。点击 **选择位置…** 选一个本机上层文件夹。点击 **预览**，核对目标、完整目录结构和起始模板。此时还没有写入。
3. 核对后点击 **创建项目** 或按 ⌘↩。起始文件使用表中指定的名称。文本正文按实际文件名和本次预览时间生成，Office 文件保留原模板的内容和格式。已有同名项目时，请换名称或位置，FileMint 不会合并或覆盖。

最多保存 64 套结构。每套包含 1–128 个项目（含自动补齐的父目录），最多 12 层，总内容不超过 128 MiB。每层名称最多 255 个 UTF-8 字节。请选择可写的本地普通目录，避开符号链接、应用包和云端占位目录。模板停用或删除后，请重新编辑结构并选择可用模板。

确认创建后，可在最终写入完成前取消。若临时内容被其他程序改动，FileMint 会保留不能安全清理的项目。按提示在所选目录中按 ⇧⌘. 查看隐藏项，核对内容后再处理。

### 用项目变量填写路径和正文 {#project-variables}

<p class="doc-tip">每套项目目录模板可单独开启</p>

1. 在 **模板与类型 → 项目目录** 编辑[上面的目录模板](#project-folders)，勾选 **使用项目变量**。根目录名称必须包含 <code v-pre>{{project}}</code>，例如 <code v-pre>{{client}}-{{project}}</code>。
2. 把简报的相对路径改为 <code v-pre>{{year}}/{{project}}-{{date}}.md</code>，保留固定的文件后缀。起始文本模板也可使用这四个变量。Word 和 Excel 只替换路径中的变量，文档内容保持原样。
3. 保存结构，填入项目「海岸」、客户「松林」，选择 UTC 日期 2026 年 1 月 1 日和保存位置。点击 **预览**，简报路径应为 `松林-海岸/2026/海岸-2026-01-01.md`。展开文本行可查看正文开头，核对后点击 **创建项目**。

<a class="doc-shot" :href="withBase('/images/current/project-folders-zh.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/project-folders-zh.png')" width="1340" height="1070" loading="lazy" alt="项目目录编辑器已勾选「使用项目变量」，根目录名称下方列出可用变量，示例行是资料文件夹和 README.md">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

引用客户变量时必须填写客户名。修改输入后需重新预览。未开启变量的结构仍按原样使用路径。单个文件的[文件名规则](#filename-rules)仅支持项目名、日期和年份。

### 用日期和项目名生成文件名 {#filename-rules}

1. 在 **模板与类型** 选中文本或 Office 模板，点击 **编辑模板**。在 **默认文件名** 下点击 **日期**、**年份** 或 **项目**，也可以直接输入 <code v-pre>{{date}}</code>、<code v-pre>{{year}}</code> 或 <code v-pre>{{project}}</code>。日期与年份按 UTC 计算。
2. 例如，把规则设为 <code v-pre>简报-{{project}}-{{date}}.md</code>，默认项目填「海岸」。在示例日期 2026 年 1 月 1 日，文件名会显示为 **简报-海岸-2026-01-01.md**。
3. 希望每次都填项目名，就把 **默认项目** 留空。此时预览里的 FileMint 只是示例。保存模板后，在 Finder 选中它会先打开草稿。填入项目，核对名称，再点击 **创建**。

<a class="doc-shot doc-portrait" :href="withBase('/images/current/filename-rule-zh.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/filename-rule-zh.png')" width="940" height="1138" loading="lazy" alt="模板编辑器在默认文件名下方显示插入变量的按钮、默认项目和按 UTC 生成的文件名示例">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

旧模板中的花括号会原样保留。要启用规则，请在编辑器中勾选 **展开变量**。

在草稿中临时改项目不会修改模板。也可以直接输入完整文件名，手填的花括号会原样保留。需要重新生成时，点击 **恢复规则**。未编辑的正文中，<code v-pre>{{fileName}}</code> 会使用最终写入的名称，包括同名时自动加上的编号。

**分享前检查默认项目。** 导出的模板包会包含文件名规则及其默认项目。只想分享规则时，可先复制模板，清空副本的默认项目，再导出副本。

### 在 Mac Finder 右键新建 Word 或 Excel 文件 {#create-word-excel-in-finder}

1. 在 **模板与类型** 启用 **Word 文档** 或 **Excel 工作簿**。全新安装默认启用这两项。
2. 在 Finder 文件夹空白处右键，从 **新建文件** 选择对应模板。Word 文档为空白，Excel 工作簿含一个空白工作表。创建时无需安装 Microsoft Office。
3. 如需沿用已有的周报或预算表，在模板库的 **管理 → 导入文档模板…** 选择 `.docx` 或 `.xlsx`。FileMint 在本地保存独立副本，以后用它新建的文件会带上原文档的内容和格式。

## 用快捷搜索找到操作、模板和设置

在 FileMint 按 <span class="doc-chord"><kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>K</kbd></span>，或从 **文件 → 快捷搜索…** 打开搜索。输入模板名称，按 ↑ ↓ 选中并按 Return，会直接进入该模板的创建草稿。还可以找新建操作、收藏的文件与文件夹、设置页面。

<a class="doc-shot" :href="withBase('/images/current/search-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/search-zh.webp')" width="1360" height="1000" loading="lazy" alt="快捷搜索输入「项目」，匹配到项目简报模板和两个已收藏的文件">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

⌘1 至 ⌘5 切换「全部」及四个分类。Esc 收起面板并保留这次查询，成功执行操作后清空。搜索只匹配 FileMint 已有的项目。

也可以从设置侧栏顶部打开快捷搜索。搜「文件名规则」可进入「模板与类型」，搜「扫码」可进入「文件（夹）工具」。实际[扫描二维码](#scan-qr-code)需要在 Finder 里选中图片。

### 开启全局快捷键

希望在其他 App 里也能呼出搜索？到 **通用 → 快捷搜索** 开启 **启用全局快捷键**。这个开关默认关闭，首次开启时建议使用 **Control + Option + K（⌃⌥K）**。可录入其他组合；若有冲突，请更换。FileMint 运行时快捷键生效，再按一次会收起已有焦点的搜索面板。

如果每天都要在同一目录新建相同类型的文件，也可以从快捷指令或 Raycast 打开预填草稿。这些集成要求 macOS 13.3 或更新版本。[查看快捷指令与启动器步骤](https://github.com/FileMintApp/FileMint/blob/main/docs/SHORTCUTS_AND_LAUNCHERS.zh-CN.md)

### 保存和查找常用文件（夹）

在 **扩展功能 → 常用文件（夹）** 中添加或拖入项目，也可在 Finder 选中项目后使用 **加入常用文件（夹）**。按名称、路径或分组查找，在结果上选择 **定位** 可打开目录或在 Finder 中选中文件；要直接阅读一份文件，选 **打开文件**。Finder 子菜单保留最多 6 个固定项和 4 个最近定位项，其余在 **搜索全部** 中查找。

### 用自己的 App 打开项目或当前文件夹

在 **扩展功能 → 使用 App 打开** 添加本机的编辑器或终端，并选择菜单位置。全新安装的应用列表为空。在 Finder 选中项目，或在文件夹空白处右键，再选择配置好的 App 即可打开。支持的终端还可选择目录打开方式。此操作仅影响本次打开。需要更改一类文件的默认关联时，在 **文件（夹）工具** 单独启用 **更改默认应用…**，然后右键一个类型明确的普通文件。确认后将更改当前 macOS 账户中这类文件的默认应用。

## 按需开启文件（夹）工具

在 **扩展功能 → 文件（夹）工具** 开启总开关，再选择需要的操作及菜单位置。总开关默认关闭。

### 批量重命名

1. 开启 **批量重命名**。在 Finder 同一文件夹内，选择本地可写 APFS 上的 **2–1,000 个普通文件或文件夹**，右键选择 **批量重命名…**。
2. 在 **规则** 中组合替换、前后缀、大小写或编号。已有名称清单时，切换到 **名称列表**，按照预览顺序每行粘贴一个名称主体。现有扩展名与隐藏状态受保护，无扩展名的文件也保持无扩展名。
3. 逐行核对原名、新名和状态。重名或无效名称会阻止提交。确认后点击 **重命名 N 个项目** 或按 ⌘↩；单按 Return 用于编辑。
4. 要恢复最近一次成功批次，从结果窗口或 **文件 → 撤销上次批量重命名…** 查看反向预览并确认。中断时按窗口提示恢复；部分项目可能已改名，冲突时会保留记录，可按提示导出恢复证据。

<a class="doc-shot" :href="withBase('/images/current/rename-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/rename-zh.webp')" width="1800" height="1279" loading="lazy" alt="批量重命名预览将七张相机照片编号为「海岸-001.jpg」至「海岸-007.jpg」">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

### 复用批量重命名预设 {#rename-presets}

<p class="doc-tip">最多保存 32 个本机预设</p>

在 Finder 里选中照片并打开[批量重命名](#批量重命名)。在 **规则 → 预设** 选择 **照片连续编号**，把 **统一主体** 改为「海岸」，就能预览 `海岸-001.jpg` 等名称。选择 **另存为预设…**，保存规则与原名排序。下次载入时，FileMint 会针对新选中的文件重新检查冲突。确认前不会改名。

修改后可选择 **更新当前预设…** 或另存一份。删除预设会保留正在编辑的规则。名称列表不会写入预设。

### 文件信息与校验值

开启 **文件信息** 后，在 Finder 右键**一个普通本地文件**，选择 **文件信息…**。先核对名称、大小、位置和日期。若要核验下载内容，保留 SHA-256 或选取发布方注明的算法，点击 **计算**，再展开 **比对校验值**，粘贴预期值。

也可一次计算 SHA-256、SHA-512、SHA-1 和 MD5 并拷贝全部结果。比对时选择单一算法。已知尚未下载的云文件需先在 Finder 下载。文件夹、包、链接、替身和多选都不提供此菜单。文件被改动后要重新计算；中途取消或读取失败会丢弃结果。

<a class="doc-shot doc-portrait" :href="withBase('/images/current/info-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/info-zh.webp')" width="1200" height="1184" loading="lazy" alt="「海岸风景.jpg」的文件信息，SHA-256 已计算，可拷贝结果或展开比对">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

### 拷贝文件内容

启用 **拷贝文件内容**，在 Finder 右键一个普通本地文本文件即可拷贝全文，保留空白和换行。支持 UTF-8、带 BOM 的 UTF-16，以及部分不含表格或附件的 RTF。源文件与解码后的文本各限 8 MiB。取消、读取失败或期间另行拷贝时，原剪贴板或最新拷贝的内容会保留。

### 扫描图片中的二维码 {#scan-qr-code}

<p class="doc-tip">仅从 Finder 启动，默认关闭</p>

1. 在 **扩展功能 → 文件（夹）工具** 打开总开关并启用 **扫描二维码**。此操作独立于「资源工具」里的 OCR。
2. 在 Finder 菜单覆盖的目录中选中 **1–100 张已下载的本地图片**，右键选择 **扫描二维码** 即开始识别。若提示授权，选择所选图片或其直接上层文件夹，授予读取权限。
3. 按图片查看结果。一张图里有多个二维码时，点击需要的那一条旁边的 **拷贝**。链接仅显示为文字，不会自动打开。关闭窗口会取消剩余扫描并清空窗口中的结果。

<a class="doc-shot doc-portrait" :href="withBase('/images/current/scan-qr-zh.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/scan-qr-zh.png')" width="1020" height="460" loading="lazy" alt="扫描二维码窗口按图片显示识别出的示例文字和网址，右侧可拷贝该条结果">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

支持 JPEG、PNG、HEIC/HEIF、TIFF、BMP 或静态 GIF，每张不超过 64 MiB。若没有菜单，请移除选区中的文件夹、替身、链接和其他格式。若提示未识别到二维码，换一张更清晰、包含完整二维码的图片。

### 整理选中的项目

- **拷贝名称或路径。** 多选时每项占一行。在文件夹空白处选 **拷贝路径** 可取得当前目录的完整路径。
- **移动文件（夹）。** 在源项目上发起操作，再到目标文件夹空白处选择 **将所选项目移到此处**。遇到同名项时请解决冲突再重试剩余项目。
- **隔空投送或发送替身到桌面。** 隔空投送会打开系统分享界面；桌面替身指向原项目。
- **彻底删除。** 默认需要再次确认，执行后绕过废纸篓且无法撤销。删除符号链接仅移除链接本身。

### 切换隐藏文件显示

启用 **切换隐藏文件显示** 后，在 Finder 空白处或选中项上右键执行，相当于在 Finder 按 `⌘⇧.`。首次使用时按提示到 **隐私与安全性** 授权 FileMint。macOS 27 及以后在 **设备控制和数据访问** 管理，较早版本在 **辅助功能**。开启后退出并重新打开 FileMint，再执行一次命令。

## 处理图片与提取文字

打开 **扩展功能 → 资源工具 → 使用工具**，先选操作，再选本地图片。也可在同页开启默认关闭的 Finder 菜单，选好子项，随后从 Finder 对所选图片执行操作。

<a class="doc-shot" :href="withBase('/images/current/resource-zh.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/resource-zh.webp')" width="1800" height="1315" loading="lazy" alt="调整图片尺寸窗口，左侧预览海岸照片，右侧选择 PNG、1920 像素最长边和保存位置">
  <span>查看原图 <span aria-hidden="true">↗</span></span>
</a>

转换格式、压缩或缩放时，核对图像预览、参数和输出位置，再保存新文件。也可从图片生成图标，或至少选两张图进行拼接。用 OCR 提取文字后，可在窗口里编辑识别结果，点击拷贝或另存 TXT。原图保留。

### 一次导出多个图片尺寸 {#resize-sets}

<p class="doc-tip">每张原图最多导出 5 档尺寸</p>

在 **资源工具** 中打开 **调整图片尺寸…**，选好图片。在 **尺寸组** 选择 **网页配图**（480、960、1920 像素）或 **缩略图**（160、320、640 像素）。也可用中英文逗号分隔，输入 1–5 个不同的长边整数值（1–16,384 像素）。切换缩略图查看每张图实际输出的长边，再选好格式和保存位置，点击 **处理图片**。

例如，`海岸.jpg` 的长边为 800 像素，选择「网页配图」并输出 PNG，会得到 `海岸-480px.png` 和 `海岸-800px.png`。小图不放大，同一张图的相同尺寸合并。如果中途停止，已导出的副本会保留。先到 Finder 核对结果，再补齐缺少的尺寸。

### 移除图片隐私元数据

选取已下载的 JPEG、PNG、TIFF 或系统支持的普通单图 HEIC，执行 **移除隐私元数据**。Finder 菜单动作会直接开始处理。通过回读校验后，会得到带 `-clean` 的新副本。它会移除定位、拍摄时间、相机标识、IPTC 和 XMP 等元数据。请另外检查文件名和画面中可见的个人信息；重新编码也可能改变文件大小或颜色。

## 调整外观与更新

**通用 → 外观** 可调整深浅模式、强调色、语言与 Finder 菜单图标。彩色模式支持为模板及部分菜单动作选择符号和配色；系统单色模式跟随 Finder 的外观。选择 **关于 → 检查更新** 可手动查找新版，自动检查开关在 **通用**。[查看更新步骤](./install#后续更新)。

## 遇到问题时

### 创建失败后保留草稿 {#creation-recovery}

保留当前面板，按提示处理后再创建。取消授权不会清空草稿。改选保存位置后，先核对名称、正文和新位置，再点 **创建**。

| 看到的提示 | 下一步 |
| --- | --- |
| 文件夹不可用或已变化 | 重新连接磁盘，核对文件夹是否改名、移动或被替换。重新选择目标，或改选其他文件夹。 |
| 无法恢复授权 | 重新授权该文件夹，在 **文件访问** 中核对保存记录。 |
| 授权已恢复，系统仍拒绝写入 | 检查 Finder「显示简介」中的「共享与权限」和系统隐私设置。 |
| 磁盘只读、空间或配额不足 | 改用可写磁盘，或释放空间后重试。 |
| 名称冲突或路径过长 | 换个名称或缩短路径。若提示保留了原文件，请先检查提示中的恢复位置。 |

### 其他常见问题

<details>
<summary>Finder 没有「新建文件」</summary>

在 **Finder 与文件夹** 确认扩展状态与菜单显示范围，再右键该目录的空白处。更改后仍未刷新时可重新启动 Finder。[重新检查首次设置](#先完成首次设置)

</details>

<details>
<summary>能看到菜单，保存时仍提示授权</summary>

菜单位置和读写权限分别设置。在系统选择器中确认此次操作要求的目录。在 **文件访问** 可查看或移除已保存的文件夹授权。

</details>

<details>
<summary>某个工具不在菜单中</summary>

核对模块开关、子项开关和菜单层级。拷贝内容要求一个文本文件，资源工具要求选中受支持的图片。

</details>

反馈问题时，请附上 macOS 与 FileMint 版本、使用的入口及提示文字，省略私人文件内容和完整路径。[前往 GitHub Issues](https://github.com/FileMintApp/FileMint/issues)
