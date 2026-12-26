# FileMint 1.1.1 · 从选择素材到交付文件

Status: complete

Next action: None for publication. Foreground and installed-app checks remain separate.

## Objective and scope

- 通过同类 macOS 应用调研，缩短筛选、整理、创建和分享本地文件的操作路径。使用已有窗口、操作队列与授权边界。
- 文件抽屉筛选与收集区排序、剪贴板图片格式、批量移除首尾字符、Finder 路径输出、快捷搜索直达图片工具。保留原有默认行为，兼容旧偏好。
- 与上个稳定版之后的 SMB 文件创建修复、图片导出改进一起发布。签名、公证、候选验证、网站与官方 tap 均使用现有流程。

## Selected context

- [创建](../../specs/domains/creation.md)、[文件工具](../../specs/domains/file-tools.md)、[抽屉](../../specs/domains/file-drawer.md)、[Finder](../../specs/domains/finder-permissions.md)、[偏好与搜索](../../specs/domains/startup.md)、[资源工具](../../specs/domains/resource-tools.md)。
- [呈现](../../specs/domains/presentation.md)、[发行](../../specs/domains/distribution.md)、[发布步骤](../DISTRIBUTION.md)、[工作流程](../AI_PLAYBOOK.md)。
- [验证矩阵](../../specs/HARNESS.md)及 [Core](../../specs/verification/core.md)、[原生](../../specs/verification/native-qa.md)、[Finder](../../specs/verification/finder.md)。通过自动化验证行为，区分已安装扩展、系统权限与开发机隔离环境。

## Decisions and progress

