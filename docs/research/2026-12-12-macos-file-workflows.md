# FileMint 竞品调研与功能取舍

调研日期为 2026 年 12 月 12 日。对照 FileMint 开发版 `b18a84e`。选取 16 款 macOS 应用，另以 Finder 为系统基线。依据厂商网站、帮助文档、美区 Mac App Store 及用户公开讨论，未购买或实测竞品。金额均为页面所示美元，优惠、税费、地区和渠道会影响价格。

> 后续进展见[收集区和项目变量的开发记录](../tasks/2026-12-12-collection-and-projects.md)。下文优先级保留调研时的判断。

## 建议主打「在 Finder 把一批文件准备好」

做内容、设计或电商的人，交付一组素材通常会重复两件事。第一件是按客户要求整理文件名，第二件是为不同版位准备图片。FileMint 已经有改名预览、冲突阻止、最近一次撤销、图片缩放和安全写出。优先把它们变成两项可以在一次演示中看懂的能力。

| 首批能力 | 一次实际操作 | 相对开发版基线少了什么 |
| --- | --- | --- |
| [批量重命名预设](../../specs/domains/file-tools.md#reusable-rename-presets) | 第一次保存「产品图交付」，按原名自然升序，把名称主体统一为 `Coast`，三位编号从 1 开始，分隔符用 `-`。下次载入，确认 `Coast-001.JPG` 等新名后再执行。 | 每批重新选择规则、输入参数、约定排序。换一批文件仍会检查冲突。 |
| [多尺寸图片导出](../../specs/domains/resource-tools.md#actions) | 选 10 张长边至少 1920 px 的合规原图，选网页尺寸组和 JPEG，开始一次。成功时得到 30 份带尺寸的副本，原图不动。 | 同格式、质量和位置下，原来三种尺寸需分别运行三次。小图不放大，合并相同结果。 |

这是两次独立、可核对的操作。若要保留原件名称，先导出到独立目录，再对需要的副本改名。在本轮离线测试中，10 张 1920 × 960 的合成 PNG 实际生成了 30 份 JPEG，已逐份解码核对像素和文件名，10 份原图字节全部保持一致。未测算实际用户节省的时间、用户规模、销量或付费转化。

## 市场对照

**分档**表示厂商明确写出免费限制、版本差异或单独销售的扩展。**整包**只证明应用收费，表中特色不一定是独家付费项。**免费**用于检查同一需求的替代成本。这三类证据都不能直接证明某一功能带来的收入。

本组样本中，6 款有明确分档，7 款按整包价格对照，3 款作为免费基线。6 种分档里，New File Menu 限制模板数量，Dropover 区分等待时间，Squash 区分导出量与后台监视，MagicMenu 销售扩展集合。QSpace 和 Retrobatch 则能直接对应到高级改名和多尺寸处理。这两项最适合拿来检验 FileMint 的增量价值。

[macOS Finder](https://support.apple.com/en-gb/guide/mac-help/mchlp1144/27/mac/27) 本身已经能批量替换、添加文本和更改名称格式。只提供这几种动作很难解释安装另一个应用的价值。

### Finder 菜单与项目创建

| 应用与一手来源 | 收费方式与有特色的能力 | FileMint 的选择 |
| --- | --- | --- |
| [New File Menu Lite](https://apps.apple.com/us/app/new-file-menu-lite/id1066302071?mt=12) / [完整版](https://apps.apple.com/us/app/new-file-menu/id1064959555?mt=12) | 分档。Lite 同时最多用 3 个模板，完整版 $2.99。支持自定义模板、工具栏和云盘快捷操作。 | 已有同后缀多模板、Office、包交换。把「用自己的文件开始」放到首次使用演示，保留现有模板容量。 |
| [iBoysoft MagicMenu 版本说明](https://iboysoft.com/magic-menu/online-help.html) · [价格](https://iboysoft.com/magic-menu/purchase.html) | 分档。Lite 含新建、复制或移动到、快速访问。Standard 解锁扩展。单机 $19.95/年或 $59.95 终身，税前。 | 在已有入口深化操作，避免右键第一层随工具数量增长。 |
| [超级右键专业版](https://www.aodo365.com/irightmousepro.html) · [美区商店](https://apps.apple.com/us/app/irightmouse-pro/id1550403011?mt=12) | 整包 $9.99。常用目录、文件夹换图标、校验、图像转换、按文件名新建目录。 | 已覆盖常用路径和校验。项目目录可进一步复用选中项的名称，暂缓装饰性功能。 |
| [MouseBoost Pro](https://apps.apple.com/us/app/mouseboost-pro/id1555844307?mt=12) | 整包 $7.99。终端、批量改名、图标输出、自定义脚本和剪贴板历史。 | 优先支持可核对的本地规则，保留现有终端入口，不引入剪贴板历史或任意脚本执行。 |
| [Post Haste](https://www.digitalrebellion.com/posthaste/) | 免费。无限项目模板，客户、日期、项目等参数可用于文件和目录命名。 | 已有项目结构和单文件变量。后续让一个客户名贯穿目录和多份起始文件。 |
| [Prefab](https://www.prefabapp.io/) | 免费。Finder 直接调用项目模板，填入变量，替换路径和文件中的占位符。 | 优先验证可复用字段、展开预览和已有模板兼容性，保留显式创建。 |

### 整理、导航和批量命名

| 应用与一手来源 | 收费方式与有特色的能力 | FileMint 的选择 |
| --- | --- | --- |
| [QSpace 价格](https://qspace.awehunt.com/en-us/pricing.html) · [高级批量重命名](https://qspace.awehunt.com/en-us/guide/extension-advanced-batch-rename.html) | 分档。页面限时价 Pro 主程序 $13.99，不含扩展。高级批量重命名、暂存架各 $0.99，划线价各 $4.99。高级模式能保存规则、调用预设、实时预览。 | 两项独立售卖是直接信号。先做重命名预设，暂存架需处理跨目录授权。 |
| [Name Mangler](https://manytricks.com/namemangler/) · [预设说明](https://manytricks.com/namemangler/help/presets.html) | 整包 $19，永久许可。内置例子、个人预设、载入后可改参数，选择预设不会自行执行。 | 首次用提供示例，熟练后能保存自己的规则，执行前始终预览。 |
| [A Better Finder Rename](https://www.publicspace.net/ABetterFinderRename/product.html) · [购买](https://www.publicspace.net/ABetterFinderRename/order.html) | 整包单用户 $29.95。多步规则、按类型过滤、EXIF、从表格取名、可导入导出预设。 | 名称列表和多步已有。先补重复使用，跨机器交换等确认需求后单独设计。 |
| [Transnomino](https://www.transnomino.com/) | 免费。规则组合可存为配方，还能从媒体属性命名和调整路径。 | 单独的预设功能也有免费替代。把优势放在原地启动、保护扩展名、冲突检查和撤销。 |
| [Hazel](https://www.noodlesoft.com/) · [商店](https://store.noodlesoft.com/store/) | 整包 Hazel 6 个人许可 $42 起。按来源、类型、日期等监视目录，自动改名、移动、打标签。 | 只借用规则思路。以后可由用户选中一批文件，再预览分类去向。排除持续扫描与无确认移动。 |
| [Default Folder X](https://stclairsoft.com/DefaultFolderX/) | 整包单用户 $39.95。增强打开和保存对话框，直达最近、收藏、已打开目录，支持键盘搜索。 | 优先把已有收藏接进常用目标选择器。避免全局接管其他 App 的窗口。 |
| [Dropover](https://dropoverapp.com/) | 分档。试用 14 天后免费版有 3 秒等待，美区 Pro 一次性 $7.99。可命名多个临时架，在架上预览、转换和分享。 | 拖放价值在于跨来源收集与一次处理。考虑 FileDraw 会话暂存区，排除人为等待和云上传。 |
| [Yoink](https://apps.apple.com/us/app/yoink-better-drag-and-drop/id457622435?mt=12) | 整包 $8.99，另有内购。跨窗口和桌面的边缘暂存，多选自动成组，支持 Quick Look。 | FileDraw 已能浏览目录。跨目录保留几组选中项仍有增量价值，需验证授权释放与对象失效。 |

### 批量图片交付

| 应用与一手来源 | 收费方式与有特色的能力 | FileMint 的选择 |
| --- | --- | --- |
| [Retrobatch 版本表](https://flyingmeat.com/retrobatch/docs/provsregular/) · [节点定义](https://flyingmeat.com/retrobatch/docs/nodedefinitions/) · [美区商店](https://apps.apple.com/us/app/retrobatch-pro/id6466106779?mt=12) | 分档。Pro 的 Multi Scale 会对一张图生成多份不同尺寸的输出。规则、提取文字、指定元数据移除等也是 Pro 节点。美区 Pro 页面 $24.99。 | 最清晰的图片功能分档信号。直接在「调整图片尺寸」里选多种尺寸，沿用当前格式和质量设置。 |
| [Squash](https://www.realmacsoftware.com/squash/) | 分档。免费首日 25 张、之后每天 5 张。$49 含一年更新，按年续更，取消后保留已有版本。付费解锁无限导出、监视文件夹等。还支持按客户保存预设、水印和改名。 | 保留手动批处理。等用户确实反复用同一尺寸和格式，再做个人图片预设。 |

## 使用者为什么需要这些功能

这些是公开讨论中的具体场景。样本很少，只用于检验设计假设。下列 Retrobatch 帖子中开发者均跟进过修复，不能据此判断当前版本仍有同样的问题。

- **导出后能认出每一份。** [一名 Retrobatch 用户](https://forums.flyingmeat.com/t/output-size-and-re-naming/1165)希望同一张图输出三档，并能从名字直接读到尺寸。FileMint 将有效长边自动写入多尺寸文件名，省去单独配一条命名规则。
- **交给下游程序的顺序要稳定。** [另一名使用者](https://forums.flyingmeat.com/t/write-filenames-filenumber-with-leading-zero-s/729)提到图库脚本按文件名排序，未补零时会把 1、10、100 排到一起。预设需要同时记住排序、起始值、步长和位数。每次载入都能回看完整结果。
- **输出差一个像素也有代价。** [方图缩放案例](https://forums.flyingmeat.com/t/multi-scale-by-width-is-off-by-one-pixel/1588)描述了 180 × 180 的目标出现 180 × 179 的结果。FileMint 用整数比例计算目标边长，回归测试直接解码文件验证像素，避免只验证界面上的输入值。
- **跨桌面搬运确有场景。** [Yoink 美区评论](https://apps.apple.com/us/app/yoink-better-drag-and-drop/id457622435?mt=12)提到散落在不同窗口和空间的内容难以一起拖放。这是下一轮 FileDraw 暂存区值得验证的具体情景。

## 怎么排优先级

先看能否减少反复操作，再核对是否有明确分档或多个产品交叉印证。最后看能否复用现有权限和失败恢复机制。优先级是产品判断，未将定价当成市场份额。

| 优先级 | 候选 | 收益和代价 | 下一步验收判断 |
| --- | --- | --- | --- |
| 本次 | 重命名预设 | 每批少配一轮参数。已有规则执行器，新增成本主要在私有存储和草稿保护。 | 第二批载入后顺序、编号、扩展名正确。冲突时不写。可编辑副本，不污染原预设。 |
| 本次 | 多尺寸导出 | 内容发布和电商图一次交付多档。需防止重复尺寸、放大和部分输出后的重跑。 | 同一张图可导出 3 档，小图只给有效尺寸。失败时真实文件数和原图可核对。 |
| 下一轮 | FileDraw 临时收集区 | 竞品重复验证，能串联多目录素材。跨目录身份、拖出语义和沙盒授权的成本更高。 | 从三个已授权位置各选一项，切换目录后可整组拖出。移除不删原件，失效不误用同名替身，关闭释放授权。 |
| 下一轮 | 项目参数表单 | 模板创建是主线，已有免费替代。一次填写客户、项目和日期，减少多文件手改。 | 先支持路径和文本内容，展开预览与写入一致。冲突或缺参零写入，旧结构保持字面语义。 |
| 待验证 | 选中项分类、图片个人预设 | 适合反复整理下载件和固定客户交付。先收集反复出现的规则与输出规格。 | 若用户频繁回到同一参数组合，优先做命名保存。分类移动需逐项预览去向与冲突，再确认。 |

## 卖点验证

可用两组脱敏文件演示。给同一人两批商品图片，第一批自定义命名，第二批独立找到预设并复用。再给一组大小混合的照片，请对方交付三种长边，解释为什么小图文件数少，并找到输出。记录完成时间、重新输入次数、错误和是否能独立恢复。优先追问上一次遇到这件事的时间、频率和已有替代方案。可在自愿访谈里比较单项工具和组合工作流的购买意向，无需在产品中埋点。

暂不据此改价格、许可或免费额度。FileMint 的[现行许可说明](../../README.zh-CN.md#源码许可与致谢)和[开发验收记录](../tasks/2026-12-12-file-workflows.md)分别描述使用条件和实际实现范围。
