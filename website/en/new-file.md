---
title: Create a new file from Finder’s right-click menu
description: Add a New File menu to Finder on your Mac. Create TXT, Markdown, Word and Excel files, or save a copied screenshot as PNG or JPEG in the current folder.
pageClass: new-file-page
aside: false
---

<script setup>
import { withBase } from 'vitepress'
import { LATEST_RELEASE_URL } from '../.vitepress/theme/release.mjs'
</script>

<!--@include: ./guide.md#doc-pages-->

# Create a new file from Finder’s right-click menu

Right-click the background of a Finder folder and pick TXT, Markdown, Word or Excel from the **New File** menu. FileMint creates the new file in that folder.

<div class="doc-actions">
  <a class="new-file-download" :href="LATEST_RELEASE_URL">Download for Mac</a>
  <a :href="withBase('/en/install.html')">Installation guide</a>
</div>

<p class="doc-meta">M-series Macs · macOS 13.0 or later · Free for personal and non-commercial use</p>

<figure id="finder-demo" class="new-file-menu">
  <video controls playsinline preload="none" width="1920" height="1080" aria-label="Finder file creation, batch rename, image compression and OCR" aria-describedby="finder-description"
    :poster="withBase('/images/current/finder-poster.webp')">
    <source :src="withBase('/videos/filemint-finder-zh.mp4')" type="video/mp4">
    <a :href="withBase('/videos/filemint-finder-zh.mp4')">MP4</a>
  </video>
  <figcaption id="finder-description">25 seconds · Chinese UI with English captions · Silent. Create a Markdown file, batch rename photos, compress an image and extract text with OCR. The last three sections pair Finder menu screenshots with recordings of a development build. Enable the corresponding actions in File & Folder Tools and Resource Tools.</figcaption>
</figure>

<figure class="new-file-menu">
  <a :href="withBase('/images/finder-create-menu-en.jpg')" target="_blank" rel="noopener noreferrer">
    <img :src="withBase('/images/finder-create-menu-en.jpg')" width="920" height="365" fetchpriority="high" alt="View the full-size New File submenu in Finder’s context menu, showing Text and Markdown options.">
  </a>
  <figcaption>This menu shows Text and Markdown. Choose which formats appear in Templates &amp; Types.</figcaption>
</figure>

## Create your first file

1. Open FileMint and go to **Finder & Folders**. Follow the prompt to enable the Finder extension and check that your working folder is in the menu scope.
2. In Finder, right-click the **folder background** and choose **New File → Markdown (.md)** or another enabled format.
3. If macOS asks for access, confirm the folder in the system picker. The file appears in the folder where you clicked.

To set the name and write the first few lines, choose **New File…** and fill in the draft. Press <span class="doc-chord"><kbd>⌘</kbd> <kbd>↩</kbd></span> to create the file or <kbd>Esc</kbd> to discard the draft.

[Set up Finder](./guide#complete-the-first-time-setup) · [Make a reusable template](./guide#save-reusable-templates)

Working on a NAS? Connect to the share in Finder, then add the menu location manually. [See tips for SMB shares](./guide#smb).

## Save clipboard contents in the current folder

- **Text.** Copy a passage, then right-click in Finder and choose **New File → New File from Clipboard…**. Choose a text format such as `.md`, review the draft and click **Create**.
- **Screenshot.** Copy a screenshot and choose **New File → Paste Image as File…**. PNG keeps transparency by default. JPEG fills transparent areas with white. Review the dimensions, name and location, then click **Create**.

[Save a clipboard image](./guide#clipboard-image) · [Export a JPEG under a size limit](./guide#jpeg-limit)

## Start from a Word or Excel template

Choose **Word Document** or **Excel Workbook** in the New File menu for a blank document or a workbook with one blank worksheet. Both are enabled on a fresh install. FileMint can create these files without Microsoft Office installed.

To reuse your own report or budget sheet, import a `.docx` or `.xlsx` under **Templates & Types → Manage → Import Document Template…**. FileMint stores a copy on your Mac. The next document you create from that template starts with its content and formatting. [See how document templates work](./guide#create-word-excel-in-finder)

## Start a brief or a whole project

For a single brief, set a [filename rule](./guide#filename-rules) on the template. Choose it in Finder to include the project name and UTC date in the filename. If the project name is missing, a draft opens so you can enter it before creating the file.

Need an assets folder and a budget too? In FileMint, save a [project structure](./guide#project-folders) under **Templates & Types → Project Folders**. Enable [project variables](./guide#project-variables), enter the client and project, then review the paths and starter text before creating them together.
