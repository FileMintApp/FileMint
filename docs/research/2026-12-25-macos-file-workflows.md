# FileMint 竞品更新调研 · 2026 年 12 月 25 日

**建议下一版先做「按大小导出图片」和「收集区排序后直接处理」。** 两项连起来，用户可以从几个目录挑商品图，确定上传顺序，按平台要求导出一组副本，看到哪些图还超限。若只排一项，先做按大小导出。单独从 Finder 进入也能受益。

对照本地 `1636ccb`、[上次调研](2026-12-12-macos-file-workflows.md)和[开发进度](../ROADMAP.md)。批量改名预设、多尺寸导出、跨目录收集和项目变量都已纳入现状。开发版能力与已发布安装包分开看。本次核对厂商日志、Mac App Store 版本记录和公开讨论，重点看 2026 年第四季度，向前追溯关键功能首次出现的版本。未安装实测竞品。下文优先级和工作量是产品判断，未测算使用率、收入或开发工期。

## 12 月有哪些新变化

| 日期 | 产品和已发布变化 | 对 FileMint 的启发 |
| --- | --- | --- |
| 12 月 21 日 | [Picmal 2.4.2](https://picmal.app/changelog) 改进 PDF 整理页，可看大图、用方向键逐页检查，删除后停在相邻页。 | 如果做 PDF 导出，先让人看清要交哪几页。只显示小缩略图很难区分相似表单。 |
| 12 月 16 日 | [A Better Finder Rename 12.37](https://www.publicspace.net/ABetterFinderRename/version.html) 新增 Insta360 照片元数据支持，修复裁剪后用旧 EXIF 尺寸命名的问题。 | 专用相机支持优先级低。若扩展图片命名，用实际导出尺寸，避免文件名与成品不符。 |
| 12 月 12 日 | [PDFTape 2.0](https://pdftape.com/changelog/) 上线本地 OCR、低置信度文字校对、可检索 PDF 导出和 Office 导入。OCR 属于 Pro。 | 识别结果可核对、可交付，值得借鉴。Office 转 PDF 属于另一项工程。 |
| 12 月 11 日 | [Trellis 2.7](https://apps.apple.com/us/app/trellis-file-manager/id6804604775?mt=12) 支持单目录和整个工作区搜索，包含子目录。 | FileDraw 可先筛选**已收集的文件**。递归搜索超出当前按需浏览范围。 |
| 12 月 7 日 | [QSpace 7.1.2](https://qspace.awehunt.com/zh-cn/changelog.html) 支持将 PDF 页面导出为 JPEG、保存标签页组、置顶单项、拖放时按空格进入目录。 | PDF 按页导图有直接同类依据。拖放时快速进入目录也值得小范围试用。 |
| 12 月 6 日 | [Dropover 5.4.1](https://dropoverapp.com/whats-new/5.4.1) 清理时保留置顶架，可设置自带截图的保留天数。 | 用户可能需要区分临时素材与长期资料。FileDraw 现有收集区关闭即清空，长期资料优先复用收藏。 |
| 12 月 3 日 | [右键工坊 2.8.0](https://rm.byteage.com/zh/changelog) 推出菜单方案，可勾选要分享的菜单项，连同图标和文件模板一起导出，导入可撤销。 | 先试内置的写作、设计、开发三种精简菜单。FileMint 已支持[模板包](../../specs/domains/templates.md)，菜单布局和授权要分开。 |

**单独观察测试版。** [QSpace 7.1.2.009 Beta，12 月 21 日](https://qspace.awehunt.com/zh-cn/changelog.html) 允许模板名称引用选中项或剪贴板内容。结合[右键工坊 2.7.1，11 月 3 日](https://rm.byteage.com/zh/changelog) 已上线的按文件名建文件夹，FileMint 可以试「选中 `海报.psd`，新建 `海报-修改意见.md`」。只取用户明确选择的单个文件名，沿用[命名规则与草稿预览](../../specs/domains/creation.md#filename-resolution)。无需读源文件内容或监听剪贴板。

## 最值得投入的三个场景

### 1. 图片符合上传限制，工作量中等

[Compresto 1.30，8 月 31 日](https://compresto.app/changelog) 给 JPEG 增加目标大小，达不到会提示。[PixRinse](https://apps.apple.com/us/app/pixrinse-image-compressor/id6792311032?mt=12) 可以一起指定大小、像素和格式，隔离未达标结果。10 月及 11 月版本又改进了可复用项目和逐图检查，Pro 放宽项目数量限制。这说明同类产品在为重复交付做分档，不能据此推断销量。

FileMint [当前压缩](../../specs/domains/resource-tools.md#actions)保留尺寸，输出可能更大。建议首版增加独立的「按上限导出 JPEG」。用户输入每张最多 500 KB，可选最长边和最低质量。先展示样张和预计体积，写出前逐张检查实际字节。未达标项说明原因，允许用户主动调整。原图、普通压缩默认值和已有输出都保留。

**值得验证的差异点是整批上限。** [Pinch 商店页](https://apps.apple.com/us/app/pinch-smaller-photos-videos/id6820438795?mt=12) 提供保存前估算。[12 月 22 日的用户讨论](https://www.reddit.com/r/macapps/comments/1yr2anw/i_built_pinch_a_pretty_satisfying_mac_app_for/)中，有人希望 20 张照片合计不超过 25 MB，开发者说明当时只支持估算总量。先展示全批实际合计，访谈确认用户经常面对整批限额后，再投入自动分配。文件字节合计也不能保证邮件发送成功。

### 2. 收集完直接处理，排序工作量小，跨目录批处理工作量中等

[Dropover 5.4，11 月 1 日](https://dropoverapp.com/whats-new/5.4.0) 增加架内排序，拖出时保持顺序，也能把多次截图送到同一个架。[右键助手 5.3.0，10 月 10 日](https://apps.apple.com/cn/app/右键助手专业版-mouseboost-pro/id1555844307?mt=12) 增加宫格拼图，可调整每行数量和增删图片。两项合起来适合交付选片样张。

FileDraw 的[目录列表](../../specs/domains/file-drawer.md#sort-order-and-views)已有排序，[临时收集区](../../specs/domains/file-drawer.md#session-collection)目前支持整组拖出和拷贝。先让用户按加入顺序或名称排列，手动调整封面。全部是支持的图片时提供「拼接」和「按大小导出」，让用户选择一次输出目录。混入文件夹、非图片或失效来源时明确指出，不静默漏项。接收应用可能自行重排，FileMint 只能控制交给它的顺序。

后续可参考 [Picmal 1.8.9，9 月 7 日](https://picmal.app/changelog) 的只重试失败项。遇到多尺寸部分成功，按缺失规格重新预览并确认，避免重做整批或生成重复副本。首版不持久化原图路径、缩略图和收集记录。

### 3. PDF 按页导图，再考虑合并跨目录材料，工作量较大

用户可能只需要合同第 2、5 页的图片，或想把几个目录里的照片和证明材料排成一份文件。[QSpace 7.1.2](https://qspace.awehunt.com/zh-cn/changelog.html) 已有逐页导图，[右键助手 5.2.1，7 月 5 日](https://apps.apple.com/cn/app/右键助手专业版-mouseboost-pro/id1555844307?mt=12) 支持图片与 PDF 混合排序合并。[公开讨论](https://www.reddit.com/r/MacOS/comments/1xe1fvk/your_mac_can_convert_files_locally_so_why_are_we/)也有人明确询问多页 PDF 如何转成多张图片。

[访达](https://support.apple.com/zh-cn/guide/mac-help/mchl21ac2368/27/mac/27)已有按选择顺序合并 PDF，[预览](https://support.apple.com/en-gw/guide/preview/prvw1ddb1cdf/mac)可在符合条件的扫描件里嵌入文本。建议先做页码范围、大图核对、按原页码命名的 JPEG 或 PNG 副本。再验证混排和 OCR 校对需求。现有[图片工具](../../specs/domains/resource-tools.md#entry-and-privacy)排除了 PDF，需要单独处理页数、内存上限、受保护文档和取消，不能只增加一个扩展名。

## 另外三项候选

| 候选 | 证据与取舍 |
| --- | --- |
| Windows 文本乱码修复 | [右键工坊 2.7.1](https://rm.byteage.com/zh/changelog) 新增 TXT、SRT、CSV 转 UTF-8。适合中文办公。让用户对照预览选择源编码，另存副本，保留[拷贝文件内容](../../specs/domains/file-tools.md#copy-file-contents)的严格解码。 |
| 逐项打 ZIP | [FalconMenu 1.6，11 月 13 日](https://apps.apple.com/us/app/right-click-menu-falconmenu/id6768915910?mt=12) 支持每项单独打包。[印刷交付案例](https://www.reddit.com/r/MacOS/comments/17uxzda)一次涉及 50 至 130 份作品。[访达多选压缩](https://support.apple.com/en-euro/guide/mac-help/mchlp2528/27/mac/27)默认合成一包。这个案例涉及整目录，先评估目录读取范围与授权，暂缓。 |
| 新建后立即改名 | [超级右键 2.5.1，11 月 14 日](https://apps.apple.com/cn/app/超级右键专业版/id1550403011?mt=12) 增加可选自动改名，右键助手也提供相似行为。FileMint 已有草稿和命名变量，先验证直接创建后改名有多频繁，再评估 Finder 焦点和权限代价。 |

## 怎么判断值不值得继续做

用两轮相同难度、不同内容的样例，先观察现有做法，再试原型。只记录完成时间、返工次数、漏项和是否能独立判断结果，不采集文件内容。

1. 给 20 张大小不同的图片，要求每张不超过 500 KB，含一张在指定质量底线下无法达标的图。观察能否识别例外，调整后只重做例外，再追问上次碰到的是单张还是整批限制。
2. 从三个文件夹各取两张图，含两个同名文件。指定封面并拼接，检查顺序、同名处理、原件是否保留，以及是否还需要中转文件夹。
3. 从一份 12 页样例中导出第 2、5、9 页，对照系统自带工具，核对页码、格式和遗漏。若用户日常只需合并整份文件，降低 PDF 优先级。
