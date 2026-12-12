<p align="center">
  <strong>English</strong> &nbsp; · &nbsp; <a href="README.zh-CN.md" lang="zh-CN">简体中文</a>
</p>

<p align="center"><img src="Resources/IconSource/FileMint-AppIcon-1024.png" width="88" height="88" alt=""></p>
<h1 align="center">FileMint</h1>
<p align="center">
  <strong>Keep a project folder at the edge of your Mac.</strong><br>
  Pull out FileDraw to check a reference while you write.<br>
  Start your next document from a template, right in Finder.
</p>
<p align="center">
  <a href="https://github.com/FileMintApp/FileMint/releases/latest"><strong>Download for Mac</strong></a> &nbsp; · &nbsp;
  <a href="https://filemintapp.github.io/FileMint/en/filedraw-demo.html"><strong>Try FileDraw online</strong></a> &nbsp; · &nbsp;
  <a href="https://filemintapp.github.io/FileMint/en/#file-drawer-demo">Watch the 21-second demo</a>
</p>
<p align="center">
  <sub>M-series Macs &nbsp; · &nbsp; macOS 13.0 or later &nbsp; · &nbsp; Free for non-commercial use</sub>
</p>

<p align="center">
  <a href="https://filemintapp.github.io/FileMint/en/"><img src="website/public/images/current/workspaces-en.jpg" width="960" alt="A Project Brief draft alongside FileDraw, open to the Coastal Journal folder on a Mac desktop"></a><br>
  <sub>Native Mac windows from development builds, shown with sample files and settings.</sub>
</p>

<p align="center">
  <a href="https://filemintapp.github.io/FileMint/en/">Website</a> &nbsp; · &nbsp;
  <a href="#install-filemint">Install</a> &nbsp; · &nbsp;
  <a href="https://filemintapp.github.io/FileMint/en/guide.html">User guide</a> &nbsp; · &nbsp;
  <a href="#filename-rules">Development preview</a> &nbsp; · &nbsp;
  <a href="https://github.com/FileMintApp/FileMint/issues">Feedback</a>
</p>

## Install FileMint

