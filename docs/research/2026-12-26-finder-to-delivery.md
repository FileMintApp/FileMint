# 从挑选素材到交付文件，FileMint 1.1 功能取舍

2026 年 12 月 26 日。以主仓 `5bd0616` 为功能基线，核对厂商说明、商店和系统帮助。以下是产品判断，未安装竞品做性能对比，也没有用户规模、付费转化或节省时间的数据。实现和验证见[本版记录](../tasks/release-1.1.0.md)。

## 选择标准

优先处理用户需要切换窗口、手工改字符串或创建中间文件的步骤。一个能力要能从现有入口发现，有清楚的作用对象，出错后能检查和重做。新增后台观察、全盘索引、网络上传或隐式写入的方案不进入本版。

沿用[上一轮调研](2026-12-25-macos-file-workflows.md)的图片交付场景。主仓已经有 JPEG 体积上限、个人预设和只重试未完成项，这三项会随本版首次发布。继续投入的收益在于找到文件、确定顺序和调起工具。

## 六个具体选择

| 优先级与任务 | 外部证据 | FileMint 现有缺口与实现 |
| --- | --- | --- |
| 高 · 从下载目录挑出交付件 | [Finder](https://support.apple.com/en-eg/guide/mac-help/mh15155/mac) 允许用 kind 限定种类。[ForkLift](https://binarynights.com/manual) 将查找和目录内过滤放在文件操作旁边。 | 以前查 `pdf` 会命中 `brief.pdf.bak`。现在 FileDraw 用当前目录的快照，把名称关键词和完整末级扩展名结合。菜单给出常见扩展名，保留键盘输入。 |
| 高 · 把三处素材按顺序交出去 | [Dropover 5.4](https://dropoverapp.com/whats-new/5.4.0) 在暂存区排序，拖出时遵循所选顺序。[Alfred File Buffer](https://www.alfredapp.com/help/features/file-search/) 支持收集后一起操作。 | 原来只能按加入顺序拖出。临时收集区现在可以改按名称或类型排序，恢复加入顺序，显示、拖出和拷贝共用同一顺序。接收 App 可自行重排。 |
| 高 · 从键盘开始压缩和 OCR | [Raycast 的 Zipic 扩展](https://www.raycast.com/okooo5km/zipic) 把压缩、参数和预设做成命令。[Alfred Universal Actions](https://www.alfredapp.com/help/features/universal-actions/) 根据所选内容提供操作。 | 搜 OCR 以前要先去资源工具设置页。现在快捷搜索能直达七项工具。选图仍由系统面板明确完成，无需推断 Finder 选区或获取辅助功能权限。空白的「全部」保留原来的常用位置。 |
| 高 · 将截图存成可提交的格式 | [Supercharge](https://sindresorhus.com/guides/save-clipboard-image-as-file-mac) 和 [Plop](https://www.lingway.io/products/plop) 都提供 PNG、JPEG 选择。 | 原有草稿固定 PNG。保留透明 PNG 默认值，在同一位置选 JPEG 时预览白底、同步后缀。确认创建时从最初抓取的图片编码。无需接管系统粘贴快捷键。 |
| 中 · 去掉长度相同、内容各异的编号 | [Transnomino](https://www.transnomino.com/index.html) 可从两端裁剪并串联规则。[Renamer](https://renamer.com/mac) 支持按字符范围移除和预览。 | 原有文字替换要求各文件的旧前缀相同。为规则列表增加「移除字符」，按用户看到的字符处理，不拆开组合文字和表情。复用预设、整批冲突检查和撤销。 |
| 中 · 把路径粘贴到终端或文档 | [PathX](https://stelixxlabs.com/apps/pathx) 支持空白处、多选、带引号路径和文件 URL。[Slashgrab](https://slashgrab.app/) 可设置一次，之后直接拷贝。 | 原有菜单只写原始路径。新增的是设置里的格式选项。保留同一个 Finder 菜单和原默认值，终端模式逐项引用，文件 URL 逐行编码。FileMint 只输出文字。 |

## 使用样例和判定标准

1. 在 FileDraw 搜 `报告 ext:pdf`。目录里同时有 `报告.pdf`、`报告.pdf.bak` 和名为 `旧报告.pdf` 的文件夹时，只匹配第一个文件。移除类型条件应保留「报告」。
2. 从三个目录依次收集 `B-10.png`、`A-1.jpg`、`B-2.png`。按名称时先交出 A，再是 B-2、B-10。切回添加顺序应恢复原序。任一原件被替换时，整组拖出应停止。
3. 给一组文件去掉开头四个字符，例如 `012-海岸.jpg` 和 `315-灯塔.jpg`。先看预览。若另有 `x.jpg`，修正规则或选择范围后才能执行。保存预设后，下一批仍要预览。
4. 快捷搜索输入 `OCR`，取消选图后直接按回车重试。剪贴板图片切换 JPEG 再切回 PNG，透明区域应恢复。遇到「每张 500 KB」要求时，从压缩工具设置上限，逐项检查实际字节和失败理由。

## 后续投入顺序

| 顺序 | 候选 | 何时继续 |
| --- | --- | --- |
| 1 | 收集区直接拼图或批量导出 | 先用三目录、重名项、授权撤销和中途关闭验证。只有在整个处理期间能逐项重验原件及其父目录、重新选择输出目录、明确报告漏项后才开放。当前仍可将整组拷贝到独立目录再处理。 |
| 2 | 从选中文件名新建配套文件 | [超级右键](https://apps.apple.com/us/app/irightmouse/id1497428978?mt=12) 支持按文件名建目录。先验证是否经常需要把设计稿名带入反馈单。已有模板和项目变量可复用。 |
| 3 | PDF 按页导图 | [Finder 已能合并 PDF](https://support.apple.com/en-hk/guide/mac-help/mchl21ac2368/mac)。优先访谈需要提取指定页的用户，再独立设计页数、受保护文档和内存限制。 |

暂缓复制完整文件管理器、目录监控、自动上传和通用脚本系统。[Menuist](https://wangchujiang.com/rightmenu-master/) 等右键工具已有很多菜单操作。FileMint 保持入口精简，让更多选择出现在当前操作需要它们的地方。
