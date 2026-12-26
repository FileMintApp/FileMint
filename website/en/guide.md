---
title: FileMint User Guide
description: Set up FileDraw and Finder, filter files by kind, batch rename photos, save clipboard images, extract text with Quick Search or export JPEGs under a size limit.
pageClass: guide-page
---

<script setup>
import { withBase } from 'vitepress'
</script>

<!-- #region doc-pages -->
<nav class="doc-pages" aria-label="FileMint documentation">
  <a href="./install.html" :aria-current="$frontmatter.pageClass === 'install-page' ? 'page' : undefined">Install</a>
  <a href="./new-file.html" :aria-current="$frontmatter.pageClass === 'new-file-page' ? 'page' : undefined">New File</a>
  <a href="./guide.html" :aria-current="$frontmatter.pageClass === 'guide-page' ? 'page' : undefined">Guide</a>
  <a href="./privacy.html" :aria-current="$frontmatter.pageClass === 'privacy-page' ? 'page' : undefined">Privacy</a>
</nav>
<!-- #endregion doc-pages -->

# FileMint User Guide

Open a folder from the edge of your screen, start a document in Finder or find a template from the keyboard. Pick a task to get started.

<small class="doc-build-note">Some screenshots show development builds with sample files and settings.</small>

<nav class="doc-jumps" aria-label="Common tasks">
  <a href="#file-drawer">Browse files</a>
  <a href="#complete-the-first-time-setup">Set up Finder</a>
  <a href="#save-reusable-templates">Save templates</a>
  <a href="#project-folders">Project folders</a>
  <a href="#batch-rename">Rename in bulk</a>
  <a href="#process-images-and-extract-text">Edit images</a>
  <a href="#scan-qr-code">Scan QR codes</a>
  <a href="#if-something-is-not-working">Troubleshoot</a>
</nav>

## Open FileDraw from the screen edge {#file-drawer}

[Try FileDraw online](./filedraw-demo) to explore the eight drawer positions, folder search and Quick Look. The demo uses sample files and has no access to files on your Mac.

1. Open **Extensions → File Drawer** and enable the drawer. It starts off.
2. Click **Open File Drawer** or press <span class="doc-chord"><kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>D</kbd></span> (Control + Option + D) while FileMint is running. You can also type **FileDraw** in Quick Search and press Return.
3. Choose a folder in the locations sidebar. If macOS requests access, confirm that folder in the picker.

<a class="doc-shot" :href="withBase('/images/current/drawer-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/drawer-en.webp')" width="1312" height="1136" fetchpriority="high" alt="Coastal Journal open in File Drawer, with locations on the left and its files and folders on the right">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

| To do this | In the drawer |
| --- | --- |
| Enter or leave a folder | Use ↑ and ↓ to select, → to enter a folder and ← to go up a level. Press ⌘0 to jump to another location. |
| Find a file by name | Press ⌘F and type part of a name in the open folder. Return selects the first result. Esc returns to the list with the filter intact. |
| Preview several files | Select a file and press Space for a larger Quick Look preview. Use ↑ and ↓ to switch files, Tab to enter the preview, and Esc to return to the list. |
| Rename an item | Select one item and press Return to edit its name in place. Press Return again to save. |
| Copy a path, move an item or choose an app | Select the items, press ⌘K and type an action name. Return runs the selected action. |

Choose an edge or a corner under **File Drawer → Appearance → Screen position**. You can set width and height separately. The drawer remembers the last folder by default, or you can set a location to use each time. In the file list, ⌘⌥1, ⌘⌥2 and ⌘⌥3 switch between icons, list and compact list.

### Filter by kind or extension {#drawer-filters}

In FileDraw on Mac, press ⌘F and open the filter menu in the search bar. Choose **Files Only**, **Folders Only** or a common extension from the open folder. **All Kinds** removes the filter and keeps your search words.

Type `coast ext:pdf` to see PDFs with “coast” in their names. Try `coast kind:folder` for folders or `coast kind:file` for files. The extension matches the final part of a filename, so `ext:gz` finds `Archive.tar.gz`. Search stays within the current list.

