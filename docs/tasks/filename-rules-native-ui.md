# FileMint 与 FileDraw 界面走查、文件名规则和官网改版

Status: complete
Next action: Before release, verify the installed Finder handoff and investigate the two incomplete native suites listed below.

## Objective and scope

- Add opt-in default filename rules to text and Office templates, preserving legacy literals, safe creation and exact body rendering. Review the macOS interfaces and implement high-value improvements to navigation, hierarchy and compact layouts.
- Preserve users' existing files, preferences, folder scopes and shortcuts. No installation or publication.

- Redesign the bilingual README, product site, usage pages and interactive demo. Keep public stable downloads distinct from development previews.

## Selected context

- [Creation](../../specs/domains/creation.md), [templates](../../specs/domains/templates.md), [startup](../../specs/domains/startup.md), [Finder](../../specs/domains/finder-permissions.md), [presentation](../../specs/domains/presentation.md), [drawer](../../specs/domains/file-drawer.md).
- FileTemplate, TemplateRenderer, FileCreationService, ExternalDraftRequest, TemplatePackageCodec, TypesPane, PreferencesModel, CustomFileSavePanelController, settings, search and drawer views.
- [Harness](../../specs/HARNESS.md), [Core](../../specs/verification/core.md), [Finder](../../specs/verification/finder.md), [native execution](../../specs/verification/native-qa.md).

## 界面走查与取舍

| 使用场景 | 发现与处理 | 验证范围 |
| --- | --- | --- |
| 从设置找功能 | 原来的快捷搜索入口藏在菜单和「通用」里，模板命名又容易被误认为在「创建行为」。侧栏增加固定入口，模板页承接中英文命名搜索，页标题、区段、焦点与侧栏强调统一。 | 检查 13 页中英文布局，复验缩小高度后的导航与打开搜索。 |
| 从搜索开始工作 | 模板和设置行反复显示同一种说明，常用位置则需要路径。改为紧凑模板后缀和设置分组，保留文件路径及动作说明。 | 搜索键盘、成功与失败移交、输入法组字保护和焦点切换。全局热键另列。 |
| 模板、创建与导入 | 编辑器可插入变量，显示项目输入与 UTC 样例。正文预览仍由用户独立开启。把格式提示移到格式行，固定名称栏的剩余宽度，避免短文件名使输入框塌缩。 | 原生编辑器插入、取消、模板保存和实际写入。模板包携带默认项目，分享前可清空。旧版严格的 V1 读取器可能拒绝含新字段的包。 |
| 在 FileDraw 找文件 | 英文位置名被截断，滚动条压住日期。加宽英文侧栏，给元数据留出滚动空间，把排序和视图放在标题旁。筛选独占一行，提供清除、结果数和空状态。 | 检查真实中英文窗口、240 pt 深浅色布局、清除后保留目录和选区。 |
| 操作与预览 | 打开方式搜索移到候选项之前，统一选中态。连续预览标题原来显示字面代码，现显示实际名称和序号。 | 连续预览窗口切换与返回列表焦点在首轮通过。全流程仍有未通过项。 |
| 工具与权限 | 图片工具、批量重命名和文件信息已有预览、参数与操作分区。保留这些任务各自的布局和授权流程，以共享组件调整视觉层次。 | 源码、已有截图和设置页检查。文件工具与资源工具专项见下。未重做所有独立工具窗口。 |
| README 与官网 | 首页围绕六种使用场景组织，区分实录、模拟器和真实截图。中英文指南补充开发预览、故障排查和任务导航。海岸图沿用[历史设计样本](interface-redesign.md)，只承担桌面环境的展示。 | 官网本地构建、手机与桌面检查。实录沿用此前的 21 秒英文版本。 |

可继续改善的两处细节是常用位置筛选无结果时提供清除条件，以及减少文件工具列表中每项图标设置占用的高度。两项涉及独立交互，本次保留现有流程。

## 文件名规则

在「模板与类型」中编辑文本或 Office 模板，点击项目和日期按钮或输入 `{{project}}-{{date}}.md`。日期与年份取自同一 UTC 时刻。模板无默认项目时，快速创建打开同一草稿等待补填，手动填写非空名称可以覆盖本次规则。项目内容和手填名称中的花括号保持原文。复制和模板包保留规则，旧模板以字面量读取。

## Evidence

Tested commit/worktree: main `a1a3eaa` + working changes, macOS 27.2.1 arm64, Xcode 27.2.
Logs are local under `build/filename-ui.noindex/` and `build/native-checks.noindex/`.

| Check / command | Status | Observed result |
| --- | --- | --- |
| `make verify` | passed | `verify2.log`, 463 Core and 25 image tests, 5/5 public cases and offline scripts. Covers UTC rollover, unsafe and incomplete input, literal edits, escaped substitutions, compound suffix changes, concurrent exclusive publication, Office bytes, persistence and exchange. |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | passed | `build2.log`, Release executable and embedded Finder extension present. |
| `make native-qa-plan`, `make verify-native-affected` | failed | `run.xxebkncj` passed 7 of 9. FileDraw stopped at direct search input. Quick Search stopped at native registration. |
| Targeted `make verify-native-affected` | failed | `run.h_3wfn7y` passed template workflow, creation opening and design after fixes. Local Quick Search input, navigation, lifecycle and modal checks passed before the same reserved hotkey failure. Drawer setup stopped at its disabled-button/key-window check. After separating fixture activation, `run.a8fehcik` passed setup and stopped at directory path copy/focus. |
| Design QA `--verify-drawer-layout` | passed | The first focused fixture inspected controls before they mounted. After waiting for the real list and search controls, `narrow2.log` passed typing, 240 pt bounds, clearing, selection and focus. This does not supersede the full suite. |
| Design QA `--capture-website` | passed | `capture2.log`, 12 captures from the fixture's own windows, including filtering by real editor input. Two additional editor captures came from the passing design check. |
| `SITE_BASE=/FileMint/ pnpm run site:build` | passed | `site-final.log`, 47 site tests and static build. Local targets and fragments checked against generated pages and README links. Chrome checks included Chinese/English, light/dark, mobile/tablet/desktop, tab traversal, zoom, FAQ, literal tokens, search, Quick Look, actions, all eight demo positions and opening/closing. |
| Installed Finder callbacks, persisted external permissions, release and deployment | not-run | Outside local fixture coverage. Native DOCX/XLSX preview providers reported unavailable. File copies were verified separately. |

## Handoff

Before release, investigate the full drawer focus and directory action scenarios in a foreground session. Verify the suggested Quick Search combination in a session where the shortcut is free. Test installed Finder delivery with complete and incomplete projects. Do not change the user's active registrations to run QA. See [acceptance history](../ACCEPTANCE.md#filename-rules-and-interface-refresh--2026-12-12).
