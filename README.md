<p align="center"><img src="Resources/IconSource/FileMint-AppIcon-1024.png" width="80" height="80" alt=""></p>
<h1 align="center">FileMint</h1>
<p align="center"><strong>Open a folder at the edge of your Mac with FileDraw.</strong><br>While writing a brief, find a reference photo, preview it and copy its path.<br>Back in Finder, start the next brief from a template in the project folder.</p>
<p align="center"><a href="https://github.com/FileMintApp/FileMint/releases/latest"><strong>Download the DMG</strong></a> · <a href="https://filemintapp.github.io/FileMint/en/#file-drawer-demo">Watch FileDraw (21 sec)</a> · <a href="https://filemintapp.github.io/FileMint/en/">Website</a> · <a href="README.zh-CN.md" lang="zh-CN">简体中文</a></p>
<p align="center"><sub>M-series Macs · macOS 13.0+ · Free for personal and non-commercial use</sub></p>

<p align="center"><a href="https://filemintapp.github.io/FileMint/en/#file-drawer-demo"><img src="website/public/images/current/workspaces-en.jpg" width="960" alt="Play the FileDraw demo. A Project Brief draft and the Coastal Journal folder sit side by side on the Mac desktop."></a><br><sub>Watch the FileDraw demo ↗ · Screenshots show the native app built from the current source tree.</sub></p>

## FileDraw

Turn on **Extensions → File Drawer** in FileMint. With the app running, press **Control–Option–D (⌃⌥D)** to bring up the drawer. Choose a folder from the sidebar and grant access if prompted. Pin the drawer to leave it open when you switch apps.

The 21-second recording follows a file from the screen edge to Quick Look. The drawer opens, enters a folder and filters by name with **⌘F**. **Space** previews the file and **⌘K** brings up its actions. The drawer closes and reopens at the end.