### Drag directly from FileDraw into an app {#drawer-drag}

<p class="doc-tip">Available in FileDraw on Mac only</p>

Drag a file or folder straight from icon, list or compact list view. You can skip the collection. To drag several items together, select them and start dragging any selected item. Starting from an unselected item drags only that item.

| Drop destination | What happens |
| --- | --- |
| An app icon | The app opens items it supports. For example, drag a PNG onto the Preview icon in Finder to open it. |
| An open app window | Drop the items in an area that accepts files. The app and the drop location determine whether the items open, appear in a preview or get imported. |
| An empty spot in a Finder folder | Finder copies the items into that folder. The originals stay in place. |
| A subfolder inside FileDraw | FileDraw moves the selection into that folder. |

You can drag locally available regular files and folders into other apps. An alias, symbolic link, package or undownloaded item blocks the whole selection. Deselect those items or wait for downloads to finish, then try again. Press **Esc** during a drag to cancel.

### Collect items across folders {#drawer-collection}

<p class="doc-tip">Available in FileDraw on Mac only. The web demo uses sample files without a collection.</p>

1. In the file list, select items and press ⇧⌘S or choose **Add to Collection**. Visit another folder and add more. Click the count at the bottom to review names and source folders. Pin the drawer to keep it open when switching windows.
2. Use **Sort Collection** at the bottom to sort by **Name** or **Kind (extension)**, or return to the default **Order Added**. Drag All and Copy Here use the collection order. The file list keeps its own sort order.
3. To copy into Finder, open the destination folder. Grab the **Drag All** handle at the bottom of the drawer and drop it on an empty spot in the Finder window. The originals and the collection stay in place.
4. To copy within the drawer, browse to another folder and choose **Copy Here** (two documents in narrow drawers). Resolve duplicate names, occupied destinations or changed sources before copying. Completed copies leave the collection. Unfinished items stay available.

Collect up to 100 available local files or ordinary folders. Repeated additions count once. Links, aliases, packages and undownloaded items are excluded. Closing the drawer clears the collection. Removing items or clearing the collection leaves the originals untouched.

**Waiting for a download?** Leave Downloads open in FileDraw. FileDraw refreshes the listing when the filename changes and keeps your filter and sort order. It stops watching that folder when you leave it or close the drawer.

## Enable the Finder menu {#complete-the-first-time-setup}

1. Open FileMint from Applications. In **Finder & Folders**, check the extension status and follow the button to enable FileMint in System Settings. On macOS 15 and later, look under **General → Login Items & Extensions → Finder**. On earlier versions, look under **Privacy & Security → Extensions**.
2. Return to **Finder & Folders** and check that your working folder is in the menu scope. In Finder, right-click the folder **background** to see **New File**.
3. When an operation needs access, confirm the requested folder in the macOS picker. To grant access in advance, go to **File Access → Authorize Other Folder…**. Finder menu locations and saved read/write permissions have separate settings.

**Disk Root Access** is optional. For one working folder, grant access to that folder. If you choose to authorize the root, select the filesystem root `/` in the picker. macOS access restrictions still apply.

You can also use **New File…** from the app sidebar, or choose images directly in **Resource Tools → Use Tools**. [See the Finder menu](./new-file).

### Show Finder menus on external disks {#external-disks}

<p class="doc-tip">Off by default</p>

In **Finder & Folders**, turn on **Show Finder menus on external disks**. Connect a supported external drive or USB stick, open one of its folders in Finder and right-click. Finder may change the disk’s sidebar icon.

The switch controls where menus appear. FileMint may still ask for permission to work with files. For disk images and network shares, add the working folder manually. Turning off automatic menus keeps any locations you added yourself.

### Create your first file {#first-file}

Open **General → Create your first file**. If you already use FileMint, choose **Show steps**. Enable the Finder extension in System Settings, then return to FileMint to check its status. Choose **Maybe later** to hide the steps and resume when ready.

