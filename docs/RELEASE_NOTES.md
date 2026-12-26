<!-- Future releases after 0.8.0 use docs/RELEASE_NOTES_TEMPLATE.md.
Keep released entries unchanged; add the next version only during release preparation. -->

# FileMint 1.1.0

## 更新摘要

从挑选文件到交付图片，少切换几个窗口。

- 在 FileDraw 按扩展名筛选文件，把不同目录的素材收集起来，排好顺序再一起拖出。
- 用快捷搜索打开七项图片工具。导出 JPEG 时可以设置每张的大小上限、保存预设，只重试未完成的项目。
- 剪贴板图片可存成透明 PNG 或白底 JPEG。批量改名时可从开头或末尾移除指定数量的字符。
- 在 Finder 拷贝路径时，可选完整路径、终端参数或文件 URL。改进了在部分 SMB 共享目录中新建文件的兼容性。

## 开始使用

- 在 FileMint 中按 **⇧⌘K**，输入 `OCR` 或「压缩图片」，按回车选图。空白搜索按 **⌘2** 可浏览所有动作。无需启用 Finder 的资源工具菜单。
- 在 **扩展功能 → 文件抽屉** 启用 FileDraw，默认按 **⌃⌥D** 打开。试试搜索 `报告 ext:pdf`。选中素材后按 **⇧⌘S** 加入收集区。
- 右键操作需要启用 Finder 扩展，并把工作目录加入菜单范围。在 **扩展功能 → 文件（夹）工具** 开启工具，按需启用「批量重命名」，或在「拷贝文件（夹）路径」下选择路径格式。

## 详细改进

- **文件抽屉** 的筛选菜单列出当前目录的常见扩展名，也可输入 `类型:文件夹` 或 `扩展名:jpg`。收集区独立按添加顺序、名称或类型排列，整组拖出和「拷贝到此处」沿用这一顺序。接收应用可能另行排序。
- **压缩图片 → 指定大小 JPEG** 可设置每张上限、最低画质和可选的最长边。500 KB 表示 500,000 字节。透明区域会变白。达不到上限时提示原因，保留原图。压缩、转换和调整尺寸都能保存个人预设，在当前窗口只重试未完成项。
- **快捷搜索** 在取消选图后保留查询。选择「移除隐私元数据」并确认选图会立即生成清理后的副本。其他图片工具先打开处理窗口。
- **图片粘贴为文件…** 默认 PNG，切换到 JPEG 时预览白底并更新后缀。切换格式沿用最初的图片，点击「创建」才写文件。
- **批量重命名 → 移除字符** 可去掉长度相同、内容不同的编号，保留受保护的扩展名。名称过短时预览会标明问题，规则可存入预设。
- **路径格式** 默认仍是完整路径。终端参数适用于 zsh 和 bash，逐个路径加引号。文件 URL 每行一个。只改变 Finder 拷贝的文字。
- 在不支持独占改名或硬链接的部分 **SMB 共享目录**，新文件可以直接以独占方式创建，保留同名文件。写入期间文件可能提前可见。若写入中断且无法安全清理，会提示检查未完成的文件。

## 升级须知

- 适用于搭载 Apple M 系列芯片、运行 macOS 13.0 或更新版本的 Mac。快捷指令与启动器要求 macOS 13.3 或更新版本。支持 Intel Mac 的最后一个版本为 0.5.10。
- 从 1.0.1 升级时，先保存草稿并完成文件操作，再打开 **关于 → 检查更新… → 更新并重启**。保留偏好、模板和已保存的目录授权。macOS 可能要求重新启用 Finder 扩展或确认授权。
- 旧模板中的文件名变量仍需手动勾选「展开变量」。外接磁盘自动菜单和二维码扫描默认关闭。
- 使用 0.5.7、0.5.8 或不支持应用内安装的旧版时，请手动安装一次。使用 0.3.0–0.5.0 时，请用浏览器重新下载 DMG。[旧版升级与校验说明](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)

## Highlights

Pick files, put them in order and prepare images for delivery with fewer trips between windows.

- Filter by extension in FileDraw. Collect items across folders, sort them and drag them out together.
- Open seven image tools from Quick Search. Set a size limit per JPEG, save export presets and retry only unfinished items.
- Save clipboard images as transparent PNGs or white-backed JPEGs. Trim a fixed number of characters from either end of a batch of names.
- Copy full paths, terminal arguments or file URLs in Finder. File creation now works on more SMB shares.

## Getting started

- In FileMint, press **⇧⌘K**, type `OCR` or `Compress Image` and press Return to choose images. Press **⌘2** with an empty query to browse all actions. The Finder Resource Tools menu can stay off.
- Enable **Extensions → File Drawer** and press **⌃⌥D** by default. Try `report ext:pdf`. Select files and press **⇧⌘S** to add them to the collection.
- For Finder commands, enable the Finder extension and include your working folder in its menu locations. Turn on **Extensions → File & Folder Tools**. Enable **Batch Rename** or choose a path format under **Copy File / Folder Paths**.

## Details

- **FileDraw** suggests common extensions from the open folder. You can also type `kind:folder` or `ext:jpg`. Sort the collection independently by order added, name or kind. Drag All and Copy Here use that order. Receiving apps may reorder items.
- **Compress Image → Limit JPEG size** accepts a per-image cap, minimum quality and an optional maximum edge. A 500 KB cap means 500,000 bytes. Transparent areas turn white. If a file cannot fit, you get an explanation and the original stays intact. Compress, Convert and Resize support personal presets and selective retry in the open window.
- **Quick Search** retains your query when you cancel image selection. Confirming your selection for Remove Private Metadata immediately starts creating clean copies. Other tools open their panels first.
- **Paste Image as File…** starts with PNG. Choosing JPEG updates the suffix and shows transparent areas on white. Switching formats uses the original capture. Only Create writes a file.
- **Batch Rename → Remove Characters** can strip different prefixes or endings of the same length while protecting extensions. The preview flags short names. You can save the rule in a preset.
- **Path Format** defaults to Full Path. Terminal Arguments quotes each path separately for zsh and bash. File URL returns one URL per line. This preference applies only to Finder’s Copy Paths command.
- On **SMB shares** without exclusive rename or hard links, FileMint can create new files with exclusive access while preserving existing names. A new file may be visible during writing. If a write fails and cleanup is unsafe, FileMint warns you about the incomplete file.

## Before you update

- FileMint supports Apple M-series Macs running macOS 13.0 or later. Shortcuts and Launchers require macOS 13.3 or later. The last release for Intel Macs was 0.5.10.
- To update from 1.0.1, save drafts and finish file operations, then choose **About → Check for Updates… → Update and Restart**. Preferences, templates and saved folder access carry over. macOS may ask you to enable the Finder extension or grant access again.
- Existing templates keep literal filenames until you enable **Use variables**. Automatic external disk menus and QR scanning remain off by default.
- If you use 0.5.7, 0.5.8 or an older version without in-app installation, install this release manually once. For 0.3.0–0.5.0, download a fresh DMG in your browser. [Legacy upgrade paths and checksum instructions](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)

# FileMint 1.0.1

## 更新摘要

在 FileDraw 里逐个清理文件时，移到废纸篓后可以接着用方向键浏览。

- 移走单个项目后，FileDraw 会选中仍可见的上一项，按向下键即可查看原来的下一项。
- 设置、新建文件窗口、快速搜索和 FileDraw 采用统一的配色与选中样式。

## 开始使用

界面更新会自动生效。首次使用 FileDraw 时，在 **扩展功能 → 文件抽屉** 中启用它。FileMint 运行时，默认按 **⌃⌥D** 打开抽屉，按提示授权文件夹。

## 详细改进

- 在文件列表中选中一项，按 **⌘⌫** 并确认移到废纸篓。FileDraw 会按当前筛选和排序找到上一项，刷新后仍能看到它时就选中它。如果移走的是第一项，选区会清空，按 **↓** 即可选中新列表的第一项。多选操作保持原有行为。
- 调整了设置页的分组、搜索结果的高亮和抽屉工具栏的按钮样式。

## 升级须知

- 支持搭载 Apple M 系列芯片、运行 macOS 13.0 或更新版本的 Mac。快捷指令与启动器要求 macOS 13.3 或更新版本。支持 Intel Mac 的最后一个版本为 0.5.10。
- 从 1.0.0 升级时，先保存草稿并完成文件操作，再打开 **关于 → 检查更新… → 更新并重启**。偏好、模板和已保存的目录授权会保留。macOS 可能要求重新启用 Finder 扩展或确认授权。
- 旧模板文件名中的花括号仍按原文处理。要启用命名规则，请在模板编辑器勾选 **展开变量**。外接磁盘自动菜单和二维码扫描默认关闭。
- 使用 0.5.7、0.5.8 或不支持应用内安装的旧版时，请手动安装一次。使用 0.3.0–0.5.0 时，请用浏览器重新下载 DMG。[旧版升级与校验说明](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)

## Highlights

Keep browsing with the arrow keys after moving a file to the Trash in FileDraw.

- FileDraw selects the previous visible item after you remove a single item. Press Down to reach the one that followed it.
- Settings, the new file window, Quick Search and FileDraw now share a consistent color palette and selection styles.

## Getting started

The visual changes apply automatically. To use FileDraw for the first time, turn on **Extensions → File Drawer**. With FileMint running, press **⌃⌥D** by default to open the drawer and grant folder access if prompted.

## Details

- Select one item in the file list, press **⌘⌫** and confirm Move to Trash. FileDraw selects the preceding item in the current filter and sort order if it remains visible after refresh. Removing the first item clears the selection. Press **Down** to select the new first item. Multiple selections behave as before.
- Updated the grouping in Settings, highlighting in search results and buttons in the drawer toolbar.

## Before you update

- FileMint supports Apple M-series Macs running macOS 13.0 or later. Shortcuts and Launchers require macOS 13.3 or later. The last release for Intel Macs was 0.5.10.
- To update from 1.0.0, save drafts and finish file operations, then choose **About → Check for Updates… → Update and Restart**. Your preferences, templates and saved folder access carry over. macOS may ask you to enable the Finder extension or grant access again.
- Braces in existing template filenames remain literal until you turn on **Use variables** in the editor. Automatic external disk menus and QR scanning are off by default.
- If you use 0.5.7, 0.5.8 or an older version without in-app installation, install this release manually once. For 0.3.0–0.5.0, download a fresh DMG in your browser. [Legacy upgrade paths and checksum instructions](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)

# FileMint 1.0.0

## 更新摘要

用模板建好项目目录，用 FileDraw 收集素材。

- 填一次项目名、客户和日期，预览整套目录、文件名和起始文本，再确认创建。
- 从 FileDraw 直接把文件或文件夹拖到 App 图标或已打开的窗口。素材分散在多个目录时，按 ⇧⌘S 收集后一起拖出。
- 保存常用的批量重命名规则和排序。处理图片时，一次可导出最多五种尺寸。
- 在 Finder 右键扫描本地图片中的二维码，也可以让 FileMint 菜单随外接磁盘接入而出现。

## 开始使用

第一次使用时，打开 **通用 → 创建第一个文件**，按提示启用 Finder 扩展并授权工作文件夹。已有用户可以点 **查看步骤** 展开引导，也可以直接试用以下功能。

