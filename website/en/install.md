---
title: Install FileMint
description: Install FileMint on an M-series Mac using a DMG or Homebrew, set up the Finder menu and folder access, and manage future updates.
pageClass: install-page
---

<!--@include: ./guide.md#doc-pages-->

# Install FileMint

The stable release runs on **M-series Macs with macOS 13.0 or later**. For your first install, download the DMG or use Homebrew.

<div class="doc-actions">
  <LatestRelease lang="en" />
  <a href="#install-with-homebrew">Use Homebrew</a>
  <a href="#later-updates">Update an existing install</a>
</div>

[Shortcuts and launcher integrations](https://github.com/FileMintApp/FileMint/blob/main/docs/SHORTCUTS_AND_LAUNCHERS.md) require macOS 13.3 or later. On an Intel Mac, see [older release requirements](#later-updates).

## First install

### Download the installer

1. Get the latest stable DMG from [GitHub Releases](https://github.com/FileMintApp/FileMint/releases/latest). Stable installers are Developer ID signed and include a stapled Apple notarization ticket.
2. Open the DMG, drag **FileMint** into **Applications**, then eject the installer volume.
3. Open FileMint from Applications. You can choose **New File…** in the sidebar right away.

### Install with Homebrew

For a fresh installation, use the command below. If you previously installed the DMG, continue using the in-app updater. [Official FileMint Homebrew tap](https://github.com/FileMintApp/homebrew-tap).

```sh
brew install --cask filemintapp/tap/filemint
```

### Start using Finder

Both installation methods require you to enable the Finder extension.

1. In FileMint, open **Finder & Folders** to enable the extension and choose where its menu appears.
2. Open a working folder in Finder, right-click its background and choose **New File**. If the first write needs permission, confirm the requested folder in the macOS picker.

[Follow the setup steps](./guide#complete-the-first-time-setup) · [See the Finder menu](./new-file)

You can try document templates and clipboard actions directly in the app. Importing a Word or Excel document stores an independent copy on your Mac. After copying a screenshot, choose **Paste Image as File…** to read it. Choose PNG or JPEG, review the preview and click **Create**. [See files and templates](./guide#create-a-file-where-you-are).

## Later updates

Open **About → Check for Updates**. When a release is available, finish any open creation or editing work, then choose **Update and Restart**. macOS may ask for administrator approval during installation.

Automatic checks are enabled by default in **General**. While FileMint is running, it requests version information at most once every seven days. The installer downloads only when you choose to update. You can turn off automatic checks and continue checking manually.

**Older versions and Intel Macs.** If you are upgrading from 0.5.7 or 0.5.8, manually install 0.5.9 or later once. Intel support ended after 0.5.10, and older releases retain their original system requirements. [See legacy update paths and DMG checksum instructions](https://github.com/FileMintApp/FileMint/blob/main/docs/INSTALL.md).