Choose **Authorize** and select just your working folder. FileMint checks whether it can restore saved access and whether the folder is writable. Add a location under **Finder & Folders** separately if you need its Finder menu.

Create a file in Finder or use **New File…** in the guide to open a draft directly. Check the location and choose **Create**. While expanded, the guide shows the first filename successfully saved. You can retry after cancellation or failure. Quitting clears the result and keeps your saved settings and grants.

## Create a file where you are

### Make a common file in one step

Right-click the desktop or a Finder folder background and choose an enabled format such as **New File → Markdown (.md)**. The file appears where you clicked. FileMint adds a number by default if that name is taken.

### Choose the name and starter content

Choose **New File → New File…** and enter the full name, such as `Project Brief.md`. Check the format and destination, type your first lines, then click **Create**. The app, menu bar and Quick Search also open a draft directly. You can change its destination in the panel.

<a class="doc-shot doc-portrait" :href="withBase('/images/current/create-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/create-en.webp')" width="1160" height="1108" loading="lazy" alt="Markdown draft with an editable filename, destination and starter content">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

- **Filename.** Typing a full filename sets the suffix. Choosing a different format updates the name. Text is saved as entered. For a Word or Excel file, choose its document template.
- **Keyboard.** Tab and Shift-Tab move between controls. Return adds a line in the text editor. Press <span class="doc-chord"><kbd>⌘</kbd> <kbd>↩</kbd></span> to create the file or <kbd>Esc</kbd> to discard the draft.

### Create a text file from the clipboard

Copy a passage of plain text, then choose **New File from Clipboard…** in Finder, the menu bar or the app. FileMint reads the text once and fills in a draft. Review the name and content, then click **Create**. This action takes one nonempty plain-text item. For copied file references, use Finder’s own Paste command.

<div id="save-a-clipboard-image-as-png" aria-hidden="true"></div>

### Save a clipboard image as PNG or JPEG {#clipboard-image}