1. **建好项目。** 打开 **模板与类型 → 项目目录**，保存一套结构，例如文件夹 `资料`、Markdown 简报 `笔记/简报.md` 和 Excel 工作簿 `预算.xlsx`。给文件选好已启用的模板，填写新目录名，选择本机可写的上层文件夹。点 **预览** 核对路径，确认后点 **创建项目**。
2. **把素材拖进 App。** 在 **扩展功能 → 文件抽屉** 启用 FileDraw。FileMint 运行时，默认按 **⌃⌥D** 打开抽屉，按提示授权文件夹。试着把一张图片直接拖到「预览」图标上打开，无需先加入收集区。
3. **处理文件。** 在 **扩展功能 → 文件（夹）工具** 打开总开关，按需启用 **批量重命名** 或 **扫描二维码**，再到 Finder 右键所选项目。调整尺寸可直接从 **资源工具 → 调整图片尺寸…** 选择图片，无需开启资源工具的 Finder 菜单。

## 详细改进

[项目目录示例](https://filemintapp.github.io/FileMint/guide.html#project-folders) · [直接拖出](https://filemintapp.github.io/FileMint/guide.html#drawer-drag) · [跨文件夹收集](https://filemintapp.github.io/FileMint/guide.html#drawer-collection) · [批量重命名预设](https://filemintapp.github.io/FileMint/guide.html#rename-presets) · [多尺寸导出](https://filemintapp.github.io/FileMint/guide.html#resize-sets)

### 模板与创建

- **项目变量。** 编辑目录结构时勾选 **使用项目变量**。例如根目录用 `{{client}}-{{project}}`，简报用 `{{year}}/{{project}}-{{date}}.md`。客户填「松林」、项目填「海岸」、UTC 日期选 2026 年 1 月 1 日，预览会显示 `松林-海岸/2026/海岸-2026-01-01.md`。文本模板可复用这些变量，Word 和 Excel 保留模板原文和格式。修改输入后需重新预览，同名项目不会合并或覆盖。
- **单个文件的命名。** 在 **模板与类型 → 编辑模板 → 默认文件名** 使用 `{{project}}`、`{{date}}` 和 `{{year}}`，日期和年份按 UTC 计算。需要项目名而未设默认值时，Finder 快速创建会先打开草稿。可以补填项目或手动指定这一次的文件名。分享模板包前请检查默认项目，它也会随规则一起导出。
- **模板库。** 用分组、启用状态和名称或后缀一起筛选模板。可以单独排列置顶项，Finder 菜单顺序和默认模板保持不变。
- **保存失败。** 原目录已失效、授权无法恢复或磁盘空间不足时，面板会保留草稿并给出相应提示。更换保存位置后，核对目标并再次点 **创建**。

### FileDraw 与 Finder

- **直接拖出。** 图标、列表和紧凑列表都支持拖出本机可用的普通文件和文件夹。多选后拖动任一选中项即可带走整组。拖进已打开的窗口时，由接收 App 决定能否打开、预览或导入。拖到 Finder 文件夹会拷贝，拖到抽屉内的子文件夹会移动。
- **跨文件夹收集。** 在不同目录选中素材，按 **⇧⌘S** 加入收集区，最多 100 项。用 **整组拖出** 拖到 Finder 后会保留收集项。进入项目的 `资料` 文件夹，点 **拷贝到此处**，FileDraw 会先检查同名冲突，只移除拷贝成功的收集项。关闭抽屉会清空收集区，原件保留。
- **当前目录。** 右键点按选中的文件或文件夹，在 **当前目录** 下可以新建文件或文件夹、复制当前目录路径或筛选当前目录，无需取消选择。
- **目录刷新。** 下载完成、文件改名或目录内容变化时，打开的抽屉会刷新列表，保留筛选、排序和仍匹配的选区。正在改名时会等编辑结束再刷新。按 **⌘⌫** 后可用回车确认移到废纸篓，或按 **Esc** 取消。
- **外接磁盘。** 在 **Finder 与文件夹 → 在外接磁盘显示右键菜单** 开启自动显示。支持的本地外接硬盘和 U 盘接入后即可纳入菜单范围。网络共享和磁盘映像仍需手动添加。菜单范围和文件访问授权分别管理。
- **二维码。** 在 Finder 中选中 1–100 张支持的本地静态图片，右键选择 **扫描二维码**。识别在 Mac 上完成，结果按图片分组，可逐条拷贝。链接不会自动打开，原图保持不变。

### 批量处理与操作保护

- **重命名预设。** 在本机可写 APFS 卷的同一文件夹中选中 2–1,000 个普通文件或文件夹，打开 **批量重命名 → 规则 → 预设**。最多可在本机保存 32 个预设，包含规则和原名排序。载入时会用当前选区重新预览并检查重名，确认后才执行。预设不保存文件路径或名称列表。
- **多尺寸导出。** 选择 **尺寸组 → 网页配图** 可按 480、960、1920 像素三档长边导出，也可以输入 1–5 个不同尺寸。小图不会放大，相同的输出尺寸会合并。例如长边 800 像素的图片只生成 480 和 800 像素两份副本。
- **目标复核。** 当原文件或目标文件夹在确认期间被同名项目替换时，相关的覆盖、移动和图片导出操作会停止，避免写到其他位置。收藏列表筛选后，批量操作只处理仍可见的选中项。
- **键盘操作。** 设置侧栏顶部可直接打开快捷搜索（**⌘⇧K**）。输入「文件名规则」或「扫码」可找到对应设置。文本框的焦点边框收进控件内部，滚动到边缘时也能看清。

## 升级须知

- 支持搭载 Apple M 系列芯片、运行 macOS 13.0 或更新版本的 Mac。快捷指令与启动器要求 macOS 13.3 或更新版本。支持 Intel Mac 的最后一个版本为 0.5.10。
- 从 0.9.0 升级时，先保存草稿并完成文件操作，再打开 **关于 → 检查更新… → 更新并重启**。偏好、模板和已保存的目录授权会保留。macOS 可能要求重新启用 Finder 扩展或确认授权。
- 旧模板文件名中的花括号仍按原文处理。要启用命名规则，请在模板编辑器勾选 **展开变量**。外接磁盘自动菜单和二维码扫描默认关闭。
- 使用 0.5.7、0.5.8 或不支持应用内安装的旧版时，请手动安装一次。使用 0.3.0–0.5.0 时，请用浏览器重新下载 DMG。[旧版升级与校验说明](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)

## Highlights

Start a project from a template. Collect files in FileDraw.

- Enter the project, client and date once. Preview the folders, filenames and starter text before creating anything.
- Drag files and folders straight from FileDraw onto an app icon or into an open window. Press ⇧⌘S to gather items from different folders and drag them together.
- Reuse batch rename rules and sort order. Export up to five sizes of each image in one pass.
- Scan QR codes in local images from Finder and choose whether FileMint menus appear on connected external drives.

## Getting started

Open **General → Create your first file** for help enabling the Finder extension and granting access to a working folder. If you already use FileMint, choose **Show steps** to expand the guide or start with any of these tasks.

1. **Set up a project.** In **Templates & Types → Project Folders**, save a structure with an `Assets` folder, a Markdown brief at `Notes/Brief.md` and an Excel workbook at `Budget.xlsx`. Assign an enabled template to each file. Name the new folder, choose a writable local parent folder and click **Preview**. Check the paths, then click **Create Project**.
2. **Drag a file into an app.** Turn on **Extensions → File Drawer**. While FileMint is running, open FileDraw with the default shortcut **⌃⌥D** and grant folder access if prompted. Drag an image straight onto the Preview icon to open it without adding it to the collection first.
3. **Work with a selection.** Turn on **Extensions → File & Folder Tools** and enable **Batch Rename** or **Scan QR Code**. Right-click your selection in Finder. To resize images directly in FileMint, choose **Resource Tools → Resize Image…**. This works even with the Resource Tools menu in Finder turned off.

## Details

[Project folder example](https://filemintapp.github.io/FileMint/en/guide.html#project-folders) · [Drag into an app](https://filemintapp.github.io/FileMint/en/guide.html#drawer-drag) · [Collect across folders](https://filemintapp.github.io/FileMint/en/guide.html#drawer-collection) · [Rename presets](https://filemintapp.github.io/FileMint/en/guide.html#rename-presets) · [Multiple image sizes](https://filemintapp.github.io/FileMint/en/guide.html#resize-sets)

### Templates and creation

- **Project variables.** Turn on **Use project variables** in the structure editor. Try `{{client}}-{{project}}` for the root and `{{year}}/{{project}}-{{date}}.md` for the brief. With Pine as the client, Coast as the project and January 1, 2026 UTC as the date, the preview shows `Pine-Coast/2026/Coast-2026-01-01.md`. Starter text can use the same variables. Word and Excel documents keep their original content and formatting. Preview again after editing. An existing project with the same name stays intact.
- **Single-file naming.** In **Templates & Types → Edit Template → Default File Name**, use `{{project}}`, `{{date}}` and `{{year}}`. Dates and years use UTC. If a required project has no default, quick creation in Finder opens a draft. Fill in the project or type a filename for this file only. Check the default project before sharing a template package. The export includes it along with the rule.
- **Template library.** Combine group and enabled-state filters with a name or extension search. Reorder pinned templates independently of Finder menu order and default templates.
- **Save errors.** If the folder disappears, saved access fails or the disk fills up, the panel keeps the draft and explains what happened. After changing the destination, review it and click **Create** again.

### FileDraw and Finder

- **Drag directly from FileDraw.** Drag locally available files and folders from icon, list or compact list view. To drag a selection together, start from any selected item. The receiving app decides whether it can open, preview or import the items. Dropping into a Finder folder copies them. Dropping onto a subfolder inside FileDraw moves them.
- **Collect across folders.** Select items in different folders and press **⇧⌘S** in each to collect up to 100 items. **Drag All** to Finder keeps the collection intact. Open the project's `Assets` folder and click **Copy Here** to check for name conflicts and copy the items. Only successful copies leave the collection. Closing FileDraw clears the collection and leaves the originals in place.
- **Current Folder.** Right-click a selected file or folder and use **Current Folder** to create a file or folder, copy the current folder's path or filter its contents without clearing your selection.
- **Folder refresh.** The open drawer picks up completed downloads, renames and other directory changes while keeping the filter, sort order and matching selections. Refresh waits for inline editing to finish. After **⌘⌫**, press Return to confirm moving to the Trash or **Esc** to cancel.
- **External disks.** Turn on **Finder & Folders → Show Finder menus on external disks** to include supported local drives and USB sticks as they connect. Add folders on network shares and disk images manually. File access still requires permission.
- **QR codes.** Select 1–100 supported local still images in Finder, right-click and choose **Scan QR Code**. FileMint scans them on your Mac and groups the results by image. Copy individual codes as needed. FileMint never opens links automatically or modifies the originals.

### Batch tools and file protection

- **Rename presets.** Select 2–1,000 regular files or folders in the same folder on a writable local APFS volume and choose **Batch Rename → Rules → Presets**. Save up to 32 local presets with their rules and original-name sort order. Loading a preset previews the current selection and checks for conflicts before you confirm. Presets omit paths and name lists.
- **Multiple image sizes.** Choose **Size sets → Web** for longest edges of 480, 960 and 1920 pixels, or enter one to five distinct sizes. FileMint caps each size at the original dimensions and combines duplicates. An image with an 800-pixel longest edge produces just two copies at 480 and 800 pixels.
- **Target checks.** If a different item takes the place of a file or destination folder during confirmation, affected replacements, moves and image exports stop. After filtering favorites, batch actions apply only to selected items still in view.
- **Keyboard navigation.** Open Quick Search from the top of the settings sidebar or press **⌘⇧K**. Search for “filename rules” or “scan QR code” to find the corresponding settings. Focus outlines now sit inside text fields so they remain visible at scroll edges.

## Before you update

- FileMint supports Apple M-series Macs running macOS 13.0 or later. Shortcuts and Launchers require macOS 13.3 or later. The last release for Intel Macs was 0.5.10.
- To update from 0.9.0, save drafts and finish file operations, then choose **About → Check for Updates… → Update and Restart**. Your preferences, templates and saved folder access carry over. macOS may ask you to enable the Finder extension or grant access again.
- Braces in existing template filenames remain literal until you turn on **Use variables** in the editor. Automatic external disk menus and QR scanning are off by default.
- If you use 0.5.7, 0.5.8 or an older version without in-app installation, install this release manually once. For 0.3.0–0.5.0, download a fresh DMG in your browser. [Legacy upgrade paths and checksum instructions](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)

# FileMint 0.9.0

## 更新摘要

FileMint 换上新版界面，FileDraw 可以用键盘连续预览、重命名和整理文件。

- 更新设置、模板检查器、快捷搜索、新建文件、批量重命名和图片工具界面。
- 在 FileDraw 按空格打开大预览，用方向键查看上一份或下一份文件。选中项目后按回车可原地改名。
- FileDraw 的操作面板可以按名称搜索命令。选中多个项目时，可一起复制路径或移到同一目录。
- 启用文件抽屉后，可以从快捷搜索打开 FileDraw，接着用键盘浏览文件。

## 开始使用

新版界面升级后即可使用。在 **扩展功能 → 文件抽屉** 开启抽屉，运行 FileMint 时按默认快捷键 **⌃⌥D** 打开。也可以在 FileMint 中按 **⌘⇧K** 打开快捷搜索，输入 **FileDraw** 后按回车。进入需要授权的目录时，在 macOS 选择器中确认位置。[FileDraw 使用指南](https://filemintapp.github.io/FileMint/guide.html#file-drawer)

## 详细改进

- 在抽屉按 **⌘F** 筛选当前目录的文件名和扩展名，按回车选中第一条结果。按空格查看支持的文件，按 **Tab** 进入预览内容，按 **Esc** 回到列表并保留筛选和选区。
- **⌘K** 根据当前目录、单选或多选显示对应操作。操作面板支持按名称搜索和按回车执行。「移动到文件夹」会列出当前目录的可用子文件夹，包括被来源筛选隐藏的目录。
- 文件和文件夹默认按同一规则混排，可单独启用「文件夹置顶」。按修改时间排序时，窄列表会优先显示时间，今天修改的项目显示时分。
- 「Finder 与文件夹」「文件访问」与「文件抽屉」统一显示「磁盘根目录授权」的状态和入口。可按需在系统文件夹选择器中选择磁盘根目录，实际读写范围受 macOS 权限限制。

## 升级须知

支持搭载 Apple M 系列芯片并运行 macOS 13.0 或更新版本的 Mac。快捷指令与启动器功能要求 macOS 13.3 或更新版本。Intel Mac 可继续使用兼容的旧版本。

升级会保留偏好、模板和已保存的文件夹授权。已有抽屉设置保留排序字段和方向，尚未设置「文件夹置顶」时会采用混排。从 0.5.7 或 0.5.8 升级时，请手动下载安装一次。

## Highlights

FileMint has a refreshed interface, and FileDraw lets you preview, rename and organize files from the keyboard.

- Redesigned settings, template inspector, Quick Search, file creation, Batch Rename and image tools.
- Press Space in FileDraw for a larger preview and use the arrow keys to browse nearby files. Press Return on a selected item to rename it in place.
- Search commands in FileDraw's action panel. With multiple items selected, copy their paths together or move them to the same folder.
- When FileDraw is enabled, launch it from Quick Search and continue browsing with the keyboard.

## Getting started

The redesigned interface is ready when you update. Enable the drawer in **Extensions → File Drawer**, then press the default shortcut **⌃⌥D** while FileMint is running. You can also press **⌘⇧K** in FileMint, type **FileDraw** and press Return. When macOS asks for folder access, confirm the folder in the picker. [FileDraw user guide](https://filemintapp.github.io/FileMint/en/guide.html#file-drawer)

## Details

- Press **⌘F** to filter the current folder by filename and extension. Return selects the first match. Press Space to preview a supported file, **Tab** to enter the preview and **Esc** to return to the file list with your filter and selection intact.
- **⌘K** shows commands for the current folder or selection. Type an action name and press Return to run it. Move to Folder lists eligible subfolders in the current directory, including those hidden by the source filter.
- Files and folders now share the same sort order by default. Turn on Folders First to group them separately. A narrow list prioritizes the modification time when it is the sort field and shows the time of day for items modified today.
- Finder & Folders, File Access and File Drawer share the Disk Root Access status and controls. You can select the root in the system folder picker when needed. macOS permissions govern which locations the app can read and write.

## Before you update

FileMint supports Apple M-series Macs on macOS 13.0 or later. Shortcuts and Launchers require macOS 13.3 or later. Intel Macs can continue using the last compatible release.

Updating keeps preferences, templates and saved folder access. Your drawer keeps its sort field and direction. If no Folders First preference is saved, files and folders appear together in sort order. If you are updating from 0.5.7 or 0.5.8, download and install this release manually once.

# FileMint 0.8.4

## 更新摘要

把文件抽屉放到八个屏幕位置之一，打开后就能用键盘浏览文件。

- 文件抽屉可贴靠屏幕四边的中点或四个角。宽度和高度可分别适应显示器。
- 搜索时按 Esc 回到文件列表并保留筛选。方向键可循环选中文件，快捷键可直接切换视图。
- 修复神奇效果收起时，抽屉内容可能先于动画消失的问题。

## 开始使用

在 **扩展功能 → 文件抽屉 → 外观 → 出现位置** 选择抽屉贴靠的位置。首次使用需要先开启文件抽屉。FileMint 运行时，可按默认快捷键 **⌃⌥D** 打开抽屉。更多操作见[文件抽屉使用指南](https://filemintapp.github.io/FileMint/guide.html#file-drawer)。

## 详细改进

- 可为自适应宽度和高度分别设置范围。使用固定宽度时，可以拖动抽屉边缘调整宽度。
- 全局快捷键会将后台抽屉带到前台，并将键盘焦点交给文件列表，保留当前文件夹、筛选和选区。抽屉已有焦点时，再按一次可收起。
- 在文件列表中，按 **↑** 或 **↓** 可在首尾循环选择，筛选结果也支持循环。按 **⌘0** 打开位置菜单。按 **⌘⌥1**、**⌘⌥2** 或 **⌘⌥3** 切换图标、列表或紧凑列表视图。
- 神奇效果的第一帧与抽屉内容同步切换。从搜索框收起时，输入焦点会在动画开始前解除。

## 升级须知

支持搭载 Apple M 系列芯片并运行 macOS 13.0 或更新版本的 Mac。快捷指令与启动器功能要求 macOS 13.3 或更新版本。Intel Mac 可继续使用兼容的旧版本。

升级会保留偏好、模板及已保存的文件夹授权。原来贴靠左侧或右侧的抽屉会保留在对应边的中央。从 0.5.7 或 0.5.8 升级时，请手动下载并安装一次。

## Highlights

Place File Drawer in one of eight screen positions and start browsing with the keyboard as soon as it opens.

- Dock File Drawer at any corner or edge center. Let its width and height fit the display independently.
- Press Esc in search to return to the file list and keep the filter. Use the arrow keys to wrap through results or switch views with shortcuts.
- Fixed a glitch where drawer contents could disappear before the Genie closing animation started.

## Getting started

Choose a position in **Extensions → File Drawer → Appearance → Screen position**. Enable File Drawer there if you are using it for the first time. Press the default shortcut **⌃⌥D** while FileMint is running to open it. See the [File Drawer guide](https://filemintapp.github.io/FileMint/en/guide.html#file-drawer) for more shortcuts.

## Details

- Set separate ranges for adaptive width and height. When using a fixed width, drag the drawer edge to adjust it.
- The global shortcut brings a background drawer forward and gives the file list keyboard focus while keeping the current folder, filter and selection. Press it again while the drawer has focus to close it.
- Use **↑** or **↓** to wrap through the file list or filtered results. Press **⌘0** to choose a location. Press **⌘⌥1**, **⌘⌥2** or **⌘⌥3** for icon, list or compact list view.
- Genie shows its first closing frame as the live drawer disappears. Closing from the search field releases keyboard focus before the animation starts.

## Before you update

FileMint supports Apple M-series Macs on macOS 13.0 or later. Shortcuts and Launchers require macOS 13.3 or later. Intel Macs can continue using the last compatible release.

Updating keeps preferences, templates and saved folder access. Existing left or right drawer positions stay centered on the same edge. If you are updating from 0.5.7 or 0.5.8, download and install this release manually once.

# FileMint 0.8.3

## 更新摘要

从屏幕边缘打开文件抽屉，在手边浏览、搜索和处理文件。

- 新增文件抽屉。可按名称筛选当前文件夹、按空格预览，或打开选中项的操作面板。
- 新增 Finder 的「更改默认应用…」，可为选中文件所属的类型设置默认应用。
- 主题色新增多套预设，并支持自定义颜色。
- 改善固定 60 Hz 屏幕上的神奇效果流畅度，修正登录启动时的设置窗口判定。

## 开始使用

在 FileMint 的**扩展功能 → 文件抽屉**开启模块。点击**打开文件抽屉**，或在 FileMint 运行时按 **Control + Option + D（⌃⌥D）**。进入需要授权的文件夹时，按 macOS 提示确认位置。可以在[文件抽屉使用指南](https://filemintapp.github.io/FileMint/guide.html#file-drawer)查看截图和快捷键。

如需更改默认应用，在**扩展功能 → 文件（夹）工具**开启该命令，然后在 Finder 中右键点按一个具有已知文件类型的普通文件。更改适用于当前 macOS 账户中的该文件类型，macOS 可能要求确认。

## 详细改进

- 文件抽屉可贴靠屏幕左侧或右侧，提供图标、列表和紧凑列表。可以设置宽高和动画，并选择默认位置或记住上次浏览位置。
- 按 **⌘K** 打开选中项的操作面板。可拷贝路径、移动或复制项目、用指定 App 打开，具体选项取决于当前选区和授权。跨卷时可通过拷贝传输文件。
- 在**通用 → 外观**选择主题色预设或输入自定义颜色。主题色应用到 FileMint 自己的窗口与面板。
- 「使用 App 打开」支持 Otty 的文件夹新标签页模式。Finder 创建草稿在写入前复核原目标目录，目标失效时可改选位置。

## 升级须知

支持搭载 Apple M 系列芯片并运行 macOS 13.0 或更新版本的 Mac。快捷指令与启动器功能仍要求 macOS 13.3 或更新版本。Intel Mac 请继续使用兼容的旧版本。

升级保留偏好、模板和已保存的文件夹授权。文件抽屉与更改默认应用命令默认关闭，需要时再启用。

## Highlights

Open File Drawer from the screen edge to browse, search and act on the files you are working with.

- File Drawer filters the open folder by name, previews files with Space and offers actions for the selection.
- Change Default App in Finder sets the default app for the selected file's type.
- Choose from more accent presets or set a custom accent color.
- Genie is smoother on fixed 60 Hz displays, and login launches use the corrected settings-window policy.

## Getting started

Enable File Drawer in **Extensions → File Drawer**. Click **Open File Drawer** or press **Control + Option + D (⌃⌥D)** while FileMint is running. Confirm access in the macOS picker when opening a folder that needs it. See the [File Drawer guide](https://filemintapp.github.io/FileMint/en/guide.html#file-drawer) for screenshots and shortcuts.

To change a default app, enable the command in **Extensions → File & Folder Tools** and right-click one ordinary file with a recognized type in Finder. The change applies to that file type in your macOS account and may require confirmation from macOS.

## Details

- Dock File Drawer to either screen edge and switch between icon, list and compact list views. Adjust the size and animation, choose a default location or return to your last folder.
- Press **⌘K** for actions on the selection. Copy paths, move or copy items, or open them in a chosen app. Available actions depend on the selection and access. Use Copy to transfer items to another volume.
- Choose a preset or enter a custom accent in **General → Appearance**. The accent applies to FileMint windows and panels.
- Open with App supports opening folders in a new Otty tab. Finder creation drafts recheck the original folder before writing and let you choose another destination if it is unavailable.

## Before you update

FileMint supports Apple M-series Macs on macOS 13.0 or later. Shortcuts and Launchers still require macOS 13.3 or later. Intel Macs can continue using the last compatible release.

Updating keeps preferences, templates and saved folder access. File Drawer and Change Default App are off by default and can be enabled when needed.

# FileMint 0.8.2

## 更新摘要

在 Finder 右键切换隐藏文件显示，也能单独管理 FileMint 保存的文件夹授权。

- 新增「切换隐藏文件显示」，效果与 Finder 的 Command-Shift-句点相同。
- 「文件访问」集中查看、添加和移除目录授权，和 Finder 菜单范围分开设置。
- 随包提供快捷指令和启动器的初版入口，可打开文件草稿或快捷搜索。

## 开始使用

在「扩展功能 → 文件（夹）工具」打开总开关和「切换隐藏文件显示」，再在 Finder 的桌面或已配置目录右键使用。首次使用按提示在 macOS 的「设备控制和数据访问」（macOS 27 及以上）或「辅助功能」（较早版本）允许 FileMint 发送快捷键，退出并重开 FileMint 后再点一次命令。

在「偏好设置 → 文件访问」为主文件夹或工作目录保存读写授权，也可以在操作需要时按提示授权。在「Finder 与文件夹」选择右键菜单出现的位置。

在 macOS 13.3 或更新版本上，从「扩展功能 → 快捷指令」设置「打开文件草稿」或「显示快捷搜索」，或从「扩展功能 → 启动器」导出 Raycast 脚本、复制链接。[快捷指令与启动器指南](https://github.com/FileMintApp/FileMint/blob/v0.8.2/docs/SHORTCUTS_AND_LAUNCHERS.zh-CN.md)说明如何配置。

## 详细改进

- **隐藏文件显示**：在右键空白处或选中项目时都可切换 Finder 的显示状态，包括以点号开头的文件；不会修改文件或文件夹的隐藏属性。此工具默认关闭。
- **目录授权**：在实际操作时复用有效的文件夹授权，例如拷贝子目录内的文本文件。移除已保存的授权不会删除文件或改变 Finder 菜单范围。
- **拷贝文件内容**：成功拷贝文本后不再弹窗，失败时仍给出提示。
- **快捷指令与启动器初版**：从外部带入名称、模板、位置和文本，核对草稿后点击「创建」才保存文件。Raycast 需另行安装并在其设置中添加脚本目录。FileMint 可管理已导出或明确选中的脚本。

## 升级须知

正式包支持运行 macOS 13.0 或更新版本的 M 系列 Mac，不含 Intel 代码。只有快捷指令与启动器接入需要 macOS 13.3 及以上。已有模板、偏好和保存的授权沿用；macOS 仍可要求重新授权。可通过「关于 → 检查更新 → 更新并重启」升级，或下载 DMG 手动安装。0.5.7/0.5.8 用户仍需手动安装 0.5.9 或更新版本一次。

## Highlights

Toggle hidden files from Finder and manage saved folder access separately from menu locations.

- Toggle Hidden Files works like Command-Shift-Period in Finder.
- File Access lets you review, add and remove saved directory grants in one place.
- Try the initial Shortcuts and launcher integration to open a file draft or Quick Search.

## Getting started

In **Extensions → File & Folder Tools**, enable the module and **Toggle Hidden Files**. Right-click the desktop or a configured folder in Finder and choose the command. When prompted, allow FileMint to send keystrokes under **Device Control and Data Access** on macOS 27 or later, or **Accessibility** on earlier releases. Quit and reopen FileMint, then choose the command again.

Use **Preferences → File Access** to save read and write access to your home folder or a working directory, or grant it when an operation asks. Use **Finder & Folders** to choose where the context menus appear.

On macOS 13.3 or later, open **Extensions → Shortcuts** to set up **Open File Draft** or **Show Quick Search**. Use **Extensions → Launchers** to export a Raycast script or copy a link. See the [Shortcuts and Launchers guide](https://github.com/FileMintApp/FileMint/blob/v0.8.2/docs/SHORTCUTS_AND_LAUNCHERS.md) for setup.

## Details

- **Hidden files**: Toggle Finder's display, including files whose names start with a period, from the background or selection menu. This leaves file and folder attributes untouched. The command starts off.
- **Folder access**: Reuse valid grants during operations, such as copying a text file from a nested folder. Removing a saved grant leaves your files and Finder menu locations in place.
- **Copy File Contents**: Successful copies no longer open a confirmation window. Errors still appear when a copy fails.
- **Initial Shortcuts and launcher integration**: Pass a filename, template, destination and text into a draft. Click **Create** to save the file. Install Raycast separately and add the script directory in Raycast settings. FileMint can manage scripts you exported or explicitly selected.

## Before you update

The stable installer requires an M-series Mac running macOS 13.0 or later and contains no Intel code. Shortcuts and launcher integration alone requires macOS 13.3 or later. Existing templates, preferences and saved grants are retained; macOS may ask you to authorize a folder again. Use **About → Check for Updates → Update and Restart** or install the DMG manually. Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later.

# FileMint 0.8.1

## 更新摘要

更直接地新建文件，更顺畅地切换设置和常用操作。

- 新建、模板和剪贴板文本直接进入创建面板，图片弹窗更紧凑。
- 修复设置侧栏快速按上下键时的选中滞后与多余滚动。
- 快捷搜索集中查找新建操作、模板、常用文件与设置，可选全局快捷键。
- 新增拷贝文件内容，直接把所选文本文件的完整内容放入剪贴板。

## 开始使用

升级后，新建流程、图片弹窗与设置导航修复直接生效。在创建面板的“保存位置”中更换目录；实际缺少写入权限时仍需按 macOS 提示授权。

从主应用“文件 → 快捷搜索…”或按 Command-Shift-K 打开搜索。需要跨应用呼出时，在“通用 → 快捷搜索”开启“启用全局快捷键”，首次启用建议 Control-Option-K，也可录制其他组合。全局快捷键默认关闭，FileMint 运行时有效。

在“扩展功能 → 文件（夹）工具”开启总开关及“拷贝文件内容”，再在 Finder 中右键单个受支持的文本文件执行。该工具默认关闭。

## 详细改进

- **创建流程**：主应用、菜单栏及搜索中的新建入口直接打开同一个创建面板，不再先要求选择一次文件夹。已有草稿保持原样；只有“创建”才写入文件，取消不保存。
- **紧凑的图片弹窗**：按实际可见控件计算窗口高度，移除图片预览下方多余留白；文本、Office 模板及“创建后打开”开关切换也保持正常间距。
- **设置键盘导航**：快速连续按上下键时逐次更新当前页面和选中态，只有选中项超出可视范围时才滚动。
- **快捷搜索**：提供操作、模板、常用文件和设置分类及键盘导航；关闭后保留本次会话的查询、分类与选择，完成操作后重置。原生对话框优先，异步操作不会关闭后来打开的搜索窗口。
- **拷贝文件内容**：读取单个普通本地文本文件，保留空白、换行及 Unicode；支持 UTF-8、带 BOM 的 UTF-16 和经过完整校验的有限 RTF 子集。源文件与解码文本均不超过 8 MiB；不截断内容，读取失败或取消时不覆盖剪贴板。RTF 附件、表格及未支持格式不接受。
- **更新摘要与帮助**：“关于”展示新版本的对应语言摘要和完整说明入口，帮助菜单、菜单栏与关于页可打开官方在线使用指南。
- **可靠性修复**：改善大幅方形图片的 OCR 尺寸控制和大量模板变量的处理效率；设置保存失败时恢复界面状态，排队操作保留请求过期与顺序检查。

## 升级须知

支持 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。通过“关于 → 检查更新 → 更新并重启”升级，或下载 DMG 手动安装。已有模板、文件夹授权、应用选择和开关设置保留；全局快捷键与拷贝文件内容在缺少旧设置时默认关闭。继续提供 DMG、ZIP、校验文件和两种签名更新源。0.5.7/0.5.8 用户仍需手动安装 0.5.9 或更新版本一次。

## Highlights

Create files directly and move smoothly between settings and everyday actions.

- Open creation drafts directly, with a more compact clipboard-image window.
- Keep rapid arrow-key selection in settings in step without unnecessary scrolling.
- Search creation actions, templates, favorite locations and settings, with an optional global shortcut.
- Copy the complete contents of a supported text file directly from Finder.

## Getting started

Creation, image-window and settings-navigation fixes take effect after upgrading. Change the destination using Save Location in the creation panel; macOS may still request authorization when write access is missing.

Choose File → Quick Search… or press Command-Shift-K in FileMint. To open it from another app, enable Enable Global Shortcut under General → Quick Search. First enable suggests Control-Option-K; you can record another combination. The global shortcut starts off and works while FileMint is running.

Enable the module and Copy File Contents under Extensions → File & Folder Tools, then right-click one supported text file in Finder. This tool starts off.

## Details

- **Direct creation**: App, menu-bar and search entries open the shared creation panel without a preliminary folder picker. Existing drafts remain intact. Only Create writes a file; cancelling saves nothing.
- **Compact image window**: Fit the window to visible controls instead of leaving empty space below the preview. Text, Office and Create and Open variants retain their spacing.
- **Settings navigation**: Rapid arrow keys advance the selected page in order. Scroll only when the selected row moves outside the visible area.
- **Quick Search**: Browse actions, templates, favorites and settings with keyboard navigation. Dismissal retains the session's query, category and selection; successful execution resets them. Native dialogs take priority, and older asynchronous work cannot close a reopened search window.
- **Copy File Contents**: Preserve complete whitespace, line endings and Unicode from one ordinary local text file. Accept UTF-8, BOM-declared UTF-16 and a fully validated, limited RTF subset. Both source and decoded text are limited to 8 MiB. Never truncate; read failures and cancellation leave the clipboard untouched. RTF attachments, tables and unsupported formatting are rejected.
- **Update summaries and help**: About shows the available version's localized summary and release-notes link. Open the official online guide from Help, the menu bar or About.
- **Reliability**: Improve OCR sizing for large square images and processing of templates with many variables. Failed settings saves restore visible state; queued operations retain expiry and ordering checks.

## Before you update

Requires an M-series Mac running macOS 13 or later; no Intel code is included. Upgrade through About → Check for Updates → Update and Restart, or install the DMG manually. Existing templates, folder grants, app choices and feature switches are retained. The global shortcut and Copy File Contents default off when older settings omit them. DMG, ZIP, checksums and both signed update feeds remain available. Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later.

# FileMint 0.8.0

## 新功能与改进

- **批量重命名**：在 Finder 中选择同一文件夹内的 2–1,000 个文件或普通文件夹，按规则替换、添加文字、编号、转换大小写，或粘贴逐行名称。执行前预览全部结果，保留扩展名与隐藏状态；冲突会阻止执行，不覆盖已有项目。首版支持本地可写 APFS。
- **撤销与中断恢复**：保留最近一次成功批量重命名的撤销入口，撤销前核对项目与目标名称。中断后可恢复操作前名称；无法自动恢复时保留文件与恢复记录，并提供导出证据及手动解除阻塞入口。
- **文件信息与校验值**：选中一个普通文件，查看名称、类型、大小、位置和日期。点击“计算”后生成 SHA-256、SHA-512、SHA-1、MD5 或全部四种校验值，支持取消、拷贝和粘贴比对。打开面板不会自动读取内容计算；检测到文件变化、取消或读取失败时不保留成功结果。校验值不是加密，也不能单独证明来源可信，MD5 / SHA-1 仅用于兼容旧校验值。
- **更稳妥的操作交接**：批量重命名可复用有效的文件夹授权；文件校验期间退出或更新重启会先取消读取并等待清理。Finder 会隐藏不支持文件信息操作的项目入口。

## 启用与升级

在“扩展功能 → 文件（夹）工具”开启总开关，再分别开启“批量重命名”和“文件信息”；两个新工具默认关闭，可独立设置菜单位置。批量重命名仅从 Finder 多选入口启动；“撤销上次批量重命名”位于结果面板及主应用“文件”菜单。

正式安装包支持 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。可通过“关于 → 检查更新 → 更新并重启”升级，也可下载 DMG 手动安装。继续提供 DMG、ZIP、校验文件和两种签名更新源。已有模板、应用选择、文件夹授权和开关设置保留。0.5.7/0.5.8 用户仍需手动安装 0.5.9 或更新版本一次。

## New features and improvements

- **Batch Rename**: Select 2–1,000 files or ordinary folders in one Finder directory. Replace or add text, number names, change case, or paste a list of names. Preview every result before renaming, retaining extensions and hidden status. Conflicts block execution without overwriting existing items. Initial support is local, writable APFS.
- **Undo and interrupted-operation recovery**: Undo the most recent successful batch rename after checking current items and destination names. Interrupted operations offer restoration of their pre-operation names. When automatic recovery is unavailable, files and recovery records remain available, with evidence export and an explicit manual-unblock action.
- **File Info and checksums**: Inspect one ordinary file's name, kind, size, location and dates. Choose SHA-256, SHA-512, SHA-1, MD5 or all four, then explicitly calculate, cancel, copy or compare a pasted value. Opening the panel does not calculate checksums. Detected changes, cancellation and read failures discard results. Checksums are not encryption or proof of origin; MD5 and SHA-1 are for legacy compatibility.
- **Safer operation handoff**: Reuse valid batch-rename folder grants. Quit and update-restart requests cancel active checksum reads and wait for cleanup. Finder hides File Info for unsupported selections.

## Enable and upgrade

Under **Extensions → File & Folder Tools**, enable the module, then enable **Batch Rename** and **File Info** separately. Both new tools start off and have independent menu placement. Start batch renaming from Finder's multiple selection; **Undo Last Batch Rename** is available in the result panel and the app's **File** menu.

The stable installer supports M-series Macs running macOS 13 or later and contains no Intel code. Upgrade through **About → Check for Updates → Update and Restart**, or install the DMG manually. DMG, ZIP, checksums and both signed update feeds remain available. Existing templates, application choices, folder grants and feature settings are retained. Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later.

# FileMint 0.7.0

## 新功能与改进

- **独立配置新建菜单位置**：为“新建文件…”、从剪贴板新建、图片粘贴为文件以及每个模板分别选择一级菜单、子菜单或隐藏。模板启用状态与菜单位置分别保存，升级后沿用原有菜单层级。
- **统一 Finder 设置**：创建、文件工具、资源工具、使用 App 打开与常用文件（夹）页面优先展示 Finder 菜单设置，统一控件对齐和底部间距。资源工具的 Finder 开关关闭时，仍可从主应用使用图片工具。
- **模板操作更直接**：新建按钮提供文本与剪贴板入口，双击模板进入编辑。模板列表保留默认标记、菜单位置与停用状态；编辑面板继续提供图标配置。
- **新的图片压缩引擎**：JPEG 使用 MozJPEG，PNG 与 TIFF 使用无损编码，HEIC 继续使用系统编码器。保留原图和尺寸，显示实际输出大小；成功编码的结果即使变大也会保存，质量设置不代表目标体积百分比。
- **ZIP 在线更新包**：新增签名、公证的 ZIP 包供新版更新器使用，同时保留 DMG、校验文件和旧版更新源，支持已有客户端直接升级及跨版本升级。

## 系统要求与升级

正式安装包支持 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。可通过“关于 → 检查更新 → 更新并重启”升级，也可下载 DMG 手动安装。已有模板、应用选择、文件夹授权和开关设置保留；新建菜单迁移沿用原有层级。0.5.7/0.5.8 用户仍需手动安装 0.5.9 或更新版本一次。

## New features and improvements

- **Individual creation-menu placement**: Choose the main menu, submenu or Hidden separately for New File, New File from Clipboard, Paste Image as File and each template. Template enablement and menu placement are stored separately; upgrades retain the previous menu level.
- **Consistent Finder settings**: Creation, File & Folder Tools, Resource Tools, Open with App and Favorite Locations put Finder menu settings first, with aligned controls and consistent bottom spacing. Image tools remain available in the app when their Finder integration is off.
- **Direct template actions**: The New File split button provides text and clipboard entry points. Double-click a template to edit it. The list retains default markers, menu placement and disabled states; icon configuration remains in the editor.
- **Dedicated image compression**: JPEG uses MozJPEG, PNG and TIFF use lossless encoding, and HEIC keeps the system encoder. Originals and dimensions are preserved, with actual output sizes shown. Every successful encoding is saved, including larger results; quality is not a target-size percentage.
- **ZIP online-update archive**: Add a signed, notarized ZIP for new clients while retaining the DMG, checksums and legacy feed so existing clients can upgrade directly, including across skipped versions.

## System requirements and upgrading

The stable installer supports M-series Macs running macOS 13 or later and contains no Intel code. Upgrade through **About → Check for Updates → Update and Restart**, or install the DMG manually. Existing templates, application choices, folder grants and feature settings are retained; creation-menu migration preserves the previous menu level. Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later.

## 关联问题 / Related issues

- [#8：设置布局一致性与 Finder 菜单项按需隐藏](https://github.com/FileMintApp/FileMint/issues/8)
- [#7：压缩后的图片体积比原始文件还大](https://github.com/FileMintApp/FileMint/issues/7)

# FileMint 0.6.8

## 修复与改进

- **指定应用打开**：创建成功后直接唤起并使用模板指定的应用打开新文件，修复已配置的编辑器或 Office 应用被错误拒绝的问题。新建面板中的临时应用选择同样生效。
- **尊重系统默认应用**：选择“使用默认应用打开”时，直接遵循 macOS 当前的文件关联，不再额外限定编辑器或文件格式，不修改系统默认关联。
- **准确的失败提示**：区分应用不可用、指定应用打开失败与系统默认打开失败。已保存文件会保留，重试打开不会重复创建文件。

## 系统要求与升级

正式安装包支持 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。可通过“关于 → 检查更新 → 更新并重启”升级。已有模板、创建后动作、应用选择和文件夹授权保留；“创建后打开”的开启状态保持不变。最终能否打开由 macOS 和接收应用决定，应用不可用或不支持文件时会显示错误并保留文件。

## Fixes and improvements

- **Open with the selected app**: After creation, activate the template's chosen app and open the new file directly, fixing incorrect rejection of configured editors and Office applications. Temporary application choices in the creation panel work the same way.
- **Respect the system default app**: Open with the current macOS file association without imposing an additional editor or file-format restriction. System associations remain unchanged.
- **Accurate recovery messages**: Distinguish unavailable applications, selected-app opening failures and system-default opening failures. Preserve the saved file and retry opening without creating another file.

## System requirements and upgrading

The stable installer supports M-series Macs running macOS 13 or later and contains no Intel code. Upgrade through **About → Check for Updates → Update and Restart**. Existing templates, post-creation actions, application choices, folder grants and the Create and Open setting are retained. macOS and the receiving application determine whether a file can be opened; failures preserve the file and show a recovery message.

# FileMint 0.6.7

## 新功能

- **拷贝模板**：从现有文本或 Word / Excel 模板创建独立副本，保留内容、图标和创建后动作。保存前可修改，取消不改变原模板。
- **按需预览**：在“创建 → 模板预览”开启后，查看文本的实际输出内容；Office 模板使用系统 Quick Look，提供器不可用时显示说明。预览默认关闭，不修改原文档。
- **创建后打开**：在“创建 → 创建后打开”开启后，为模板选择创建后动作，也可在新建面板临时选择应用。所选应用显示名称与图标；打开失败保留已保存文件，并可重新选择应用，不会重复创建。
- **模板导入导出**：通过 `.filemint-templates` 模板包备份、迁移或分享文本及 Word / Excel 模板。导入前核对新增、跳过或另存为副本，不覆盖已有模板；模板包不包含本机路径和文件夹授权，也不会开启预览或创建后打开。

## 修复与改进

- **保留损坏设置的恢复机会**：模板记录损坏时保留原始设置并进入恢复流程，避免用默认模板覆盖现有配置。
- **复合后缀切换**：拷贝 `.d.ts` 等模板后切换格式，会替换完整后缀，预览和创建使用一致的文件名。
- **导入更稳健**：提前核对文本展开和设置容量，限制重复引用带来的内存占用；导入审核与提交保持一致，取消或失败不会覆盖已有模板和导出目标。
- **自动检查避开弹窗**：原生 sheet 或模态窗口显示期间延后自动更新检查，关闭后恢复单次定时检查，避免打断正在进行的编辑和导入审核。

## 系统要求与升级

正式安装包支持 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。可通过“关于 → 检查更新 → 更新并重启”升级。已有模板、排序、默认项和授权保留；模板预览与创建后打开默认关闭，可分别按需开启。应用不可用或未通过验证时，请重新选择应用。0.5.7/0.5.8 用户仍需手动安装 0.5.9 或更新版本一次。

## New features

- **Copy templates**: Create an independent draft from a text or Word / Excel template, retaining its content, icon and post-creation action. Edit before saving; cancelling leaves the original unchanged.
- **Optional previews**: Enable **Creation → Template Preview** to inspect resolved text output. Office templates use system Quick Look, with guidance when a provider is unavailable. Preview starts off and never edits the original document.
- **Create and Open**: Enable **Creation → Create and Open** to configure a template's post-creation action or choose an app temporarily in the creation panel. Selected apps show their names and icons. If opening fails, the saved file remains available and another app can be selected without creating it again.
- **Import and export templates**: Back up, move or share text and Word / Excel templates in `.filemint-templates` packages. Review Add, Skip or Save as Copy before importing, without replacing existing templates. Packages exclude local paths and folder grants and never enable preview or opening.

## Fixes and improvements

- **Recover damaged settings**: Preserve the original settings and enter recovery when template records are corrupt, instead of replacing them with defaults.
- **Compound suffix changes**: Switching formats after copying a template such as `.d.ts` replaces its complete suffix and keeps preview and creation names consistent.
- **More robust imports**: Check expanded text and settings capacity before materializing content, bound memory used by repeated references, and keep import review consistent with commit. Cancellation or failure preserves existing templates and export destinations.
- **Defer automatic checks during dialogs**: Wait while native sheets or modal windows are active, then resume a single scheduled update check without interrupting editing or import review.

## System requirements and upgrading

The stable installer supports M-series Macs running macOS 13 or later and contains no Intel code. Upgrade through **About → Check for Updates → Update and Restart**. Existing templates, order, defaults and grants are retained. Template Preview and Create and Open start off and can be enabled independently. Select another app if the chosen app is unavailable or fails validation. Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later.

# FileMint 0.6.6

## 改进

- **内置模板资源加载兼容性**：补齐 SwiftPM 测试构建中的资源包定位，修复部分工具链下两项 Office 模板测试无法读取资源的问题。正式应用和 Finder 扩展仍只读取随包资源。
- **空白 Word / Excel 模板**：包含 0.6.5 新增的 `.docx` 文档和单工作表 `.xlsx` 工作簿。新安装默认启用；从较早版本升级后可在“模板与类型”中按需启用。已有模板、排序及默认选择保留。
- 本版同时包含 0.6.5 的文件夹授权记忆、快速新建授权恢复、收藏识别和图片工具状态修复。

## 系统要求与升级

正式安装包支持 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。可通过“关于 → 检查更新 → 更新并重启”升级。0.5.7/0.5.8 用户仍需手动安装 0.5.9 或更新版本一次。

## Improvements

- **Built-in template resource compatibility**: Locate package resources correctly in SwiftPM test builds, fixing two Office-template tests on affected toolchains. The production app and Finder extension continue to load only their own bundled resources.
- **Blank Word / Excel templates**: Includes the `.docx` document and single-sheet `.xlsx` workbook added in 0.6.5. Both are enabled on new installations; enable them in **Templates & Types** after upgrading from earlier versions. Existing templates, order and defaults are preserved.
- Also includes the 0.6.5 fixes for remembered folder access, quick-creation authorization recovery, favorite identity and image-tool preparation state.

## System requirements and upgrading

The stable installer supports M-series Macs running macOS 13 or later and contains no Intel code. Upgrade through **About → Check for Updates → Update and Restart**. Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later.

# FileMint 0.6.5

## 新功能

- **内置空白 Word / Excel 模板**：直接创建 `.docx` 文档或含一个空白工作表的 `.xlsx` 工作簿，无需先导入模板。新安装默认启用；升级后可在“模板与类型”中勾选“Word 文档”和“Excel 工作簿”。已有自定义模板、排序和默认选择会保留。
- **继续复用自己的文档**：内置模板与导入的 Word / Excel 文档模板共存，均可改名、排序、设为默认或移除。恢复内置模板时保留自定义模板和有效默认项；创建同名文档仍自动编号，不覆盖已有文件。

## 修复与改进

- **记住“使用 App 打开”的文件夹授权**：首次允许访问后，可在重启 FileMint 后继续复用有效授权。文件夹被替换、授权失效或菜单范围变化时重新核对权限；不会扩大 Finder 菜单范围。
- **快速新建授权恢复**：修复目标目录需要额外授权时，Finder 快速新建请求可能被提前丢弃的问题。
- **收藏识别更稳定**：改进卷重新挂载后对已改名收藏项目的识别，避免添加重复条目。
- **图片工具状态恢复**：取消或关闭预览后正确清除准备状态，后续图片处理可以继续。

## 系统要求与升级

0.6.5 正式安装包面向运行 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。运行 0.6.4 的 M 系列用户可通过“关于 → 检查更新 → 更新并重启”升级。新增 Office 模板在升级后默认关闭，可按需启用；创建文件无需安装办公软件。

0.5.7/0.5.8 用户仍需先手动安装 0.5.9 或更新版本一次，修复旧版自身无法修复的更新器签名权限问题。

## New features

- **Built-in blank Word / Excel templates**: Create `.docx` documents or `.xlsx` workbooks with one empty worksheet, without importing a template first. New installations enable both presets; after upgrading, enable **Word Document** and **Excel Workbook** in **Templates & Types**. Existing custom templates, order and defaults are preserved.
- **Keep using your own documents**: Built-in and imported Word / Excel templates coexist. Rename, reorder, choose defaults or remove them. Restoring built-ins preserves custom templates and valid defaults; document name collisions remain numbered without overwriting existing files.

## Fixes and improvements

- **Remember Open with App folder access**: Reuse a valid first-use folder grant after restarting FileMint. Recheck access when a folder is replaced, a grant becomes invalid or the configured menu scope changes, without broadening Finder scope.
- **Recover quick creation through authorization**: Fixed Finder quick-creation requests being discarded before the main app could request required folder access.
- **More reliable favorite identity**: Better recognize renamed favorites after a volume is remounted, avoiding duplicate entries.
- **Reset image-tool preparation state**: Cancelling or closing a preview correctly clears its preparation state so later image operations can proceed.

## System requirements and upgrading

The 0.6.5 stable installer targets M-series Macs running macOS 13 or later and contains no Intel code. M-series users on 0.6.4 can upgrade through **About → Check for Updates → Update and Restart**. New Office templates are disabled on upgrade until enabled in settings. Creating files requires no Office installation.

Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later to fix updater signing permissions that those versions cannot repair themselves.

## 关联问题 / Related issue

- [#6：记住“使用 App 打开”的文件夹授权](https://github.com/FileMintApp/FileMint/issues/6)

# FileMint 0.6.4

## 修复与改进

- **单色图标适配系统明暗主题**：修复深色 Finder 菜单中单色图标仍显示为黑色的问题。新建文件的 F 图标、模板和工具菜单在系统深色主题下显示白色，浅色主题下显示黑色。
- **主题切换自动生效**：切换系统明暗主题后，下次打开 Finder 菜单即使用对应的单色图标，无需重启 FileMint 或 Finder。
- **保留彩色配色**：彩色模式继续使用默认或已保存的配色；切换图标模式保留原有符号和颜色设置。

## 系统要求与升级

0.6.4 正式安装包面向运行 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。运行 0.6.3 的 M 系列用户可通过“关于 → 检查更新 → 更新并重启”升级，已有模板和菜单设置会保留。

0.5.7/0.5.8 用户仍需先手动安装 0.5.9 或更新版本一次，修复旧版自身无法修复的更新器签名权限问题。

## Fixes and improvements

- **Monochrome icons adapt to the system appearance**: Fixed black monochrome icons in dark Finder menus. The New File F logo, templates and tool menus now use white icons in the system's dark appearance and black icons in its light appearance.
- **Theme changes apply automatically**: After changing the system appearance, the next opened Finder menu uses the matching monochrome icons without restarting FileMint or Finder.
- **Saved colors are preserved**: Colored mode continues to use its default or saved palette. Switching icon styles preserves the existing symbols and color settings.

## System requirements and upgrading

The 0.6.4 stable installer targets M-series Macs running macOS 13 or later and contains no Intel code. M-series users on 0.6.3 can upgrade through **About → Check for Updates → Update and Restart**. Existing templates and menu settings are preserved.

Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later to fix updater signing permissions that those versions cannot repair themselves.

## 关联问题 / Related issue

- [#5：系统单色风格没有适配深色模式](https://github.com/FileMintApp/FileMint/issues/5)

# FileMint 0.6.3

## 新功能与改进

- **Finder 菜单图标自定义**：为新建文件、模板和支持的工具菜单选择系统符号及配色，支持搜索、预览和恢复默认。使用 App 打开的应用项仍保留应用自身图标。
- **系统单色图标**：在“通用 → 外观 → Finder 菜单图标”选择“彩色”或“系统单色”。单色图标跟随 Finder 的外观和菜单高亮；切回彩色后保留原有符号与配色。
- **拷贝当前文件夹路径**：启用文件（夹）工具和“拷贝路径”后，可在菜单显示范围内的 Finder 文件夹空白处右键，拷贝当前文件夹的完整路径。

## 系统要求与升级

0.6.3 正式安装包面向运行 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。运行 0.6.2 的 M 系列用户可通过“关于 → 检查更新 → 更新并重启”升级。现有文件、模板和菜单设置会保留，Finder 菜单图标默认沿用彩色样式。

0.5.7/0.5.8 用户仍需先手动安装 0.5.9 或更新版本一次，修复旧版自身无法修复的更新器签名权限问题。

## New features and improvements

- **Custom Finder menu icons**: Choose a system symbol and colors for New File, templates and supported tool menus, with search, preview and reset. Configured Open with App entries retain their application icons.
- **System Monochrome icons**: Choose Colored or System Monochrome under **General → Appearance → Finder Menu Icons**. Monochrome follows Finder's appearance and menu highlighting; switching back to Colored preserves the saved symbols and colors.
- **Copy the current folder path**: Enable File & Folder Tools and Copy Paths, then right-click an in-scope Finder folder background to copy that folder's full path.

## System requirements and upgrading

The 0.6.3 stable installer targets M-series Macs running macOS 13 or later and contains no Intel code. M-series users on 0.6.2 can upgrade through **About → Check for Updates → Update and Restart**. Existing files, templates and menu settings are preserved; Finder menu icons keep Colored as the default.

Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later to fix updater signing permissions that those versions cannot repair themselves.

## 关联问题

- [#3：菜单图标切换与 macOS 风格图标](https://github.com/FileMintApp/FileMint/issues/3)
- [#1：文件夹空白处右键拷贝当前路径](https://github.com/FileMintApp/FileMint/issues/1)

# FileMint 0.6.2

## 新功能

- **从剪贴板新建**：在 Finder、主应用或菜单栏主动选择后，将单项纯文本预填到新建文件面板。可先修改文件名、格式、目录和正文；只有点按“创建”才会写入文件。
- **在当前目录打开 App**：Finder 的“使用 App 打开”现在也支持当前文件夹或单个普通文件夹。已配置的终端可在设置中选择“跟随终端”“新标签页”或“新窗口”；文件选择仍沿用原有打开方式。

## 改进

- 改进常用文件（夹）的保存、搜索与定位；正在创建文件或整理收藏时，退出和更新重启会等待操作完成。
- 调整“使用 App 打开”设置布局和窗口尺寸，在中英文及浅色、深色界面中保持操作项可见。

## 系统要求与升级

0.6.2 正式安装包面向运行 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。运行 0.6.1 的 M 系列用户可通过“关于 → 检查更新 → 更新并重启”升级。已发布旧版安装包的兼容范围不变。

0.5.7/0.5.8 用户仍需先手动安装 0.5.9 或更新版本一次，修复旧版自身无法修复的更新器签名权限问题。

## New features

- **New File from Clipboard**: Explicitly choose the action in Finder, the app or the menu bar to prefill a creation draft from one plain-text clipboard item. Edit the name, format, destination and text before saving; only Create writes a file.
- **Open the current folder with an app**: Finder's Open with App action now accepts the current folder or one ordinary selected folder. Configured terminals offer Follow App, New Tab and New Window choices in settings. File selections retain their existing opening behavior.

## Improvements

- Improved Favorite Locations saving, search and locate behavior. Quit and update restart wait for active creation or favorite edits to finish.
- Refined the Open with App settings layout and window sizing across Chinese, English, light and dark appearances.

## System requirements and upgrading

The 0.6.2 stable installer targets M-series Macs running macOS 13 or later and contains no Intel code. M-series users on 0.6.1 can upgrade through **About → Check for Updates → Update and Restart**. Previously published installers keep their original compatibility.

Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later to fix updater signing permissions that those versions cannot repair themselves.

# FileMint 0.6.1

## 新功能

- **常用文件（夹）**：主动保存本地文件或文件夹，按名称、路径或分组搜索、固定并快速定位。Finder 和菜单栏只展示有限的已保存项目；FileMint 不扫描目录或读取文件内容。
- **Finder 显示切换**：在“Finder 与文件夹”或菜单栏中明确点按后切换隐藏项目显示。首次使用需要在 macOS 辅助功能设置中授权；FileMint 不猜测或保存 Finder 当前的显示状态。
- **移除图片隐私元数据**：为支持的 JPEG、PNG、TIFF 和普通单图 HEIC 生成经读取校验的 `-clean` 副本，不修改原图。重新编码可能改变文件大小或颜色；画面中可见的信息不会被移除。

## 设置改进

- 可编辑或移除内置和自定义文件类型，按需恢复内置类型；拖动排序显示清晰的插入位置。模板身份、顺序和用户设置会保留。
- 收藏管理页支持按名称、路径、分组、文件夹或可用状态查找已保存项目，并提供批量整理操作。

## 系统要求与升级

0.6.1 正式安装包面向运行 macOS 13 或更新版本的 M 系列 Mac，不含 Intel 代码。Intel Mac 不能安装或通过应用内更新升级到 0.6.1；0.5.10 及更早已发布安装包保留各自原有兼容范围。运行 0.6.0 的 M 系列用户可通过“关于 → 检查更新 → 更新并重启”升级。

0.5.7/0.5.8 用户仍需先手动安装 0.5.9 或更新版本一次，修复旧版自身无法修复的更新器签名权限问题。

## New features

- **Favorite Locations**: Save local files or folders you choose, then search, group, pin and locate them. Finder and the menu bar show a bounded list of saved items; FileMint does not crawl folders or read file contents.
- **Finder display toggle**: Click the action in Finder & Folders or the menu bar to toggle hidden items. First use requires Accessibility permission in macOS. FileMint does not guess or save Finder's current display state.
- **Remove Private Metadata**: Create a verified `-clean` copy of supported JPEG, PNG, TIFF and ordinary single-image HEIC files without changing the original. Re-encoding may affect size or color; information visible in the pixels is outside this feature's scope.

## Settings improvements

- Edit or remove built-in and custom file types, restore built-ins when needed, and reorder types with a clear insertion marker. Template identity, order and user settings are retained.
- The Favorite Locations manager can search saved items by name, path, group, kind or availability and supports batch organization.

## System requirements and upgrading

The 0.6.1 stable installer targets M-series Macs running macOS 13 or later and contains no Intel code. Intel Macs cannot install or update to 0.6.1; published installers through 0.5.10 retain their original compatibility. M-series users on 0.6.0 can upgrade through **About → Check for Updates → Update and Restart**.

Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later to fix updater signing permissions that those versions cannot repair themselves.

# FileMint 0.6.0

## 改进

- Finder 菜单可调整“使用 App 打开”的项目顺序，也可选择“新建文件”显示在主菜单或子菜单。
- 文件移动和删除会在执行时重新校验授权范围、所选项目和目标；源项目变化、路径越界或目标重名时会拒绝操作。无效设置文件不会被保存覆盖。
- “完全磁盘访问”设置入口会打开适用于 macOS 13 及更新版本的系统设置页面；权限仍需由用户在 macOS 中确认。

## 系统要求与升级

0.6.0 正式安装包面向运行 macOS 13 或更新版本的 M 系列 Mac。此版本不含 Intel 代码，Intel Mac 不能安装或通过应用内更新升级到 0.6.0；已发布的 0.5.10 及更早版本保留各自原有兼容范围。0.5.10 的 M 系列用户可通过“关于 → 检查更新 → 更新并重启”升级。

0.5.7/0.5.8 用户仍需先手动安装 0.5.9 或更新版本一次，修复旧版自身无法修复的更新器签名权限问题。

## Improvements

- Reorder **Open with App** entries in Finder and choose whether **New File** appears in the main menu or a submenu.
- File moves and deletions recheck authorized scope, item identity and destination at execution time. Changed sources, paths outside scope and name conflicts are rejected. Invalid settings files are not overwritten by saves.
- The Full Disk Access settings shortcut opens the System Settings page used by macOS 13 and later. macOS still requires the user to confirm the permission.

## System requirements and upgrading

The 0.6.0 stable installer targets M-series Macs running macOS 13 or later. It contains no Intel code, so Intel Macs cannot install or update to 0.6.0. Published installers through 0.5.10 retain their original compatibility. M-series users on 0.5.10 can upgrade through **About → Check for Updates → Update and Restart**.

Versions 0.5.7/0.5.8 still require one manual installation of 0.5.9 or later to fix updater signing permissions that those versions cannot repair themselves.

# FileMint 0.5.10

## 改进

- Finder 扩展未启用时，“通用”页会显示启用引导，并提供打开系统扩展设置的按钮；“Finder 与文件夹”页也会显示对应 macOS 版本的设置路径。返回应用后会刷新扩展状态。
- 官网新增中英文使用指南，按实际操作介绍文件创建、模板、图片与文件工具，以及 Finder 菜单或文件夹访问未生效时的处理方法。
- 发布流程加强版本、签名权限、Sparkle 安装器、Apple 公证及远端资产的一致性校验。

## 升级说明

已安装 0.5.9 的用户可以通过“关于 → 检查更新 → 更新并重启”升级。0.5.7/0.5.8 的安装器权限问题仍需先手动安装一次新版；旧版自身无法修复其签名权限。

## Improvements

- When the Finder extension is disabled, General shows setup guidance and a button to open macOS extension settings. Finder & Folders also shows the settings path for the current macOS version. The app refreshes extension status when you return.
- The website now has bilingual task-based guides for creating files, using templates, image and file tools, and resolving missing Finder menus or folder access.
- Release checks now validate version progression, signed permissions, the Sparkle installer, Apple notarization, and consistency of the uploaded assets.

## Upgrading

Users on 0.5.9 can upgrade through About → Check for Updates → Update and Restart. Versions 0.5.7/0.5.8 still require one manual installation because their existing signed installer permissions cannot be repaired remotely.

# FileMint 0.5.9

## 修复

- 修复正式包签名时未展开 Sparkle 安装器权限的问题，避免应用内更新在安装阶段被 macOS 沙盒拒绝。
- 发布流程新增签名内权限校验，阻止错误权限的安装包通过构建和发布验证。
- 增加真实沙盒应用的下载、替换与自动重启验证。

## 升级说明

已确认 0.5.7 和 0.5.8 受此问题影响。请退出旧版，手动将本版拖入“应用程序”替换，推出安装磁盘后重新打开。旧版自身的签名权限无法通过远端更新修正，因此需要手动安装这一次。

## Fixes

- Resolve Sparkle installer entitlement variables during release signing so the macOS sandbox permits in-app installation.
- Validate the entitlements embedded in signed bundles and reject incorrectly configured release artifacts.
- Add a real sandboxed update check covering download, replacement and automatic relaunch.

## Upgrading

Versions 0.5.7 and 0.5.8 are confirmed affected. Quit the old app, manually replace it in Applications, eject the installer and reopen FileMint. A remote update cannot repair the running old app's signed permissions, so this upgrade requires one manual installation.

# FileMint 0.5.8

> 后续确认：0.5.7/0.5.8 的更新安装权限有误，需要手动安装 0.5.9 一次。下文保留本版原始功能记录。
>
> Follow-up: 0.5.7/0.5.8 have incorrect updater entitlements. Manually install 0.5.9 once. The original feature notes are retained below.

## 新功能

- **使用 App 打开**：在「扩展功能 → 使用 App 打开」添加常用应用，然后在 Finder 中用它打开所选文件或文件夹。每个应用可独立放在一级菜单或子菜单，不改变系统默认打开方式。
- **图片粘贴为文件**：将拷贝的截图或图片带入创建面板，预览、命名后保存为 PNG。同名时自动编号，取消不会生成文件。
- **同格式多模板**：为同一种格式保存不同的模板、默认文件名和初始内容，并指定默认模板。在 Finder 或创建面板中按模板名称选择。
- **Word / Excel 文档模板**：导入 `.docx`、`.xlsx`，从模板创建保留原有格式和内容的独立副本；导入后不再依赖原文件的位置。
- **主题设置**：在「通用 → 外观 → 主题」选择跟随系统、浅色或深色。默认跟随系统，切换即时生效并保存。

## 体验改进

- 修正设置页下拉框的右对齐，统一控件尺寸、分组标题、说明文字、按钮反馈和禁用状态。
- 创建面板支持 Tab / Shift-Tab 切换输入项；切换模板时保留已编辑的文件名和内容。
- 调整中英文、浅深色和最小窗口尺寸下的布局，保持设置页与创建、图片处理窗口的视觉一致。

## New features

- **Open with App**: Add your go-to apps under Extensions, then open selected Finder files or folders with them. Each app can appear in the main menu or a submenu without changing default file associations.
- **Paste Image as File**: Preview and name a copied screenshot or image, then save it as PNG. Existing names are numbered; cancelling creates no file.
- **Multiple templates per format**: Keep separate templates, default filenames and starter content for one format. Set a default and select templates by name in Finder or the creation panel.
- **Word / Excel document templates**: Import `.docx` or `.xlsx` and create independent copies with the original formatting and content. Imported templates no longer depend on the source file's location.
- **Theme settings**: Choose Follow System, Light or Dark in General → Appearance → Theme. Follow System is the default; changes apply immediately and persist.

## Improvements

- Right-align settings pickers and standardize control sizes, section headings, supporting text, button feedback and disabled states.
- Use Tab / Shift-Tab to move through the creation form. Edited filenames and content are preserved when switching templates.
- Refine Chinese and English layouts in light/dark mode and at minimum window size, with consistent settings, creation and image-processing windows.

## 安装与更新 / Installation and updates

支持 macOS 13 及以上，Apple 芯片与 Intel 共用一个 DMG。0.5.5 及之后的版本可通过「关于 → 检查更新 → 更新并重启」升级；0.5.4 及更早版本请手动安装本版一次。

Requires macOS 13 or later, with one universal DMG for Apple silicon and Intel. Version 0.5.5 and later can use About → Check for Updates → Update and Restart; upgrade manually once from 0.5.4 or earlier.

正式安装包在 Developer ID 签名、Apple 公证接受、票据附加与校验通过后发布，随附 SHA-256 校验文件和签名的 `appcast.xml`。

The stable installer is published after Developer ID signing, accepted Apple notarization, stapling and verification, with a SHA-256 checksum and signed `appcast.xml`.

# FileMint 0.5.7

## 产品展示与文档 / Product presentation and documentation

- 官网首页和 README 重新整理，突出小体积原生 macOS app、Finder 工作流、本地处理和清晰的隐私边界。
- 官网与 README 增加当前安装版的 Finder、创建面板、资源工具和文件（夹）工具截图。
- 安装与隐私说明同步资源工具、文件工具和当前 0.5.7 安装包信息。

- The website and README now lead with FileMint's small native macOS footprint, Finder workflow, local processing and clear privacy boundaries.
- Current installed-build screenshots cover Finder menus, the creation panel, Resource Tools and File & Folder Tools.
- Installation and privacy documentation now match Resource Tools, File & Folder Tools and the 0.5.7 installer.

# FileMint 0.5.6

已于 2026-09-18 发布：[GitHub Release v0.5.6](https://github.com/FileMintApp/FileMint/releases/tag/v0.5.6)。DMG、SHA-256 校验和和 `appcast.xml` 均已发布；签名、公证与远端下载核验见 [0.5.6 发布验证记录](RELEASE_VERIFICATION_0.5.6.md)。

## 新功能 / New features

- 文件（夹）工具支持逐项选择 Finder 一级菜单或二级菜单，包括「将所选项目移到此处」。同一项只显示一次，空子菜单自动隐藏；新建文件菜单和创建流程保持不变。
- 新增「彻底删除」。它只处理点按时捕获的所选项目，默认需要二次确认并绕过废纸篓；可明确改为“直接静默删除”。静默模式不会跳过文件夹授权，删除符号链接时只删除链接本身。
- 新增「隔空投送」。它在点击后拉起 macOS 原生隔空投送界面，由用户选择接收设备；不会自动发送或回退为其他分享方式。
- 彻底删除和隔空投送默认关闭，可在文件（夹）工具中分别启用；设置开关改为系统小尺寸。

- File & Folder Tools now lets every action choose Finder's main menu or the submenu, including Move Selected Items Here. An action appears once only, empty submenus disappear, and New File remains unchanged.
- Delete Permanently handles only the captured selected items. It confirms by default and bypasses Trash, with an explicit Delete silently option. Silent deletion never bypasses folder authorization, and deleting a symbolic link removes the link rather than its target.
- AirDrop opens macOS's native recipient UI after an explicit click. The user chooses the recipient; it never sends automatically or falls back to another sharing service.
- Delete Permanently and AirDrop start disabled and can be enabled separately. Settings switches now use the native small control size.

# FileMint 0.5.5

## 新功能 / New features

### 设置页改为侧栏结构 / Redesigned settings sidebar

- 设置不再把所有选项挤在同一页。新的固定侧栏将通用、创建行为、模板与类型、Finder 与文件夹、扩展功能和关于分开，进入后能直接看到每一页负责的内容。
- 通用页集中管理界面语言、登录时启动、菜单栏和自动检查更新；创建行为页集中管理同名处理与创建后在 Finder 中选中结果。
- 模板与类型仍可启用、停用、排序和编辑自定义文本类型；Finder 与文件夹页保留扩展状态、菜单范围、文件夹授权和完全磁盘访问指引。
- 侧栏底部始终提供“新建文件…”，无需先切回某个设置页。About、检查更新和可用更新提示都在同一个设置窗口中处理。
- 页面可用键盘方向键切换，中文、英文以及明暗外观下保持原生控件、可读的焦点和选中状态。

- Settings no longer place every option on one page. A persistent sidebar separates General, Creation, Templates & Types, Finder & Folders, Extensions and About, so each page has a clear purpose.
- General now groups interface language, launch at login, menu bar visibility and automatic update checks. Creation groups collision handling and revealing the completed file in Finder.
- Templates & Types keeps enable, disable, reorder and custom text-type editing. Finder & Folders retains extension status, menu scope, folder authorization and Full Disk Access guidance.
- New File… is always available at the bottom of the sidebar. About, update checks and available-update notices all stay in the same settings window.
- Arrow-key sidebar navigation, readable focus/selection states, and native controls work across Chinese, English, light and dark appearances.

### 文件（夹）工具 / File & Folder Tools

- 新增独立的“文件（夹）工具”模块，默认关闭。开启后，它以与“新建文件”并列的 Finder 根菜单出现，不会改变已有的新建文件菜单。
- 总开关下可分别开启“拷贝文件（夹）名称”“拷贝文件（夹）路径”和“移动文件（夹）”。关闭总开关会隐藏菜单，但保留各子项选择，之后可继续恢复使用。
- 拷贝名称会保留完整后缀，拷贝路径会写入完整本地路径；多选项目按 Finder 中的选择顺序逐行写入剪贴板。
- 工具只在已授权范围内、已选中的本地文件或文件夹上显示。混入范围外项目时不会悄悄只处理其中一部分；背景、工具栏和侧栏菜单也不会出现这些选择工具。
- 移动采用两步操作：先在源项目上选择“移动文件（夹）”，此时不会立即移动；再到目标文件夹空白处右键，选择最外层“将所选项目移到此处”。
- 待移动批次会保存并在重启后保留，直到成功完成或被新的源选择替换。移动前会再次检查当前开关、文件夹范围和批次标识，避免在切换 Finder 窗口或改变选择后移动错误项目。
- 同名目标绝不覆盖或合并；无效目标、已变更的源项目、将文件夹移入自身或子目录等情况会被拒绝。部分成功后，尚未完成的项目会保留以便处理问题后重试。
- 名称、路径和移动操作均不读取文件内容、不扫描目录、不监控剪贴板，也不会把路径写入日志。只有明确点按拷贝菜单项才会写入剪贴板。

- File & Folder Tools is a new standalone module, disabled by default. When enabled, it appears as a Finder root menu beside New File and leaves the existing creation menu unchanged.
- Its master switch has independent Copy Names, Copy Paths and Move File / Folder switches. Turning the master switch off hides the menu but preserves each child choice for later use.
- Copy Names retains complete suffixes, while Copy Paths writes full local paths. Multi-selection is copied to the clipboard one Finder-order item per line.
- Tools appear only for selected local files or folders inside an authorized scope. A mixed out-of-scope selection is never processed partially, and selection tools never appear in background, toolbar or sidebar menus.
- Moving is deliberate and two-step: choose Move File / Folder on source items without moving them yet, then right-click the target folder background and choose the root-level Move Selected Items Here action.
- A pending batch survives relaunch until it completes or a new source selection replaces it. Before moving, FileMint rechecks the enabled switches, folder scope and batch identity so changing Finder windows or selections cannot move the wrong items.
- Existing names are never overwritten or merged. Invalid targets, changed sources, and moving a folder into itself or a descendant are rejected. After a partial failure, unfinished items remain available to retry.
- Names, paths and moves do not read file contents, crawl folders, monitor the clipboard or write paths to logs. The clipboard is written only after you explicitly choose a Copy menu item.

### 应用内更新安装 / In-app update installation

- “关于 → 检查更新”发现新版本后，选择“更新并重启”即可下载、校验、替换应用并重新打开，不再需要先把安装包保存到 Finder。
- 安装只接受当前选择版本的不可变 appcast；会核对版本、下载地址、文件大小和 EdDSA 签名，拒绝降级、错误仓库、重定向到不可信主机、信息项或增量包。
- 检查和下载阶段显示进度并可以取消；进入解压和安装后才会锁定取消，避免显示已取消却已开始替换的错误状态。
- 正在创建文件、移动项目或编辑模态内容时，更新会保留工作并要求稍后重试；不会强制关闭 Finder、丢弃草稿或修改文件夹授权。
- 从 0.5.4 及更早版本升级时，请手动安装 0.5.5 一次；之后支持该更新器的版本可使用应用内更新。

- Once About → Check for Updates finds a newer version, choose Update and Restart to download, verify, replace and reopen the app without first saving an installer in Finder.
- Installation accepts only the selected version's immutable appcast. It checks version, download URL, size and EdDSA signature, rejecting downgrades, wrong repositories, untrusted redirects, informational items and delta packages.
- Checking and downloading show progress and can be cancelled. Cancellation locks only after extraction and installation begin, so the UI never claims a replacement was cancelled after it has committed.
- Updates preserve work and ask you to retry later while a file is being created or moved, or while modal editing is open. They never force Finder to quit, discard a draft or change folder authorization.
- Upgrade manually from 0.5.4 or earlier once. Later compatible releases can use in-app updates.

## 文档与安装 / Documentation and installation

- README、官网首页、安装页和隐私页已同步设置侧栏与文件（夹）工具的开启路径、可见范围、两步移动方式和剪贴板边界。
- 已实现的“拷贝文件（夹）名称 / 路径”不再列在未来 TODO 中；未来规划只保留尚未实现的方向。
- 0.5.5 支持 macOS 13 及以上，并提供 Apple 芯片与 Intel 通用 DMG。退出旧版，将 FileMint 拖入“应用程序”替换，推出安装磁盘，再从“应用程序”打开；Finder 扩展启用和文件夹访问仍由 macOS 与用户分别管理。

- The README, website home, installation page and privacy page now document the sidebar, File & Folder Tools enablement, visibility rules, two-step moves and clipboard boundary.
- Implemented Copy Names / Copy Paths are no longer listed as future TODOs; the roadmap retains only unfinished directions.
- FileMint 0.5.5 supports macOS 13 and later in one universal DMG. Quit the old app, replace it in Applications, eject the installer volume and reopen it. Finder extension enablement and folder access remain separate macOS and user actions.

## 发布包校验 / Release package verification

正式安装包由开发者本机为主应用、Finder 扩展和 DMG 完成 Developer ID 签名。GitHub Release 只会在 Apple 公证接受、票据已附加、挂载镜像校验和完整 SHA-256 校验通过后发布，并随包提供 appcast.xml。该本机构建不宣称 GitHub Actions 构建来源认证。

The stable installer is Developer ID signed locally for the main app, Finder extension and DMG. The GitHub Release is published only after Apple notarization is accepted, its ticket is stapled, mounted-image validation and the final SHA-256 check pass. It includes appcast.xml and does not claim GitHub Actions build provenance.

~~~sh
shasum -a 256 -c FileMint-0.5.5.dmg.sha256
~~~

详细安装与权限说明见 [安装指引 / Installation](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md)，签名、公证、校验值和远端下载验证见 [0.5.5 发布验证记录](https://github.com/FileMintApp/FileMint/blob/main/docs/RELEASE_VERIFICATION_0.5.5.md)。

For installation and permissions, read the [installation guide](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md). Signing, notarization, checksums and remote-download evidence are recorded in the [0.5.5 release verification](https://github.com/FileMintApp/FileMint/blob/main/docs/RELEASE_VERIFICATION_0.5.5.md).

## 许可 / License

个人及非商业使用免费；商业使用须获事先书面授权或单独签发的付费商业许可。打赏不授予商业权利。

Personal and non-commercial use is free; commercial use requires separate written authorization or a paid commercial license. Donations do not grant commercial rights. [License](https://github.com/FileMintApp/FileMint/blob/main/LICENSE).
