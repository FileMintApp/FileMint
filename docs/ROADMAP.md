# FileMint 实施路线

[中文 README](../README.zh-CN.md#项目目录与模板) 和 [English README](../README.md#project-folders-and-templates) 记录开发版能力，官网复用相应的 `roadmap` 区域。新计划、开发版和公开下载分开标识。更新公开内容后运行 `SITE_BASE=/FileMint/ pnpm run site:build`。

## 1.1.1 素材整理与交付

先在 FileDraw 筛选和排序，再从快捷搜索调用本地图片工具。批量改名可以移除不同的等长前缀。Finder 路径支持终端参数或文件 URL，剪贴板图片可保存为 PNG 或 JPEG。

下一步优先验证收集区直接批处理的需求和授权边界，再评估选中文件名复用和 PDF 按页导出。见[竞品依据与取舍](research/2026-12-26-finder-to-delivery.md)和[本版验证](tasks/release-1.1.1.md)。

## 开发版创建流程

以下四项已在源码中实现。具体环境、自动化结果和未覆盖边界见[本次验收记录](tasks/2026-12-12-readme-goals.md#evidence)。发布前仍需核对安装版 Finder 和外部文件夹授权。

| 目标 | 验收依据 |
| --- | --- |
| [项目目录模板](../specs/domains/creation.md#project-creation) | 预览与实际结构及起始文件一致。已存在项目不变。并发创建、取消、部分失败和条目替换时，只清理本次可确认的输出。 |
| [自定义模板分组与置顶](../specs/domains/templates.md#library-organization) | 分组和置顶顺序持久化。同后缀的模板可分别搜索，禁用与删除后无失效置顶，Finder 排序和默认项独立。 |
| [应用内首次创建引导](../specs/domains/startup.md#creation-workflow-preferences) | 查看真实扩展状态，检查目录授权和写入权限。可跳过、恢复，成功依据真实创建回执。 |
| [文件创建失败的恢复指引](../specs/domains/creation.md#creation-recovery) | 区分授权、位置和写入错误。失败或取消授权保留草稿，更换目标后再次确认。 |

动手前先更新[归属契约](../specs/SPEC.md)，按 [HARNESS](../specs/HARNESS.md) 选择验证。过去的观察见[验收记录](ACCEPTANCE.md)。

## 开发版批量处理

- [重命名预设](../specs/domains/file-tools.md#reusable-rename-presets)支持保存和复用多步规则与排序，载入后按本批文件重新预览。
- [图片多尺寸导出](../specs/domains/resource-tools.md#actions)可一次生成多档副本，保留原图，按每张图的有效长边去重。

[竞品对照与后续候选](research/2026-12-12-macos-file-workflows.md) · [实施与验收](tasks/2026-12-12-file-workflows.md)

## 开发版收集区和项目变量

- [临时收集区](../specs/domains/file-drawer.md#session-collection)支持从不同目录添加文件和文件夹并拷贝到独立目录。已用三个目录的样例文件验证整组拖到 Finder，原件和收集项均保留。移除引用和关闭抽屉不删除原件。
- [项目变量](../specs/domains/creation.md#project-creation)可同时填充项目目录、相对路径和起始正文。未启用变量的旧结构仍使用字面路径。

[实现范围与验证](tasks/2026-12-12-collection-and-projects.md)

## 待验收

### 文件名规则

开发版已实现文本与 Office 模板的日期、年份和项目名称变量。正式版发布前，需在已安装的 Finder 扩展中核对有默认项目时的直接创建，以及缺项目时补填、取消和创建的行为。详见[创建契约](../specs/domains/creation.md#filename-resolution)与[实施和验证记录](tasks/filename-rules-native-ui.md)。

### 快捷指令与 Raycast 接入验收

0.8.2 已发布快捷指令、Raycast 脚本导出和通用 URL 的初版。设置和使用步骤见[接入指南](SHORTCUTS_AND_LAUNCHERS.zh-CN.md)。初版不包含 Alfred 专用接入，后者延至二期。

**完成条件：** 至少三名首次使用者通过实际 Shortcuts 或 Raycast 完成接入，两种工具都有覆盖。固定工作流配置后只需输入一个变化项；接收时可看清文件、位置和待确认状态。补齐真实入口、旧系统、辅助功能及最终演示素材的检查，详见[待验收项](tasks/2026-10-29-shortcuts-and-launchers.md#handoff)。应用最低 macOS 13.0，接入功能最低 13.3，实机证据分别记录。

### 外置磁盘兼容性

分别记录桌面、普通本机目录和外置磁盘上的扩展状态、Finder 菜单回调、目录授权及实际写入结果。兼容性说明标注实际验证环境。

### Homebrew 升级与迁移

[官方 tap](https://github.com/FileMintApp/homebrew-tap)已提供全新安装，标准发布已默认同步 tap。差距在真实环境验证，详见 [Homebrew 任务](tasks/homebrew-tap.md)。

**完成条件：** 在隔离的 M 系列 Mac 上验证全新安装、升级、从手动安装迁移、卸载、配置保留及 Finder 行为，记录实际结果和版本。

## 已封板

文件和文件夹密码加密保护于 2026-10-19 封板。保留[决策与 P0 证据](tasks/2026-10-19-file-encryption-protection.md)，等待明确重新开启。