- 起点为主仓 main 的 `5bd0616`。上一稳定版为 1.0.1（36）。首个候选 1.1.0（37）保留为未发布草稿，后续候选为 1.1.1（38）。
- 功能与静默 QA 提交为 `09190e4`。双语文档、站点和发布版本随标记提交一起交付。
- 从 FileDrawerSearchIndex、BatchRename、FileToolsPolicy、CustomFileSavePanelController、QuickSearchCatalog 和 FileOperationCoordinator 接入。
- [本轮市场调研](../research/2026-12-26-finder-to-delivery.md)对照厂商说明与本地实现，区分本轮增量、已有能力和后续候选。
- 为避免打断输入，原生检查改为默认静默。后台模型检查使用私有剪贴板和合成文件，窗口型用例只能显式启动。多屏前台验收优先使用其他屏幕。该行为只影响开发测试。
- 首个候选 `51f76cb` 本机公证通过。[macOS 15](https://github.com/FileMintApp/FileMint/actions/runs/51897135309/job/160451816982) 和 [macOS 26](https://github.com/FileMintApp/FileMint/actions/runs/51897135309/job/160451817210) 的离线测试通过，Xcode 16.4 和 26.6 编译收集区排序菜单时在相同的 Swift IRGen 符号处崩溃。反解符号指向把隔离方法转为绑定 setter 的适配函数。改用与目录排序相同的属性绑定，保留排序和操作期间的写入限制。保留原始标签和草稿，重新构建并提交公证。

## Evidence

Environment: macOS 27.3.1, arm64, Xcode 27.2。工作区基于 `5bd0616`。本地命令日志位于 `build/checks-1.1.0.EFn1PE/`，原生报告位于 `build/native-checks.noindex/` 的对应运行目录。

| Check | Status | Observed result |
| --- | --- | --- |
| 发布权限预检 | passed | 主仓和 tap 写权限、Git 凭据、Actions 工作流、开发者签名、Sparkle 签名比对和公证 profile 可用。 |
| `make verify` | passed | 首轮图片测试把设备 RGB 当作 sRGB，明确颜色空间后原断言通过。另修正交互式 Bash 对感叹号的处理。含静默调度测试的 `verify3.log` 记录 540 项 Core、48 项图片、5 个 CLI 案例、39 项调度检查及其他离线回归。 |
| `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build` | passed | `build2.log`。主程序与内嵌 Finder 扩展均为 arm64，版本和构建号为 1.1.0（37）。 |
| `SITE_BASE=/FileMint/ pnpm run site:build` | passed | 51 项测试及站点构建通过。核对中英文首页、指南、安装、新建文件、隐私页与 README 的站内链接和锚点。 |
| 早期前台隔离测试 | failed | `run.d6q3o9vk` 的改名、模板、创建后打开、工具设置和设计检查通过。英文 OCR 窗口未取得焦点，`run.nxhwnhez` 单独复核资源工具通过。抽屉分别在退出目录筛选、取消移动时失败，快捷搜索分别在恢复焦点和空结果回车时失败。两轮都通过收集区排序和图片搜索的模拟交接。后续按用户要求停止前台测试。 |
| 静默检查 | passed | `run.ko_y2faq` 的私有剪贴板路径格式和收藏模型通过。抽屉用例比较了同一临时目录的两种拼写而失败，按系统实际解析路径修正后，`run.k6or4728` 的筛选、收集排序、碰撞、部分拷贝、PNG/JPEG 落盘与搜索过期请求检查全部通过。宿主禁止激活，结束时没有可见窗口和键盘焦点。 |
| 静默补充回归 | passed | `run.e1d6h4ho` 进一步验证取消移动后筛选和选区保持、无结果时清除旧选择。未复验前台按键及焦点切换。 |
| 启动器隔离构建 | passed | `run.P66wZi` 通过编译、签名和 App Intents 元数据检查，未调用真实快捷指令或 Raycast。 |
| 窗口用例 | blocked | `run.iqbko9do` 的批量重命名、模板、打开方式、文件信息和资源工具宿主均已重新编译和验签。静默模式逐项记录前台运行延后，未运行这五个程序，整体返回 2。多屏仅验证合成坐标。 |
| 1.1.1 本机验证 | passed | `verify38.log` 通过全套离线检查，`build38.log` 通过未签名 Release 编译，核验两个 arm64 可执行文件和 1.1.1（38）元数据。与 `51f76cb` 比较网站源码、README、包配置与锁文件相同，保留该次站点验证记录。 |
| 1.1.1 静默复核 | passed | `run.5lmaygsu` 使用新的排序属性重跑收集、跨目录操作、图片和搜索用例，无可见窗口或键盘焦点。 |
| 发布脚本回归 | passed | `verifytap.log` 记录 Homebrew 校验修复后的 `make verify`。56 项 tap 测试包含临时信任隔离、保留用户策略，以及信任失败时停止并清理。 |

## Distribution

北京时间 2026 年 12 月 26 日 13:01:45，[1.1.1（38）](https://github.com/FileMintApp/FileMint/releases/tag/v1.1.1) 公开为 Latest。发布提交为 `e948c6c0f41664be61fc916e0bc63e56c1261ce4`，Release ID 为 `498050624`。公开接口确认双语正文匹配标签中的版本章节，两个在线更新源和六个公开资产地址均已就绪。

- `make release-local` 在干净标签上通过离线检查、Sparkle 驱动检查、签名、沙盒权限与 arm64 验证。Apple 接受公证请求 `2471d6be-503e-41c1-82c8-d14fe832f8fe`。DMG 和 ZIP 内应用的票据已装订并验证。两个包的应用代码哈希一致。
- [源码 CI](https://github.com/FileMintApp/FileMint/actions/runs/51898706690) 的 macOS 15、26 和汇总检查均成功。[候选验证](https://github.com/FileMintApp/FileMint/actions/runs/51899486629) 通过，未在本地下载远端安装包做字节比较。
- 官网[构建](https://github.com/FileMintApp/FileMint/actions/runs/51900059797)生成 Pages 归档 `17893845317`，[部署](https://github.com/FileMintApp/FileMint/actions/runs/51900250393)复用同一归档。以上四次工作流均在首次尝试通过。已回读线上中英文首页与指南，核对更新文案和新锚点。

| 公开安装包 | 字节 | 本地 SHA-256 |
| --- | ---: | --- |
| FileMint-1.1.1.dmg | 14,366,641 | `b00cf4093361ad0e0ce2d8d4104799bacf70f2760797583352f47f293b86116a` |
| FileMint-1.1.1.zip | 12,402,391 | `fac3e5c3518a4c1f3ed6889efa28009d4748b580b06e99e2cf28508c87297cf4` |

另有 `FileMint-1.1.1.dmg.sha256`、`FileMint-1.1.1.zip.sha256`、`appcast.xml` 和 `appcast-zip.xml`。

### Homebrew

首次同步时，本机 Homebrew 7.0.21 在 `brew info` 拒绝载入未信任的临时 Cask。修复发布脚本后，仅在临时配置中信任已核对的单个 Cask，沿用用户的 Homebrew 环境策略。使用原始 1.1.1 清单和发布记录续跑，未重建、替换安装包或重新部署官网。

- `tap38.log` 记录本地样式、解析、元数据、在线审计和版本检查通过。临时 tap 已移除，未安装应用。
- 已回读[官方 tap 提交](https://github.com/FileMintApp/homebrew-tap/commit/c08f37acd45a09a0291d380276e99978040e4a06)和 Cask，版本及 SHA-256 与上表 DMG 一致。[对应 CI](https://github.com/FileMintApp/homebrew-tap/actions/runs/51900819320) 于北京时间 13:18:24 首次尝试通过。`build/FileMint-1.1.1.publication.json` 记录 `phase=complete` 和 `homebrew.status=succeeded`。

## Handoff

- 发布与官网、更新源、官方 tap 同步已完成。保留 1.1.0 的原有标签及草稿，勿将其作为稳定版发布。
- 抽屉与快捷搜索的前台键盘行为仍未复验，多屏放置仅验证合成坐标。默认静默检查不会主动打开前台窗口。仅在用户明确要求前台验收时复测相关场景。
- 未在本机替换已安装的应用。安装版 Finder 回调、实际升级与 Homebrew 安装、macOS 13 和 14、真实 SMB 服务器仍需独立环境验证。
