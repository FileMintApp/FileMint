---
title: How FileMint handles your data
description: See when FileMint reads files and the clipboard, which preferences stay on your Mac, and what GitHub receives during an update check.
pageClass: privacy-page
---

<!--@include: ./guide.md#doc-pages-->

# How FileMint handles your data

File creation, templates, image processing and text recognition run on your Mac. FileMint requires no account and includes no advertising or usage analytics. File names, paths and contents are never uploaded to FileMint.

<nav class="doc-jumps" aria-label="Privacy topics">
  <a href="#data-access-you-initiate">Reading files</a>
  <a href="#what-it-does-not-collect">Storage and permissions</a>
  <a href="#when-it-uses-the-network">Network requests</a>
</nav>

## When an action reads your data {#data-access-you-initiate}

| Your action | What FileMint reads |
| --- | --- |
| Paste or create a file from the clipboard | Text is read when you paste or choose the command. New File from Clipboard uses one plain-text item to fill in a draft. Create writes the file. |
| [Paste Image as File](./guide#clipboard-image) | Choosing the command reads the image once. Switching between PNG and JPEG uses the same capture. Only **Create** writes a file. FileMint never monitors the clipboard or keeps a clipboard history. |
| Copy File Contents | FileMint reads one supported text file you select. Source and decoded text are each limited to 8 MiB. Only a complete, validated result reaches the clipboard. Failure or cancellation publishes no partial text. |
| Open File Info | Opening the window reads the selected file’s metadata. Clicking Calculate reads its contents. Checksums stay in that window until you choose to copy or compare them. |
| Open FileDraw or Quick Search | The drawer lists and filters just the authorized folder you open. It refreshes the list when items are added, removed or renamed and stops watching when you leave the folder. Quick Search matches local actions, templates, favorites and settings. Its query and selection stay in memory for the current session. |
| [Scan QR Code](./guide#scan-qr-code) | The Finder command reads only the images you select. Scanning runs locally without camera or screen recording access. FileMint never follows links or runs decoded content. Only **Copy** writes a result to the clipboard. Closing the window clears the results. |
| Use Resource Tools | FileMint reads only the local images you select. Searching for a tool reads no images. Metadata removal starts making and checking a separate copy when you confirm the image picker or choose the Finder command. The original stays intact. Closing the window clears previews and OCR results. |

## What stays on your Mac {#what-it-does-not-collect}

**Templates and preferences.** When you import a Word or Excel template, FileMint copies the chosen document into its private directory. It uses that independent copy for new files. Later edits to the source do not sync. Enabled templates, preferences and the favorite files and folders you add are also stored locally. FileMint never crawls or badges files in the background.

**Sharing templates.** When you export a template package, it contains the selected templates’ text or Office document contents. With [filename rules](./guide#filename-rules), the package also contains each rule and its default project. One-time project entries in drafts stay out of the template. Check the contents and project names before sharing.

**Project folders and template library.** Local settings store relative paths, starter template references, groups, pin order and guide visibility. Template packages include group names. Project structures and pin order stay local. Selecting a project destination grants temporary access for that session. Library queries and the first-file result stay in memory.

**[Project variables](./guide#project-variables).** Structures save naming patterns. Project names, clients and dates entered for one run appear in the preview and output and stay out of preferences. Check paths and document text before sharing your files.

**[FileDraw collection](./guide#drawer-collection).** Adding items keeps references and the access needed to use them without reading their contents or changing the clipboard. Closing the drawer clears the collection. Both [direct dragging](./guide#drawer-drag) and Drag All hand file URLs to the receiving app, which controls what happens next.

**Folder access.** Your chosen folder locations and permission bookmarks are stored locally. Review or remove remembered folder grants in **File Access**. The drawer remembers the last location by default. A saved path alone grants no access.

**[External disk menus](./guide#external-disks).** When enabled, the Finder extension checks mount and device information to decide where to show menus. It doesn’t scan files on those disks. Settings store only the switch. File operations still require permission.

**[Rename presets](./guide#rename-presets).** When you save a preset, FileMint keeps its name, rule text, parameters and sort order on this Mac. Presets exclude selected files, paths, permissions and name lists. Settings and template exports omit presets. Delete them from the Presets menu in Batch Rename.

**[Image export presets](./guide#image-presets).** Compression, conversion and resizing each save preset names and settings on this Mac. Presets exclude images, paths, destinations and access grants. Closing the tool clears the list of unfinished exports.

**[Copying paths](./guide#copy-paths).** Finder’s path format preference stays on your Mac. Terminal Arguments places quoted paths on the clipboard. FileMint runs no commands.

**File operations.** Copying names or paths and batch renaming use information about the selected items without reading file contents. Records for interrupted renames and the most recent undo stay on your Mac. Delete Permanently handles the selected items using your confirmation setting and does not log their paths or contents. **Open with App** hands selected items or the current folder to the local app you choose. That app controls what happens next.

**Keyboard permissions.** The global shortcuts for File Drawer and Quick Search register while FileMint runs. Quick Search requires neither Input Monitoring nor Accessibility access. **Toggle Hidden Files** is a separate action that sends `⌘⇧.` to Finder when you click it. Manage that permission in **Device Control and Data Access** on macOS 27 and later, or **Accessibility** on earlier versions.

## When it uses the network

- **Checking the version.** The main app requests public release information from GitHub. Automatic checks start enabled and run at most once every seven days while FileMint is running. Turn them off in **General** or check manually in **About**.
- **Downloading an update.** Choosing **Update and Restart** requests the update feed and signed installer. GitHub receives ordinary connection information, such as the IP address and a User-Agent that includes the app version. Requests exclude filenames, folder paths, clipboard contents and account credentials. The Finder extension stays offline.
- **Visiting the website.** Pages that display the latest stable version request its metadata from GitHub’s public API. This request does not read local files or include account credentials.
- **Using system services.** AirDrop hands your selection to the macOS share service, where you choose the recipient. Checksums are calculated locally. Download known cloud placeholders in Finder first. Opening other cloud-backed files may cause their provider to retrieve the contents.

[Read the full privacy policy on GitHub](https://github.com/FileMintApp/FileMint/blob/main/PRIVACY.md).