[Watch the current interface](https://filemintapp.github.io/FileMint/en/#file-drawer-demo) · [Download the MP4](website/public/videos/filedraw-walkthrough-en.mp4) · [Drawer setup and shortcuts](https://filemintapp.github.io/FileMint/en/guide.html#file-drawer)

<details>
<summary>Play the earlier interface walkthrough here on GitHub</summary>

https://github.com/user-attachments/assets/bd80a10b-bd88-4e44-87bc-08375e12ef22

[Original MP4](website/public/videos/file-drawer-en.mp4)

</details>

## Install FileMint

1. [Get the latest stable DMG](https://github.com/FileMintApp/FileMint/releases/latest), drag FileMint into **Applications** and open it. Current installers are Developer ID signed, Apple notarized and stapled.
2. To try a draft immediately, choose **New File…** in FileMint. For the right-click menu, enable the FileMint Finder extension in System Settings, then use **Finder & Folders** to set where the menu appears. FileDraw is a separate opt-in feature.

For a fresh installation with Homebrew, use the [official FileMint tap](https://github.com/FileMintApp/homebrew-tap).

```sh
brew install --cask filemintapp/tap/filemint
```

[First-time Finder setup](https://filemintapp.github.io/FileMint/en/guide.html#complete-the-first-time-setup) · [Intel Macs, older installers and download verification](docs/INSTALL.md)

## Start a file in the folder where it belongs

In a configured Finder folder, right-click an empty area and choose **New File → Markdown (.md)**. The file appears in that folder. Choose **New File…** when you want to name it, change its destination or write the first lines before saving.

<p align="center"><img src="website/public/images/current/templates-en.webp" width="860" alt="Templates &amp; Types with Project Brief selected and its Markdown content visible in the preview"></p>

**Keep the parts you reuse.** In **Templates & Types**, save the headings and checklist for a project brief as a Markdown template. For a formatted report or budget, import an existing Word document or Excel workbook. Each new document is an independent copy. You can pick a default for each format, share templates in a `.filemint-templates` package and choose the app that opens a newly created file.

<details>
<summary>Inside the New File panel</summary>

<p align="center"><img src="website/public/images/current/create-en.webp" width="500" alt="New File panel with Project Brief.md, the Coastal Journal destination and a Markdown preview of the field notes"></p>

Press **⌘↩** to create or **Esc** to cancel. For copied text, choose **New File from Clipboard** to edit a draft. For a copied image, choose **Paste Image as File** to preview it and save a PNG.

</details>

## Work with the files you already have

| When you need to… | In FileMint |
| --- | --- |
| Find a template or return to a project | Quick Search finds creation actions, enabled templates, saved favorites and settings. Open it in FileMint with **⌘⇧K**, or enable its global shortcut in **General** to use it from another app. |
| Hand off a folder to an editor or terminal | Add the application in **Open with App**. Its Finder menu entry opens the selected items or the current folder. |
| Number a set of photos | **Batch Rename** previews old and new names side by side, flags conflicts and lets you undo the last completed batch. It supports 2–1,000 items in one folder on local, writable APFS. |
| Check a download or copy a text file’s contents | Open **File Info** to calculate and compare a SHA-256 checksum. For code or plain text, **Copy File Contents** copies the full text. The source file and decoded text are each limited to 8 MiB. |
| Prepare an image to share | Convert, compress, resize or stitch images, make icons, extract text with OCR or remove private metadata. Image tools run locally and preserve the original. |

[File and image workflows](https://filemintapp.github.io/FileMint/en/guide.html) · [Prefilled drafts with Shortcuts and Raycast on macOS 13.3+](docs/SHORTCUTS_AND_LAUNCHERS.md)

## Privacy

FileMint works without an account or analytics. File creation, imported document templates, checksums and image processing stay on your Mac. FileDraw reads a folder when you open it. Clipboard text and images are read only when you choose a paste or clipboard action. Manage saved folder grants in **File Access**.

The Finder extension stays offline. While the app is running, automatic update checks contact GitHub at most once a week. You can turn that check off in **General** and choose when to download an update. [Privacy policy](PRIVACY.md)

## On the roadmap

These checklists cover planned work.

<!-- #region roadmap -->
<div class="roadmap-group">

### Templates and naming

- [ ] **Filename rules** — Build names from dates, project names and other fields, with a preview of the result.

</div>
<div class="roadmap-group">

### Folders and tool integrations

- [ ] **Project folder templates** — Create a familiar folder structure and starter files in one action.
- [ ] **Shortcuts and Raycast setup** — Verify that first-time users can set up and repeat the draft workflows available since 0.8.2.

</div>
<div class="roadmap-group">

### Finding templates and everyday use

- [ ] **Template groups and favorites** — Group templates by purpose, pin favorites and find them through search.
- [ ] **First-file walkthrough** — Follow clear steps from enabling the extension and authorizing a folder to creating your first file.
- [ ] **Troubleshooting and compatibility notes** — Get specific help when menus or creation fail, with verified external-drive notes.

</div>
<div class="roadmap-group">

### Installation and distribution

- [ ] **Homebrew upgrade and migration** — Verify upgrade, migration from a manual installation and removal on an isolated Mac.

</div>
<!-- #endregion roadmap -->

[Implementation roadmap (Chinese)](docs/ROADMAP.md) · [Report a problem or propose a feature](https://github.com/FileMintApp/FileMint/issues)

## Source, license and credits

Copyright **XiaoDaiGua-Ray**. Developed by **XiaoDaiGua-Ray and GPT-Astra**. Thanks to [阿逼 (@bibinocode)](https://github.com/bibinocode) for helping with Developer ID signing and the Apple notarization submission.

Personal, educational, research and other non-commercial use is free. Non-commercial forks, modifications and redistribution must retain the license and copyright notices. Business use, paid distribution and commercial derivatives require prior written authorization or a separate paid license. [Non-Commercial Source License](LICENSE) · [Commercial licensing](docs/COMMERCIAL_LICENSE.md)

[Development](docs/DEVELOPMENT.md) · [Product specification](specs/SPEC.md) · [Acceptance records](docs/ACCEPTANCE.md) · [Website source](website/)

<details>
<summary>Support FileMint with an optional donation</summary>

Donations support development. Every feature is available for non-commercial use regardless of donation. Commercial licensing is handled separately.

<p align="center"><img src="ReceivePayment/wx.JPG" width="190" alt="WeChat Pay donation QR code"> &nbsp; <img src="ReceivePayment/ali.JPG" width="190" alt="Alipay donation QR code"></p>

</details>