[Download the latest stable DMG](https://github.com/FileMintApp/FileMint/releases/latest), drag **FileMint** into **Applications** and open it. The installer is Developer ID signed and includes a stapled Apple notarization ticket.

For a fresh installation, you can also use the [official FileMint Homebrew tap](https://github.com/FileMintApp/homebrew-tap).

```sh
brew install --cask filemintapp/tap/filemint
```

[Installation guide](https://filemintapp.github.io/FileMint/en/install.html) &nbsp; · &nbsp; [Intel Macs, older releases and download verification](docs/INSTALL.md)

## FileDraw

> **Development preview · Collect across folders.** Press ⇧⌘S on a selection, then add items from other folders. Open a new destination and choose **Copy Here**. Closing the drawer clears references and keeps the originals. [Use the collection](https://filemintapp.github.io/FileMint/en/guide.html#drawer-collection)

**Look something up without losing your place.** Pin the drawer beside your document. Browse a project folder, scan a few photos with Quick Look and copy the path of the one you want.

<p align="center">
  <a href="website/public/images/current/drawer-en.webp"><img src="website/public/images/current/drawer-en.webp" width="30%" alt="Browse Coastal Journal with FileDraw’s locations sidebar and file list"></a>
  &nbsp;
  <a href="website/public/images/current/drawer-search-en.webp"><img src="website/public/images/current/drawer-search-en.webp" width="30%" alt="Filter the open folder by Project to find the brief and checklist"></a>
  &nbsp;
  <a href="website/public/images/current/drawer-actions-en.webp"><img src="website/public/images/current/drawer-actions-en.webp" width="30%" alt="Actions for Project Brief.md include Preview, Rename and Copy Paths"></a>
</p>
<p align="center"><kbd>⌘</kbd> <kbd>F</kbd> Filter this folder &nbsp; · &nbsp; <kbd>Space</kbd> Quick Look &nbsp; · &nbsp; <kbd>⌘</kbd> <kbd>K</kbd> File actions</p>

**On your Mac**, turn on **Extensions → File Drawer**. It starts off. While FileMint is running, press <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>D</kbd> (Control–Option–D) and choose a folder. Grant access if prompted. You can place the drawer at any edge or corner.

**In your browser**, [try the interactive demo](https://filemintapp.github.io/FileMint/en/filedraw-demo.html). Move the drawer, filter a folder or preview a file. The simulation uses sample files and leaves your Mac’s files and clipboard alone.

<p align="center">
  <a href="https://filemintapp.github.io/FileMint/en/#file-drawer-demo"><img src="website/public/images/current/walkthrough-poster.webp" width="540" alt="Play the FileDraw walkthrough showing Quick Look for a release checklist"></a><br>
  <a href="https://filemintapp.github.io/FileMint/en/#file-drawer-demo"><strong>Watch FileDraw in action</strong></a> &nbsp; · &nbsp;
  <a href="website/public/videos/filedraw-walkthrough-en.mp4">MP4</a> &nbsp; · &nbsp;
  <a href="https://filemintapp.github.io/FileMint/en/guide.html#file-drawer">Setup and shortcuts</a>
</p>

In this silent 21-second recording, follow the on-screen keys to open a folder, filter by name, preview a file and see its actions. The drawer closes and reopens at the end.

<details>
<summary>Earlier FileDraw interface · GitHub video</summary>

https://github.com/user-attachments/assets/bd80a10b-bd88-4e44-87bc-08375e12ef22

[Earlier recording (MP4)](website/public/videos/file-drawer-en.mp4)

</details>

## Quick Search

**Find a template and a favorite in one search.** Type `Project` to see the brief template and any matching favorites. Select the template to start a draft, or a saved file to reveal it in Finder.

<p align="center">
  <a href="website/public/images/current/search-en.webp"><img src="website/public/images/current/search-en.webp" width="580" alt="Quick Search results for Project include a template and two saved files"></a>
</p>

Press <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>K</kbd> in FileMint to search creation actions, enabled templates, favorites and settings. To search from other apps while FileMint is running, enable the optional global shortcut in **General → Quick Search**. It starts off. Use the suggested <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>K</kbd> or record your own combination.

[Quick Search guide](https://filemintapp.github.io/FileMint/en/guide.html#find-actions-templates-and-settings-with-quick-search) &nbsp; · &nbsp; [Set up Shortcuts or Raycast on macOS 13.3+](docs/SHORTCUTS_AND_LAUNCHERS.md)

## Start a document right in Finder

[Enable the Finder extension](https://filemintapp.github.io/FileMint/en/guide.html#complete-the-first-time-setup) and choose your working folders in **Finder & Folders**. Right-click a folder’s background and pick **New File → Markdown (.md)**. The file appears there, with a number added by default if the name is taken.

<p align="center">
  <a href="website/public/images/current/templates-en.webp"><img src="website/public/images/current/templates-en.webp" width="55%" alt="Templates &amp; Types with the Project Brief template and its Markdown headings"></a>
  &nbsp;
  <a href="website/public/images/current/create-en.webp"><img src="website/public/images/current/create-en.webp" width="39%" alt="New File panel with the filename, destination and draft content ready to review"></a>
</p>

- **Start with your own layout.** Save reusable headings in **Templates & Types**, or import a Word document or Excel workbook. Each new document is an independent copy. Choose a default per format and share templates as a `.filemint-templates` package.
- **Write a few lines first.** Choose **New File…** in Finder or FileMint to edit the name, folder and text. Press <kbd>⌘</kbd> <kbd>↩</kbd> to create or <kbd>Esc</kbd> to cancel. You can also choose which app opens the new file.
- **Start with the clipboard.** **New File from Clipboard…** opens copied text for editing. **Paste Image as File…** lets you review a screenshot and save it as a PNG.

[Create a file in Finder](https://filemintapp.github.io/FileMint/en/new-file.html) &nbsp; · &nbsp; [Reuse Word and Excel templates](https://filemintapp.github.io/FileMint/en/guide.html#create-word-excel-in-finder)

## Filename rules

> **Development preview** · This feature is not in the stable download yet.

Give a text or Office template a naming pattern. For a project called Coastal Journal, `{{project}}-{{date}}.md` becomes **Coastal Journal-2026-01-01.md** on January 1, 2026 UTC.

<p align="center">
  <a href="website/public/images/current/filename-rule-en.png"><img src="website/public/images/current/filename-rule-en.png" width="560" alt="Template editor with Date, Year and Project insertion controls, a default project and a live filename example"></a>
</p>

Both `{{date}}` and `{{year}}` use UTC. Set a default `{{project}}` or enter one for a single draft. If the project is missing, Finder opens the draft so you can fill it in and confirm. Type a complete filename to override the rule for that file. [Explore filename rules](https://filemintapp.github.io/FileMint/en/guide.html#filename-rules)

## Project folders and templates

> **Development preview** · These four workflows are available in development builds. The stable download does not include them yet.

<p align="center">
  <a href="website/public/images/current/library-en.png"><img src="website/public/images/current/library-en.png" width="54%" alt="Template library with search, a group filter and the pinned Project Brief"></a>
  &nbsp;
  <a href="website/public/images/current/project-folders-en.png"><img src="website/public/images/current/project-folders-en.png" width="40%" alt="Project folder editor with an Assets folder and a Markdown starter file"></a>
</p>

<!-- #region roadmap -->
<div class="roadmap-group">

### Set up a project

- [x] **Project folder templates** — Save a structure in **Templates & Types → Project Folders**. Name the project, review it, then create the `Assets` folder, `Notes/Brief.md` and `Budget.xlsx` together. If the name is taken, the existing project stays intact. Enable project variables to reuse the client, project name and date across paths and starter text.
- [x] **Custom template groups and pinned templates** — Assign a group in the editor. Search by name or extension and pin frequent choices. Pin order is independent of the Finder menu.

</div>
<div class="roadmap-group">

### Create your first file

- [x] **In-app first-file walkthrough** — Check Finder status, authorize a folder and see the result in **General**. Resume later or start a draft directly in FileMint.
- [x] **Recovery guidance for failed creation** — If a folder disappears, saved access fails or a disk fills up, follow the suggested steps or change the destination. Your draft stays in the panel.

</div>
<!-- #endregion roadmap -->

[Project example and limits](https://filemintapp.github.io/FileMint/en/guide.html#project-folders) · [Recover a draft](https://filemintapp.github.io/FileMint/en/guide.html#creation-recovery) · [Implementation and acceptance (Chinese)](docs/ROADMAP.md)

## Organize and verify files

**Give a photo series consistent names.** [Batch Rename](https://filemintapp.github.io/FileMint/en/guide.html#batch-rename) previews old and new names side by side, protects extensions and blocks conflicts. You can undo the last successful batch. Select 2–1,000 files or folders in one folder on a local, writable APFS volume.

> **Development preview · Prepare a batch for delivery**
> Save a client’s naming rules and sort order under **Rules → Presets**. Load them for the next batch and review the new names. In **Resize Image → Size sets**, choose **Web** to export 480, 960 and 1920 px copies in one run. Smaller images stay at their original size, with one copy per distinct longest edge.

**Check a download.** [File Info](https://filemintapp.github.io/FileMint/en/guide.html#file-info-and-checksums) shows metadata first. Choose **Calculate** to get a SHA-256 checksum, then copy it or compare it with the publisher’s value.

<p align="center">
  <a href="website/public/images/current/rename-en.webp"><img src="website/public/images/current/rename-en.webp" width="54%" alt="Batch Rename preview numbering seven coastal photos before committing the changes"></a>
  &nbsp;
  <a href="website/public/images/current/info-en.webp"><img src="website/public/images/current/info-en.webp" width="39%" alt="File Info showing the SHA-256 checksum and controls to copy or compare it"></a>
</p>

| Task | Where to start |
| --- | --- |
| Copy a text file in full | [Copy File Contents](https://filemintapp.github.io/FileMint/en/guide.html#copy-file-contents) reads one local text file. The source and decoded text are each limited to 8 MiB. |
| Open a folder in a terminal | Add your terminal or editor in [Open with App](https://filemintapp.github.io/FileMint/en/guide.html#open-selected-items-or-the-current-folder-with-your-apps). Choose it from a Finder folder’s background menu or pass it a selection. |
| Prepare images for sharing | [Resource Tools](https://filemintapp.github.io/FileMint/en/guide.html#process-images-and-extract-text) can convert, compress, resize or stitch images, generate icons, extract text with OCR and remove private metadata. Originals stay intact. |

Batch Rename, File Info and Copy File Contents are off by default. Enable them in **Extensions → File & Folder Tools**. You can use image tools directly in FileMint or turn on their Finder menu separately.

## Privacy

FileMint needs no account and collects no analytics. File creation, imported Office templates, checksums and image processing stay on your Mac. FileDraw reads folders as you open them. FileMint reads the clipboard only when you request a paste or clipboard action. Review saved folder permissions in **File Access**.

The Finder extension runs offline. By default, the running app checks GitHub for release information at most once every seven days. Turn automatic checks off in **General** if you prefer. You decide when to download an update. [Privacy policy](PRIVACY.md)

## Source, license and credits

Copyright **XiaoDaiGua-Ray**. Developed by **XiaoDaiGua-Ray and GPT-Astra**. Thanks to [阿逼 (@bibinocode)](https://github.com/bibinocode) for helping with Developer ID signing and the Apple notarization submission.

Personal, educational, research and other non-commercial use is free. Non-commercial forks, modifications and redistribution must retain the license and copyright notices. Business use, paid distribution and commercial derivatives require prior written authorization or a separate paid license. [Non-Commercial Source License](LICENSE) · [Commercial licensing](docs/COMMERCIAL_LICENSE.md)

[Development](docs/DEVELOPMENT.md) · [Product specification](specs/SPEC.md) · [Acceptance records](docs/ACCEPTANCE.md) · [Website source](website/)

<details>
<summary>Support FileMint with an optional donation</summary>

Donations support development. Every feature is available for non-commercial use regardless of donation. Commercial licensing is handled separately.

<p align="center"><img src="ReceivePayment/wx.JPG" width="190" alt="WeChat Pay donation QR code"> &nbsp; <img src="ReceivePayment/ali.JPG" width="190" alt="Alipay donation QR code"></p>

</details>
