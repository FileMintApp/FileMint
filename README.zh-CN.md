<p align="center"><img src="Resources/IconSource/FileMint-AppIcon-1024.png" width="80" height="80" alt=""></p>
<h1 align="center">FileMint</h1>
<p align="center"><strong>用 FileDraw，把常用文件夹放在 Mac 屏幕边缘。</strong><br>写项目简报时，从抽屉里找出参考照片，按空格预览，再拷贝路径。<br>回到 Finder，在项目文件夹里右键选个模板，就能开始写下一份。</p>
<p align="center"><a href="https://github.com/FileMintApp/FileMint/releases/latest"><strong>下载 DMG</strong></a> · <a href="https://filemintapp.github.io/FileMint/#file-drawer-demo">观看 21 秒演示</a> · <a href="https://filemintapp.github.io/FileMint/">官网</a> · <a href="README.md" lang="en">English</a></p>
<p align="center"><sub>M 系列 Mac · macOS 13.0 及以上 · 个人及非商业使用免费</sub></p>

<p align="center"><a href="https://filemintapp.github.io/FileMint/#file-drawer-demo"><img src="website/public/images/current/workspaces-zh.jpg" width="960" alt="播放 FileDraw 演示。海岸桌面上并排显示项目简报的创建草稿和浏览「海岸手记」文件夹的抽屉。"></a><br><sub>点图观看 FileDraw 演示 ↗ · 本页截图取自当前源码构建的原生应用。</sub></p>

## FileDraw

在 FileMint 的「扩展功能 → 文件抽屉」中开启抽屉。保持 FileMint 运行，按 **Control + Option + D（⌃⌥D）** 唤出抽屉，从侧栏进入需要的文件夹，首次访问时按提示授权。想一边写文档一边对照资料，可以固定抽屉，切换 App 时它会留在原处。

这段 21 秒的英文界面录屏从打开抽屉开始。进入文件夹，按 **⌘F** 用文件名筛选，按**空格**快速查看，再用 **⌘K** 打开选中项的操作。最后是抽屉收起，再从屏幕边缘展开。

