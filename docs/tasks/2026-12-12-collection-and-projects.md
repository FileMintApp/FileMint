# FileDraw 临时收集区与项目参数

Status: complete

Next action: 安装版验收时，再核对真实外部目录授权与跨启动恢复。

## Objective and scope

- 接续[同类产品调研](../research/2026-12-12-macos-file-workflows.md)，让用户从多个目录收集、拖出或拷贝一批项目，并在创建项目时复用一组输入。
- 保持会话临时性、目录授权、原件和旧模板兼容性。无新网络行为、外部发送、后台扫描或发布。

## Selected context

- [文件抽屉](../../specs/domains/file-drawer.md)、[目录授权](../../specs/domains/finder-permissions.md)、[收藏位置](../../specs/domains/favorite-locations.md)、[项目结构](../../specs/domains/templates.md#project-folder-templates)、[项目创建](../../specs/domains/creation.md#project-creation)、[偏好](../../specs/domains/startup.md#creation-workflow-preferences)和[呈现](../../specs/domains/presentation.md)。
- FileDrawerDirectory、FileDrawerModel、FileDrawerView、ProjectFolderTemplate、ProjectFolderPreview、TemplateRenderer 与 TemplateProjectFolders。
- [HARNESS](../../specs/HARNESS.md)、[核心](../../specs/verification/core.md)、[原生界面](../../specs/verification/native-qa.md)及受影响的 [Finder 检查](../../specs/verification/finder.md)。

## Decisions and progress

- 只从显式浏览的目录收集。与原有两步拷贝和移动分开。在原有目录模板中按结构启用变量，单文件模板和历史结构保持原语义。

- 切换目录保留收集项和授权，支持快捷键、右键和操作面板。拖出使用 AppKit 文件地址和仅拷贝操作，拷贝到当前目录沿用基于目录句柄的独占发布。
- 启用项目变量时保存根目录规则。项目、客户、UTC 日期和年份可用在相对路径及起始文本。预览从将要写出的字节提取不超过 2 KiB 的开头，Office 文档原样复制。
- 两种语言的使用说明与隐私边界均保留开发预览标记。

## Evidence

基于 main 的 b18a84e 及本工作区上轮未提交的批量改名、图片处理与文档改动。

环境为 arm64 macOS 27.2.1、Xcode 27.2、Swift 6.4.2，2026 年 12 月 12–13 日。本机日志位于 build 目录。

| 检查 | 状态 | 观察 |
| --- | --- | --- |
| `make verify` | passed | `collection-projects-verify-final.log`，510 个核心、36 个图片测试，5 个 JSON 用例及其余离线检查通过。覆盖三目录、同名冲突、父目录和文件替换、100 项上限、旧结构、一次替换、缺参及展开后冲突。 |
| 未签名 Release | passed | `collection-projects-build-ui.log`，主应用、内嵌扩展均有可执行文件。 |
| `SITE_BASE=/FileMint/ pnpm run site:build` | passed | `collection-projects-site-final.log`，49 个测试和站点构建通过。检查双语首页、指南、隐私页、目录锚点、变量字面量及 /FileMint/ 路径。 |
| 原生检查 `run.w565lt4c` | partial | 按行为选择 template-workflow、creation-opening、design-ui、file-drawer。前三项通过，含变量开关、中英编辑器截图、缺参拦截、真实落盘。抽屉通过三目录收集、拖出数据顺序、替换拦截、目标拷贝和授权移除。随后从操作面板切换到目录搜索的焦点断言失败。 |
| 抽屉定位与复验 | passed after diagnostic launch | `run.09tqd1fh` 中先等待筛选结果，目录搜索通过，随后打开方式场景开始时窗口未获得焦点。`run.ca63r0r_` 为独立键盘场景增加初始焦点检查，直接启动时设置窗口未激活。用 LaunchServices 启动该次构建的同一签名 QA 包，通过原有全部断言。见 `run.ca63r0r_/drawer-launchservices.log` 的最终 PASS，保留原 runner 的失败状态。 |

后续的 `run.6rc3s02b` 在大文件预览后的筛选、回车交接处超时。用例随后显式等待预览面板关闭、选区同步和编辑器就绪，并增加收集区展开、折叠和首次按下断言。`run.wk16x8ls` 通过上述场景，在尺寸设置窗口未成为键盘窗口时失败。用 LaunchServices 对该次构建执行同一 `--verify-file-drawer`，完整套件通过，见 `run.wk16x8ls/drawer-launchservices.log`。保留失败的 `report.json`，不把它标记为通过。该轮抽屉套件的输入指纹与当时工作区一致。早期项目模板和创建验证的产品输入仅相差独立的抽屉栏文件，设置测试还增加了独立手动拖放模式及抽屉断言，项目模板及其窗口逻辑未改变。

手动拖放用例另见[原生检查](../../specs/verification/native-qa.md#automated-local-checks)。第一次手动准备使用临时目录的原始拼写，后改为选择真实列表行。仅有窗口截图时无法安全定位跨应用拖动坐标，增加手柄命中检查。首轮真实拖放日志 `collection-drop-hit.log` 显示目标仍为空，三个原件完好。随后调整手柄以直接接收非活动窗口的首次按下，松开鼠标取消本次异步准备，并保留独立的可用性检查。

**早期跨应用手动验收未通过。** `collection-drop-first-mouse.log` 记录了按下命中手柄，但工具将释放留在了抽屉内，另有跨窗口手势在发送前超时。后两轮 `collection-cross-check.log`、`collection-qa-delivery.log` 未能同时确认目标处于前台且手柄未遮挡，未执行跨窗口手势。四轮原件字节均完整，没有观察到 Finder 接收三份文件。拖出数据构造测试与拷贝到此处的回读通过，二者都不证明实际外部拖放成功。

### 2026-12-13 评审修复与复验

- 收集区按父目录身份、源卷名称规则和当前对象去重。收藏移除或重新关联时清理失效的目标和历史，发起拷贝时独立检查来源与目标。项目创建前以原模板库复核 Office 数据，逐字节比对文本及展开路径，首字符包含组合标记的点号也会被拦截。
- `main` 基于 `b18a84e` 的工作区，arm64 macOS 27.2.1、Xcode 27.2、Swift 6.4.2。见 `build/review-fixes-verified.log`、`build/review-fixes-unsigned.log`。离线检查与未签名构建均通过。本机默认卷上仅改大小写不增加收集项。在另一个临时的区分大小写 APFS 卷上，`Photo.jpg`、`PHOTO.jpg` 和独立硬链接均可收集及拷贝，重复添加为零。跨至默认卷时识别重名，零写入。见 `build/review-fixes-apfs.log`，测试映像已卸载并清理。
- `build/native-checks.noindex/run.j6_7zvka/report.json` 六项通过。收藏目标移除、重新关联后旧目录和新目录都保持为空，独立选择的来源仍可用，另行选择目标后拷贝成功。模板流程、抽屉和收藏模型沿用该轮结果，后续生产代码只调整改名预设和图片输出，见[批量处理复验](2026-12-12-file-workflows.md#evidence)。
- 两次均使用该轮签名 Design QA 构建 `run.SzWEig` 和独立工作目录运行 `--verify-collection-drag`。首轮手势命中且 AppKit 会话开始，结束操作不匹配，目标为空，保留失败记录 `build/review-fixes-finder-drop.log`。第二轮将空白 Finder 列表放到抽屉左侧，在同一次操作里确认 Finder 为全局前台且手柄未被遮挡，执行跨窗口拖动。**Finder 接收通过**，见 `build/review-fixes-finder-drop-2.log`。同一会话以 `.copy` 结束，收集项顺序不变，Finder 显示三个项目，三组原件与副本逐字节相同、身份独立。
- 更新中英文指南，保留开发预览标记。`SITE_BASE=/FileMint/ pnpm run site:build` 通过 49 个测试并完成构建，见 `build/review-fixes-site.log`。两份生成页面的收集区锚点、两种拷贝方式的说明和各 28 个本地链接均核对通过。

## Handoff

- 隔离样例的「拷贝到此处」与「整组拖出」到 Finder 均已验收。第三方接收端、安装版、真实外部授权、旧系统和 VoiceOver 未测。未提交、安装、推送或发布。
