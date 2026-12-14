# FileMint 1.0.0 发布记录

## 2026-12-14 正式发布

[FileMint 1.0.0（35）](https://github.com/FileMintApp/FileMint/releases/tag/v1.0.0) 于北京时间 14:42:17 公开为 Latest。标签 `v1.0.0` 指向 `97009909b5abc39c1e0ef84f3b2c3d52b2d77928`。公开接口返回的 Release ID 为 `481197615`。双语正文与标签上的版本章节一致，6 个资产的 ID、名称、大小和最终 URL 均已核对。官网的版本解析器也从公开响应识别到 v1.0.0。

| 检查 | 结果与依据 |
| --- | --- |
| 本机构建 | passed · 在 arm64 macOS 27.2.1、Xcode 27.2 运行 `make release-local`。518 个核心测试、40 个图片测试、5 个 CLI 场景、其余离线检查、Release 构建和 Sparkle 驱动测试均通过。 |
| 签名与公证 | passed · Apple 已接受 `acdaa22b-7509-4dc2-9419-37a732d77adb`。DMG 和 ZIP 内应用的公证票据均已装订并验证。两个归档的应用代码哈希相同。Developer ID 签名、arm64 架构、嵌套权限、校验文件和两个更新源均通过验证。打包前后仅有同一个安装版 Finder 扩展注册。 |
| 源码 CI | passed · [49227549388](https://github.com/FileMintApp/FileMint/actions/runs/49227549388) 第 1 次运行通过 macOS 15 和 26 的 arm64 测试及主应用和扩展的无签名构建。 |
| 草稿验证 | passed · [49228776451](https://github.com/FileMintApp/FileMint/actions/runs/49228776451) 第 1 次运行在 GitHub 验证两份归档、校验文件与更新源。没有把远端安装包下载到本地做字节比较。 |
| 官网 | passed · [构建 49228940541](https://github.com/FileMintApp/FileMint/actions/runs/49228940541) 和[部署 49229232579](https://github.com/FileMintApp/FileMint/actions/runs/49229232579) 均为第 1 次运行，使用 Pages 产物 `16724865573`。线上回读中英文首页、使用指南、隐私页与新建文件页共 8 页，核对导航、拖出与项目变量链接及功能状态。 |
| 官方 Homebrew tap | passed · [Cask 提交](https://github.com/FileMintApp/homebrew-tap/commit/7b56f1732e0f02986fdf004ca5f6cccac2bcc647) `7b56f1732e0f02986fdf004ca5f6cccac2bcc647` 已回读，版本和 DMG 校验值一致。[CI 49229676118](https://github.com/FileMintApp/homebrew-tap/actions/runs/49229676118) 第 1 次运行通过。 |

`make publish-local` 正常退出。清单为 `build/FileMint-1.0.0.release.json`，发布日志 `build/FileMint-1.0.0.publication.json` 记录阶段 `complete`、分发完成及 Homebrew `succeeded`。本地构建、发布和回读记录位于 `build/publish-1.0.0.noindex.d2R5Ri/`。

### 正式归档

| 文件 | 字节数 | 本地 SHA-256 |
| --- | ---: | --- |
| `FileMint-1.0.0.dmg` | 13,285,927 | `0cce0050539ad815fa661629dbd643c19e20f4b392d2090cee6c55ed5770da6a` |
| `FileMint-1.0.0.zip` | 12,081,817 | `f13750c0530dcb22e7839d97072ef3934e52d48fcd88094553be454c76c8037c` |

- DMG、`FileMint-1.0.0.dmg.sha256`、`appcast.xml` 的资产 ID 依次为 `878198279`、`878198282`、`878198291`。
- ZIP、`FileMint-1.0.0.zip.sha256`、`appcast-zip.xml` 的资产 ID 依次为 `878198288`、`878198278`、`878198758`。

本次未替换安装版。未实测旧版升级、安装版 Finder 回调、干净系统或受管设备安装、Homebrew 安装与升级、macOS 13/14 运行行为。关于 120 Hz 动画与原生交互的历史限制见下文。

## 2026-12-14 正式构建前复核

**范围**　发布前复核以 `acc385f` 为基线，覆盖 12 月 13 日预检后新增的 FileDraw「当前目录」菜单和直接拖出。

- 已核对 GitHub Latest 0.9.0（34）和两个公开更新源。签名验证使用本地保留的 0.9.0 归档。Developer ID 证书通过 30 天有效期检查。
- 按[展示规范](../../specs/domains/presentation.md)更新双语 README、官网、指南和隐私说明。`SITE_BASE=/FileMint/ pnpm run site:build` 通过 50 项测试。检查了 13 个页面的 713 处内部引用、发布说明的 10 个官网链接和两份 README 的 64 个官网链接。当前版本说明共 14,692 字节，0.9.0 及此前章节保持原样。
- 在 arm64 macOS 27.2.1、Xcode 27.2 上运行 `NATIVE_QA_SUITES=file-drawer,file-drawer-cadence make verify-native-affected`。两项均通过，报告见 `build/native-checks.noindex/run.rb8us0ih/report.json`。复用签名构建 `run.hghh7r`，各自使用新样例。完整抽屉检查覆盖三种视图的拖出、取消与当前目录操作。私有粘贴板读取仍有沙盒警告。
- 固定 60 Hz、2× 屏幕上的 36 次开合通过。右侧玻璃和纯色背景首次打开分别记录 28 帧和 31 帧，最长帧间隔均为 33.33 ms。此结果未解释此前 120 Hz 的偶发长帧或焦点等待超时。

## 2026-12-13 本地预检

**范围**　2026-12-13，仅限本地。版本 1.0.0，构建号 35。未提交、未打标签、未上传、未发布。

**结论**　本地检查已完成，仍有一项动画风险。16 组原生检查首轮 15 组通过，FileDraw 帧采样首轮失败，隔离复测通过。签名公证及远端检查尚未执行。

**复核要求**　在正式构建前复核 FileDraw 的首次开合，重点检查右侧的玻璃和纯色背景。保留两轮原始结果，复核固定 60 Hz 屏幕上的动画表现。

## 发布内容与依据

- [中英文发布说明](../RELEASE_NOTES.md#filemint-100)是唯一发布文案来源。GitHub 使用当前版本章节，应用内更新从中提取两种语言的摘要。
- 基线为 `main` 的 `d3dc8302e6d52fe9cf7dff077b548af7b4bd5f74`，对比 `v0.9.0` 之后的 17 个提交。工作区在 [project.yml](../../project.yml) 更新版本和构建号，再用 `make project` 生成工程。没有修改产品实现。
- 核对了[发布契约](../../specs/domains/distribution.md)、[更新摘要](../../specs/domains/updates.md)、[创建](../../specs/domains/creation.md)、[模板](../../specs/domains/templates.md)、[FileDraw](../../specs/domains/file-drawer.md)、[文件工具](../../specs/domains/file-tools.md)、[图片处理](../../specs/domains/resource-tools.md)及 [Finder 权限](../../specs/domains/finder-permissions.md)。
- 本机环境为 arm64、macOS 27.2.1、Xcode 27.2、Swift 6.4.2、XcodeGen 2.45.4、Node 26.12.1、pnpm 11.26.0。检查按 [HARNESS](../../specs/HARNESS.md) 和[分发流程](../DISTRIBUTION.md)选择。

## 本地结果

日志根目录为 `build/preflight-1.0.0.noindex.E8VsSG/`。其中 `adhoc/` 下的 DMG 和 ZIP 仅用于自检，不能作为正式安装包、更新源或 Homebrew 校验值。

| 检查 | 结果 | 证据 |
| --- | --- | --- |
| 版本与文案 | passed | `scripts/release_metadata.py` 验证 1.0.0 (35) 高于 0.9.0 (34)。保留的两份旧版 appcast 与旧版清单、源标签、旧安装包的 Ed25519 签名匹配。新章节共 13,278 字节，8 个标题顺序正确，历史章节逐字节不变。见 `copy.log`、`predecessor.log`。 |
| 侧栏标题 | passed | 按侧栏宽度 192 pt 减去两侧各 12 pt 内边距，用本机 AppKit 的 caption1 字体测算。精简后中英文标题均由三行缩到两行。见 `headline.log`。实际发布文案未在安装版渲染。 |
| 更新提示 | passed | 本地模拟 GitHub 元数据，使用当前 FileMintCore 和实际文案验证中英文、跟随系统语言、各 4 条摘要、ZIP 优先、仅 DMG 的旧格式、同版和降级抑制、拒绝草稿及不完整的 ZIP 组合。见 `client.log`。 |
| `make verify` | passed | 517 个核心测试、40 个图片测试、5/5 个 JSON 场景及其余离线检查通过，包括发布、恢复、签名权限和 Homebrew 回归。见 `verify.log`。 |
| `SITE_BASE=/FileMint/ pnpm run site:build` | passed | 50 个测试通过。检查了构建后的 13 个 HTML 页面、711 处站内引用及发布说明中的 10 个链接目标。仅核对本地文件和锚点。见 `site.log`、`copy.log`。 |
| `NOTARIZE=0 APPLE_CODESIGN_IDENTITY=- make package` | passed | 输出目录单独指定为 `adhoc/`。内部执行无签名 Release 构建、Sparkle 驱动测试和 ad hoc 签名。主程序、Finder 扩展、Sparkle 与图片压缩框架为 arm64。主程序及扩展为 1.0.0 (35)，最低系统均为 13.0。构建日志没有注册临时 FileMint 的指令。见 `package.log`。 |
| 两份本地归档 | passed | DMG 完整性、ZIP 结构和 CRC、独立 SHA-256 文件、归档来源、签名完整性、沙盒权限、Sparkle 服务名称和公钥均已核对。只读挂载 DMG、解压 ZIP 后，两份应用的 CDHash 相同。Office 内置模板与源码一致，Finder 扩展未链接 Vision、Sparkle 或压缩框架。验包前后仅有同一个已安装扩展注册。见 `archives.log`、`resources.log`。 |
| 更新源模拟 | passed | 两份本地测试归档分别用临时内存密钥验证更新源格式、安装包地址、大小、系统与架构。正式公钥拒绝临时签名。未用正式密钥签发更新。见 `feeds.log`。 |
| 签名证书有效期 | passed | 本地证书指纹与上一版一致，通过 30 天有效期检查，到期时间为 2027-02-01 22:12:15 UTC。正式构建时仍需复核。 |

构建存在三类提示，涉及 App Intents 元数据提取跳过、模板预览的异步 API 建议和 Sparkle 测试脚本使用已弃用的初始化方法。均未导致构建失败。

## 原生检查

`NATIVE_QA_BASE=v0.9.0 make native-qa-plan` 选出 16 组自动检查。按清单显式指定套件运行 `make verify-native-affected`，隔离应用和临时样例的结果保存在 `build/native-checks.noindex/run.mx23zjmg/report.json`。

| 结果 | 场景与观察 |
| --- | --- |
| passed · 创建、打开与更新 | `template-workflow`、`creation-opening`、`update-scheduling`、`open-with`、`default-application`。包括项目预览、文件名规则、保存失败保留草稿、延后更新及打开应用选择。默认应用写入使用模拟，未改系统关联。 |
| passed · 文件与图片 | `batch-rename`、`file-tools-settings`、`file-info`、`resource-tools`。包含 196 项重命名断言、扫码请求和逐条拷贝、原图保护及中英文多尺寸导出。 |
| passed · 界面与交互 | `design-ui`、`file-drawer`、`update-summary`、`favorite-model`、`hotkey-sandbox`、`quick-search`。验证收集区拷贝、目标失效、下载刷新、八个位置的开合、快捷键注册及搜索到抽屉的焦点交接。更新界面的最小窗口使用内置样例，实际 1.0.0 文案另用客户端解析器验证。 |
| failed · 首轮动画采样 | `file-drawer-cadence` 在 120 Hz、2× 屏幕第 1 次右侧纯色背景打开时失败。此前右侧玻璃背景打开的最长帧间隔为 125 ms。检查同时要求至少 3 个有效呈现时间戳和正确终点，日志不能区分哪一项不满足。 |
| passed · 单项复测 | `NATIVE_QA_SUITES=file-drawer-cadence make verify-native-affected`，见 `build/native-checks.noindex/run.od3o6jq3/report.json` 与同目录的 `file-drawer-cadence.log`。输入指纹一致，复用签名构建 `run.EdMugi` 和全新样例。36 次开合均通过，原失败场景记录 48 帧，最大间隔 16.67 ms。但第 1 次右侧玻璃背景打开时有 175 ms 的帧间隔。 |

首轮失败原因尚未确定。120 Hz 运行检查了呈现与终点，未触发固定 60 Hz 的流畅度阈值。保留该风险，不凭单次复测认定已修复。两轮之间只调整文档与本地核对材料，没有修改动画或测试实现。

## 尚未覆盖的边界

- **blocked** — 隔离模板测试中，系统 Quick Look 对 DOCX 和 XLSX 均返回不可用。已验证模板有效性、原始字节和预览清理，未证明系统能显示预览。
- **not-run** — 未替换安装版，未实测 Finder 菜单与回调、物理外接磁盘热插拔、跨重启目录授权、登录项注册、跨应用键盘与输入法、真实启动器及 macOS 13 运行行为。最低部署版本只代表构建目标。
- **not-run** — 本轮没有正式提交、标签、Developer ID 发行签名、Apple 公证、票据装订、正式更新签名、GitHub 草稿或 Actions 校验。没有部署网站或同步 Homebrew。

## 12 月 13 日交接事项

1. 取得发布授权后，复核最新稳定版、两个更新源、构建号和证书有效期。README 与官网目前仍将新增功能标为开发预览，正式发布时需同步调整双语文案和对应测试，避免新旧版本混淆。
2. 按[分发流程](../DISTRIBUTION.md)从复核过的干净提交及匹配标签重新构建签名、公证和装订后的正式包，重新计算校验值并签发两个更新源。保留本次结果作为本地预检记录。
3. 仅在获准对外发布后执行远端流程。标准命令会在草稿验证通过后自动公开。源提交 CI、候选资产和适用的网站构建通过后才能公开，随后核对 Latest、网站部署及官方 Homebrew tap 的确切提交和 CI。