[观看新版界面演示](https://filemintapp.github.io/FileMint/#file-drawer-demo) · [下载 MP4](website/public/videos/filedraw-walkthrough-en.mp4) · [抽屉设置与快捷键](https://filemintapp.github.io/FileMint/guide.html#file-drawer)

<details>
<summary>在 GitHub 内播放旧版界面演示</summary>

https://github.com/user-attachments/assets/bd80a10b-bd88-4e44-87bc-08375e12ef22

[旧版录屏 MP4](website/public/videos/file-drawer-en.mp4)

</details>

## 安装 FileMint

1. [下载最新正式版 DMG](https://github.com/FileMintApp/FileMint/releases/latest)，将 FileMint 拖入「应用程序」后打开。当前安装包已使用 Developer ID 签名，通过 Apple 公证，并附有公证票据。
2. 打开 FileMint 后，点「新建文件…」即可试写一份草稿。要使用右键菜单，请在系统设置中启用 FileMint 的 Finder 扩展，再到「Finder 与文件夹」选择菜单显示范围。文件抽屉可单独开启，默认关闭。

首次安装也可以使用 [FileMint 官方 Homebrew tap](https://github.com/FileMintApp/homebrew-tap)。

```sh
brew install --cask filemintapp/tap/filemint
```

[Finder 首次设置](https://filemintapp.github.io/FileMint/guide.html#先完成首次设置) · [Intel Mac、旧版安装包及下载校验](docs/INSTALL.md)

## 在项目文件夹里写下第一行

在已配置的 Finder 文件夹空白处右键，选择「新建文件 → Markdown (.md)」，新文件就会出现在这里。要先命名、更换保存位置或写上几行内容，可以从同一菜单选择「新建文件…」。

<p align="center"><img src="website/public/images/current/templates-zh.webp" width="860" alt="模板与类型页面选中了「项目简报」，右侧预览显示 Markdown 格式的采风计划和清单"></p>

**把每次都要写的部分存成模板。** 在「模板与类型」里把项目简报的小标题、待办清单存成 Markdown 模板。要沿用周报的排版或预算表的格式，也可以导入现成的 Word 文档或 Excel 工作簿。下次新建时会得到独立副本。每种格式都能设默认模板，可以用 `.filemint-templates` 分享，也能指定创建后用哪个 App 打开。

<details>
<summary>查看「新建文件」面板</summary>

<p align="center"><img src="website/public/images/current/create-zh.webp" width="500" alt="「新建文件」面板已填好「项目简报.md」和目标文件夹，下方显示采风计划的 Markdown 内容"></p>

按 **⌘↩** 创建，按 **Esc** 取消。拷贝过一段文字时，选择「从剪贴板新建…」即可继续编辑；拷贝的是截图时，选择「图片粘贴为文件…」可先预览，再保存为 PNG。

</details>

## 处理手头的文件

| 想做什么 | 在 FileMint 中怎么做 |
| --- | --- |
| 找到模板或常用项目 | 在应用内按 **⌘⇧K** 呼出「快捷搜索」，可以找新建操作、已启用模板、收藏的文件与文件夹，以及设置页。在「通用」开启全局快捷键后，其他 App 中也能唤出。 |
| 用编辑器或终端打开目录 | 在「使用 App 打开」里添加应用，以后就能从 Finder 菜单把选中的项目或当前文件夹交给它。 |
| 给一批照片统一编号 | 用「批量重命名」逐行对照原名与新名，处理冲突后再执行，也可撤销最近一次成功操作。支持本地可写 APFS 上同一文件夹里的 2–1,000 个项目。 |
| 校验下载，或拷贝文本内容 | 在「文件信息」中计算 SHA-256，再与发布方提供的值比对。遇到代码或纯文本，可用「拷贝文件内容」读取全文。源文件和解码后的文本各限 8 MiB。 |
| 把图片处理好再分享 | 转换格式、压缩、缩放、拼接、生成图标、用 OCR 提取文字，或移除隐私元数据。图片在本机处理，保留原图。 |

[文件与图片操作指南](https://filemintapp.github.io/FileMint/guide.html) · [macOS 13.3 及以上使用快捷指令和 Raycast 打开草稿](docs/SHORTCUTS_AND_LAUNCHERS.zh-CN.md)

## 隐私

FileMint 无需账户，不收集使用统计。文件创建、文档模板存储、校验值计算和图片处理都在 Mac 上完成。抽屉只浏览你打开的文件夹，选择粘贴或从剪贴板新建时才会读取其中的内容。已保存的目录授权可在「文件访问」中管理。

Finder 扩展离线运行。主应用运行期间，自动检查最多每七天向 GitHub 查询一次更新。你可以在「通用」关闭自动检查，并自行决定何时下载。[隐私政策](PRIVACY.md)

## 接下来的计划

以下是尚待完成的工作。

<!-- #region roadmap -->
<div class="roadmap-group">

### 模板与命名

- [ ] **文件名规则** — 用日期、项目名称等生成文件名，并预览最终结果。

</div>
<div class="roadmap-group">

### 目录与工具联动

- [ ] **项目目录模板** — 一次创建常用的文件夹结构和起始文件。
- [ ] **快捷指令与 Raycast 接入验收** — 验证首次使用者可以配置并重复使用 0.8.2 起提供的草稿工作流。

</div>
<div class="roadmap-group">

### 查找与日常体验

- [ ] **模板分组与常用项** — 为场景模板分组、固定常用项，并通过搜索快速找到它们。
- [ ] **首次创建引导** — 从启用扩展、授权文件夹到创建第一个文件，都有清楚的下一步。
- [ ] **故障指引与兼容性说明** — 菜单未出现或无法创建时给出具体建议，持续补充外置磁盘的验证结果。

</div>
<div class="roadmap-group">

### 安装与分发

- [ ] **Homebrew 升级与迁移** — 在隔离 Mac 上验证升级、从手动安装迁移及卸载。

</div>
<!-- #endregion roadmap -->

[实施路线](docs/ROADMAP.md) · [反馈问题或提出需求](https://github.com/FileMintApp/FileMint/issues)

## 源码、许可与致谢

**XiaoDaiGua-Ray** 持有版权，**XiaoDaiGua-Ray 和 GPT-Astra** 共同开发。感谢[阿逼（@bibinocode）](https://github.com/bibinocode)协助完成 Developer ID 签名与 Apple 公证提交。

个人、教育、研究等非商业使用免费。非商业 fork、修改和再分发须保留许可及版权声明。企业商业使用、收费分发和商业二次开发须事先取得书面授权或单独购买商业许可。[非商业源码许可](LICENSE) · [商业授权说明](docs/COMMERCIAL_LICENSE.md)

[开发说明](docs/DEVELOPMENT.md) · [产品规范](specs/SPEC.md) · [验收记录](docs/ACCEPTANCE.md) · [官网源码](website/)

<details>
<summary>请我喝杯咖啡</summary>

欢迎随缘打赏，支持后续开发。所有功能均可免费用于非商业场景。商业授权需单独办理。

<p align="center"><img src="ReceivePayment/wx.JPG" width="190" alt="微信收款码"> &nbsp; <img src="ReceivePayment/ali.JPG" width="190" alt="支付宝收款码"></p>

</details>