1. Copy a screenshot or bitmap, then choose **Paste Image as File…** from the sidebar creation menu or Finder’s **New File** menu. Copy the image itself. Copying a file in Finder puts a file reference on the clipboard.
2. Check the preview and pixel dimensions. **PNG** is the default and keeps transparency. Choosing **JPEG** under **Format** fills transparent areas with white and changes the suffix to `.jpg`. Typing a filename ending in `.png`, `.jpg` or `.jpeg` also selects that format.
3. Check the destination and click **Create**. FileMint adds a number if the name is taken. Switching formats keeps the original capture. Cancelling saves nothing. For an upload with a size limit, you can then [export a smaller JPEG](#jpeg-limit).

### Save reusable templates

In **File Creation → Templates & Types**, select a template in the library. Its inspector shows the default filename, editing controls and Finder menu placement. If several templates share a suffix, use **Manage** below the library to choose the default. The filter at the top changes only the list on screen.

<a class="doc-shot" :href="withBase('/images/current/templates-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/templates-en.webp')" width="2080" height="1440" loading="lazy" alt="Project Brief selected in the template library, with a content preview, default filename and Finder menu position in the inspector">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

To make your own project brief template, click **New Template**, enter `md` as the extension and enter a default filename and the headings you reuse. Save and enable the template. Choosing it from Finder creates the file immediately. Choosing it from Quick Search opens a draft for review. To share or back up templates, use **Manage** to export them. Imports open for review first.

### Group, pin and search templates {#template-library}

<a class="doc-shot" :href="withBase('/images/current/library-en.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/library-en.png')" width="1920" height="1360" loading="lazy" alt="Library search and group filters above a pinned Project Brief template">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

1. In **Templates & Types → Edit Template**, type a group name or choose one from **Existing Groups** and save. This works for text and Office templates. Each change applies to the selected template.
2. Search the library by name or extension, such as `.md`. Combine a group with the enabled or disabled filter. Templates sharing an extension appear separately.
3. Select an enabled template and click **Pin**. Drag the handles or use **Manage → Move Up / Move Down** to reorder pins. Pinning leaves the Finder order and defaults unchanged. Disabling or removing a template clears its pin.

### Create a project folder with starter files {#project-folders}

Open **Templates & Types → Project Folders**. The editor opens on first use. Otherwise choose **New Structure**. Enter “Field trip” under **Structure name**, edit the sample rows and use **Add Row** to complete the example.

| Relative path | Starter template |
| --- | --- |
| `Assets` | Folder |
| `Notes/Brief.md` | Markdown |
| `Budget.xlsx` | Excel Workbook |

1. Choose **Save**. Use relative paths and omit trailing slashes on folders. FileMint adds missing parent folders. Enter each file’s full extension and choose a matching enabled template.
2. Name the new folder “Coastal Journal”. Avoid a leading period. Use **Choose Location…** to select a local parent folder. Choose **Preview** to check the destination, complete tree and starter templates before any output is written.
3. After reviewing the preview, choose **Create Project** or press ⌘↩. Starter files use the names you entered. Text uses the final filename and the time of preview. Office files retain their original contents and formatting. If the name is taken, choose another name or location. FileMint never merges or replaces an existing project.

Save up to 64 structures, each with 1–128 items including implied folders, 12 levels and 128 MiB of content. Each name can use up to 255 UTF-8 bytes. Choose an ordinary writable local folder. Avoid links, app bundles and cloud placeholders. If you disable or delete a starter template, edit the structure and select an available template.

You can cancel before the final rename. If another app changes a temporary item, FileMint preserves anything it cannot remove safely. Follow the message and press ⇧⌘. in the selected folder to inspect hidden items before handling them.

### Fill in paths and starter text with project variables {#project-variables}

<p class="doc-tip">Enable separately for each project structure</p>

1. Open **Templates & Types → Project Folders**, edit [the example structure](#project-folders) and turn on **Use project variables**. The root folder name must include <code v-pre>{{project}}</code>. Try <code v-pre>{{client}}-{{project}}</code>.
2. Set the brief’s relative path to <code v-pre>{{year}}/{{project}}-{{date}}.md</code>. Keep the extension literal. You can use the same four variables in starter text. For Word and Excel, only the paths change. Document contents stay intact.
3. Save the structure. Enter Coast as the project and Studio as the client. Select January 1, 2026 in UTC and choose a location. Click **Preview** to see `Studio-Coast/2026/Coast-2026-01-01.md`. Expand a text row to read its opening lines, then click **Create Project**.

<a class="doc-shot" :href="withBase('/images/current/project-folders-en.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/project-folders-en.png')" width="1340" height="1070" loading="lazy" alt="Use project variables selected in the editor, with supported variables below the root name and example rows for Assets and README.md">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

Enter a client whenever the structure or text refers to one. Preview again after editing. Structures with variables turned off use literal paths. Single-file [filename rules](#filename-rules) support only the project, date and year.

### Name files by project and date {#filename-rules}

1. In **Templates & Types**, select a text or Office template and click **Edit Template**. Under **Default File Name**, click **Date**, **Year** or **Project**. You can also type <code v-pre>{{date}}</code>, <code v-pre>{{year}}</code> or <code v-pre>{{project}}</code>. Dates and years use UTC.
2. Try <code v-pre>Brief-{{project}}-{{date}}.md</code> with **Default project** set to “Coast”. For the example date of January 1, 2026, the editor shows **Brief-Coast-2026-01-01.md**.
3. To enter a project each time, leave **Default project** blank. “FileMint” in the preview is just an example. Save the template and choose it in Finder to open a draft. Enter a project, check the name and click **Create**.

<a class="doc-shot" :href="withBase('/images/current/filename-rule-en.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/filename-rule-en.png')" width="1360" height="1138" loading="lazy" alt="Template editor showing variable insertion buttons, the optional default project field and a UTC filename example">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

Braces in older template filenames stay literal until you select **Use variables** in the editor.

Changing the project in a draft leaves the template intact. You can type a full filename instead. Braces in that name stay literal. Click **Use Rule** to switch back. In unedited template content, <code v-pre>{{fileName}}</code> uses the saved filename, including any number added to resolve a conflict.

**Check the default project before sharing.** Exported template packages include the rule and its default project. To share just the rule, copy the template, clear the default project on the copy and export that copy.

### Create a Word or Excel file from Finder’s right-click menu {#create-word-excel-in-finder}

1. Enable **Word Document** or **Excel Workbook** in **Templates & Types**. Both presets are enabled on fresh installations.
2. Right-click a Finder folder background and choose the template under **New File**. You get a blank Word document or an Excel workbook with one blank worksheet. FileMint can create both without Microsoft Office installed.
3. To reuse your own report or budget sheet, choose **Manage → Import Document Template…** below the library and select a `.docx` or `.xlsx`. FileMint stores an independent local copy. New documents start with its content and formatting.

## Find actions, templates and settings with Quick Search

In FileMint, press <span class="doc-chord"><kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>K</kbd></span> or choose **File → Quick Search…**. Type a template name, select it with ↑ or ↓ and press Return to open its creation draft. You can also find creation actions, saved files and folders, and settings pages.

<a class="doc-shot" :href="withBase('/images/current/search-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/search-en.webp')" width="1360" height="1000" loading="lazy" alt="Searching for Project finds the Project Brief template and two saved files">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

⌘1 through ⌘5 switch between All and the four categories. Esc dismisses the panel and keeps the query for this session. Running an action clears it. Results come from items already available in FileMint.

Open Quick Search from the top of the settings sidebar. Search for “filename rules” to find Templates & Types or “scan QR code” to find File & Folder Tools. To [scan a QR code](#scan-qr-code), select images in Finder.

### Open image tools from Quick Search {#image-actions}

Press ⌘⇧K and type `OCR` for **Extract Text…** or `ICNS` for **Generate Icons…**. With the search field empty, press ⌘2 for **Actions** to browse all seven [image tools](#process-images-and-extract-text). These work even when their Finder menu is off.

Press Return to choose local images. Cancelling the picker keeps your query and selection. Searching for `EXIF` finds **Remove Private Metadata…**. Check the selected images carefully because confirming the picker starts making clean copies immediately.

### Enable the global shortcut

To open Quick Search while working in another app, turn on **Enable Global Shortcut** in **General → Quick Search**. It starts off and suggests **Control + Option + K (⌃⌥K)** on first use. Record another combination if you prefer one or if FileMint reports a conflict. The shortcut works while FileMint is running. Press it again when the panel has focus to dismiss it.

If you regularly create the same kind of file in one folder, you can also open a prefilled draft from Shortcuts or Raycast on macOS 13.3 or later. [Set up Shortcuts or a launcher command](https://github.com/FileMintApp/FileMint/blob/main/docs/SHORTCUTS_AND_LAUNCHERS.md).

### Save and find Favorite Locations

Add or drop items in **Extensions → Favorite Locations**, or select an item in Finder and choose **Add to Favorite Locations**. Search by name, path or group. **Locate** opens a folder or selects a file in its parent folder. Choose **Open File** to read the file itself. Finder’s submenu shows up to six pinned and four recently located items. Use **Search All** for the rest.

### Open selected items or the current folder with your apps

Add a local editor or terminal under **Extensions → Open with App** and choose where it appears in Finder. New installations start with an empty list. Right-click selected items or a folder background, then choose the app. Supported terminals also offer a directory opening mode. The choice applies to that opening. To change the default for a file type, enable **Change Default App…** separately in **File & Folder Tools**, then right-click an ordinary file of a known type. Confirming changes the default for files of that type in your macOS account.

## Enable File & Folder Tools when needed

Go to **Extensions → File & Folder Tools**. Enable the master switch, then choose which actions appear and where they sit in the menu. The master switch starts off.

### Batch Rename

1. Enable **Batch Rename**. In one Finder folder on local, writable APFS, select **2–1,000 ordinary files or folders**. Right-click and choose **Batch Rename…**.
2. In **Rules**, combine replacements, prefixes, suffixes, numbering or case changes. If you already have a list, choose **Name List** and paste one name body per line in preview order. Existing extensions and hidden status are protected. Extensionless files stay extensionless.
3. Review original and new names side by side, including each row’s status. Conflicts and invalid names block the batch. Click **Rename N Items** or press ⌘↩ to commit. Return alone edits the focused field.
4. To undo the last successful batch, choose **Undo Last Batch Rename…** from the result window or File menu, review the reverse preview and confirm it. If interrupted, follow the recovery prompt. Some items may already have been renamed. When a conflict blocks recovery, the window keeps the record and offers to export the evidence.

<a class="doc-shot" :href="withBase('/images/current/rename-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/rename-en.webp')" width="1800" height="1279" loading="lazy" alt="Batch Rename previews seven camera filenames numbered Coast-001.jpg through Coast-007.jpg">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

### Remove characters from the start or end of names {#remove-characters}

In Batch Rename, choose **Rules → Add Rule → Remove Characters**. To turn `IMG_0032.jpg` into `0032.jpg`, set **Remove From** to **Start** and **Count** to `4`. Choosing **End** removes characters just before the extension. This rule removes the same number of characters from every name. To remove every occurrence of the exact text `IMG_`, use **Delete Text**.

Each rule removes 1–4,096 characters. A combined emoji counts as one character. Adjust the rules if any name is too short or the final name body is empty. Presets remember the count and the end you chose.

### Reuse Batch Rename presets {#rename-presets}

<p class="doc-tip">Save up to 32 presets on this Mac</p>

Select your photos in Finder and open [Batch Rename](#batch-rename). Choose **Rules → Presets → Numbered Photos**. Change **Unified Body** to **Coast** to preview names like `Coast-001.jpg`. Choose **Save as Preset…** to keep the rules and original-name sort order. Loading a preset checks your new selection for conflicts. Review and confirm before any names change.

After editing, choose **Update Current Preset…** or save a new copy. Deleting a preset leaves the current rules in place. Name lists stay out of presets.

### File Info and checksums

Enable **File Info**, right-click **one ordinary local file** in Finder and choose **File Info…**. The window opens with the name, size, location and dates. To verify a download, keep SHA-256 or pick the publisher’s algorithm, click **Calculate**, then expand **Compare checksum** and paste the expected value.

You can calculate SHA-256, SHA-512, SHA-1 and MD5 in a single pass and copy all results. Choose one algorithm for comparison. Download known cloud placeholders in Finder first. Folders, packages, links, aliases and multiple selections have no File Info command. Recalculate after a file changes. A cancelled or failed read discards the results.

<a class="doc-shot doc-portrait" :href="withBase('/images/current/info-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/info-en.webp')" width="1200" height="1184" loading="lazy" alt="File Info shows Pacific Coast.jpg and its calculated SHA-256, with controls to copy or compare the result">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

### Copy File Contents

Enable **Copy File Contents** and right-click one ordinary local text file to copy the whole document, preserving whitespace and line endings. Supported formats include UTF-8, UTF-16 with a BOM, and a limited RTF subset without tables or attachments. The source file and decoded text are each limited to 8 MiB. Cancellation, a read failure or another copy made during the read preserves your existing or newer clipboard.

### Scan QR codes in images {#scan-qr-code}

<p class="doc-tip">Finder only · Off by default</p>

1. Go to **Extensions → File & Folder Tools**. Turn on the main switch and enable **Scan QR Code**. This command works independently of OCR in Resource Tools.
2. In a folder where FileMint menus appear, select **1–100 downloaded images** in Finder. Right-click and choose **Scan QR Code** to start. If prompted for read access, choose the image or its immediate parent folder.
3. Review the results grouped by image. If an image contains several codes, click **Copy** beside the one you need. Links appear as text and never open automatically. Closing the window stops the scan and clears the results.

<a class="doc-shot doc-portrait" :href="withBase('/images/current/scan-qr-en.png')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/scan-qr-en.png')" width="1020" height="820" loading="lazy" alt="Scan QR Code showing a copyable result, an image with no code and a separate unsupported image warning">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

Use JPEG, PNG, HEIC/HEIF, TIFF, BMP or static GIF images up to 64 MiB each. If the menu is missing, remove folders, aliases, links and other formats from the selection. If no code is found, try a sharper image that shows the entire code.

### Copy paths, terminal arguments or file URLs {#copy-paths}

In **File & Folder Tools**, enable **Copy File / Folder Paths** and choose a **Path Format**. Right-click the selected items in Finder and choose the command. Right-click a folder background to copy the path of the folder itself.

| Path Format | Clipboard text |
| --- | --- |
| Full Path (default) | One path per line with spaces intact, such as `/Users/Shared/Coast Map.pdf`. |
| Terminal Arguments | Each path is quoted separately, with spaces between arguments. Paste after a zsh or bash command. FileMint copies only the arguments and runs no commands. |
| File URL | One URL per line with spaces encoded as `%20`, such as `file:///Users/Shared/Coast%20Map.pdf`. |

This setting applies to the Finder command. FileDraw and File Info continue to copy plain paths.

### Organize selected items

- **Copy File / Folder Names.** Each name includes its extension and appears on a separate line.
- **Move File / Folder.** Start with the source items, then choose **Move Selected Items Here** on the destination folder background. Resolve any name conflicts before retrying the remaining items.
- **AirDrop or Send Alias to Desktop.** AirDrop opens the macOS share interface. A desktop alias points to the original item.
- **Delete Permanently.** By default FileMint asks for confirmation. The action bypasses Trash and cannot be undone. Deleting a symbolic link removes the link itself.

### Toggle hidden files in Finder

After enabling **Toggle Hidden Files**, choose it on a Finder folder background or selection. It sends Finder the same `⌘⇧.` shortcut you would type. On first use, follow the prompt in **Privacy & Security**. The permission is under **Device Control and Data Access** on macOS 27 and later, or **Accessibility** on earlier versions. Quit and reopen FileMint after enabling it, then run the command again.

## Process images and extract text

Choose an action in **Extensions → Resource Tools → Use Tools** or [Quick Search](#image-actions), then pick local images. To work with a Finder selection, enable the Finder menu in Resource Tools and choose the actions you want. This integration starts off.

<a class="doc-shot" :href="withBase('/images/current/resource-en.webp')" target="_blank" rel="noopener noreferrer">
  <img :src="withBase('/images/current/resource-en.webp')" width="1800" height="1315" loading="lazy" alt="Resize Image previews a coastal photo beside the PNG output format, 1920-pixel longest edge and destination">
  <span>View full size <span aria-hidden="true">↗</span></span>
</a>

To convert, compress or resize, review the image, parameters and output location before saving the new file. You can also generate icons or stitch two or more images. After extracting text with OCR, edit the result in the window, then copy it or save it as TXT. The original images are kept.

### Keep each JPEG under a file size limit {#jpeg-limit}

1. Open **Compress Image…** and select **Limit JPEG size**. For a form that accepts up to 500 KB per image, set **Per image (KB)** to `500`. Enter a whole number from 1 to 65,536. One KB equals 1,000 bytes.
2. Set **Minimum quality** from 10% to 100%. To reduce dimensions, enter an optional maximum edge of 1–16,384 pixels. Smaller images stay at their original size. All copies use JPEG with white behind transparent areas.
3. Check the destination and click **Process images**. Review each output size and the total for multiple copies. If an image still exceeds the limit at minimum quality, FileMint skips that output. Raise the limit, lower the minimum quality or reduce the longest edge, then [retry unfinished exports](#retry-exports).

Choose **Original format** to keep the original format and dimensions. This mode has no size limit and the copy may be larger than the original.

### Save image export presets {#image-presets}

Set your options in **Compress Image…**, **Convert Image…** or **Resize Image…**. Click **Save preset…** and enter a name such as “Upload 500 KB”. Next time, choose it under **My presets** in the same tool. Check the settings and destination, then click **Process images**. Each tool stores up to 32 presets and asks before replacing a matching name. Presets keep options only. They exclude images and destinations.

### Export multiple image sizes {#resize-sets}

<p class="doc-tip">Up to five sizes per image</p>

In **Resource Tools**, open **Resize Image…** and select your images. Under **Size sets**, choose **Web** (480, 960, 1920 px) or **Thumbnails** (160, 320, 640 px). You can also enter 1–5 different longest edges as whole numbers from 1 to 16,384 pixels, separated by commas. Click each thumbnail to check its output sizes. Choose the format and destination, then click **Process images**.

If the longest edge of `Coast.jpg` is 800 px, the Web set with PNG selected produces just `Coast-480px.png` and `Coast-800px.png`. FileMint avoids enlargement and combines matching sizes.

### Retry only unfinished exports {#retry-exports}

Compression, conversion and resizing can continue past individual image failures. Keep the results window open, review the failed items and click **Retry failed** or **Retry unfinished**. To change settings first, choose **Adjust before retry**. Completed copies stay in place.

When only some sizes of an image have been exported, FileMint locks the export settings and retries only the missing sizes. Use **Choose folder…** to change the output location.

### Remove private image metadata

Choose downloaded JPEG, PNG, TIFF or supported single-image HEIC files and run **Remove Private Metadata…**. Processing starts immediately when you choose the Finder command or confirm the image picker in the app or Quick Search. After a readback check succeeds, FileMint writes a separate `-clean` copy. It strips location, capture time, camera identifiers, IPTC and XMP metadata. Check for personal information in filenames and visible pixels separately. Re-encoding can also change file size or color.

## Appearance and updates

In **General → Appearance**, choose a light or dark appearance, accent color, language and Finder menu icon style. Colored mode lets you choose symbols and colors for templates and supported actions. System Monochrome follows Finder’s appearance. To check for an update manually, open **About → Check for Updates**. The automatic check switch is in **General**. [See update instructions](./install#later-updates).

## If something is not working

### Recover a draft after a failed save {#creation-recovery}

Keep the panel open while you resolve the issue. Cancelling an authorization prompt preserves the draft. If you change the save location, check the name, text and destination before choosing **Create** again.

| Message | What to do |
| --- | --- |
| Folder unavailable or changed | Reconnect the disk and check whether the folder moved, was renamed or was replaced. Select it again or choose another folder. |
| Saved access could not be restored | Authorize the folder again and review its saved entry in **File Access**. |
| Access restored but writing denied | Check **Sharing & Permissions** in Finder’s Get Info window and review system privacy settings. |
| Volume read-only, full or over quota | Choose a writable disk or free space and retry. |
| Name taken or path too long | Rename the file or shorten the path. If FileMint preserved an earlier file, inspect the recovery location first. |

### Create files on an SMB share {#smb}

Connect to the share in Finder. To use the context menu, add your working folder manually in **Finder & Folders**. On some SMB servers, a new file can appear while it is still being copied. Wait for FileMint to finish before using it.

If you lose the connection or see “The new file could not be verified”, check the destination for an incomplete file before retrying. If the volume cannot complete the operation safely, use a local folder or another disk.

### Other common issues

<details>
<summary>New File is missing from Finder</summary>

In **Finder & Folders**, check the extension status and menu scope, then right-click the folder background. Relaunch Finder if it has not refreshed after a change. [Review the setup steps](#complete-the-first-time-setup).

</details>

<details>
<summary>The menu appears, but saving asks for access</summary>

Menu visibility and read/write access have separate settings. Confirm the requested working folder in the system picker. **File Access** lets you review or remove remembered folder grants.

</details>

<details>
<summary>A tool is missing from the menu</summary>

Check the module switch, action switch and menu placement. Copy File Contents needs one text file. Image tools require a supported image selection.

</details>

When reporting a problem, include your macOS and FileMint versions, the action you chose and the message you saw. Leave out private file contents and full paths. [Open a GitHub issue](https://github.com/FileMintApp/FileMint/issues)
