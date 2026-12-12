# 竞品调研与批量处理

Status: complete

Next action: 在后续安装版验收时，用两批样例文件核对 Finder 入口和外部授权。

## Objective and scope

- 用公开的版本差异、价格和免费替代品核对机会。优先让重复交付同类文件的人减少配置次数。
- 在已有窗口中完成两条流程。保留原来的授权、显式确认、撤销和原图保护。不新增计费、后台监听、扩展入口或发布操作。
- 验收要求涵盖跨批次复用、冲突阻止、失败后状态保留、尺寸与输出数量核对、中英文界面。

## Selected context

- [文件工具](../../specs/domains/file-tools.md#batch-rename)、[启动与偏好](../../specs/domains/startup.md#batch-rename-lifecycle)、[资源工具](../../specs/domains/resource-tools.md)、[呈现](../../specs/domains/presentation.md#batch-rename-presentation)。
- 入口为 BatchRenameController、BatchRenameView、ResourceToolsController、ResourceToolsView，以及 FileMintCore 和 FileMintImages 的对应规则与文件读写代码。
- [HARNESS](../../specs/HARNESS.md)、[核心检查](../../specs/verification/core.md)、[原生验证](../../specs/verification/native-qa.md#automated-local-checks)和[受影响的 Finder 场景](../FINDER_QA.md)。若更改 Finder 授权或回调，先补读归属契约。

## Decisions and progress

- [调研与取舍](../research/2026-12-12-macos-file-workflows.md)区分功能单独收费、整包收费和免费基线。保留已有模板和项目目录能力，重点补齐重复交付环节。

- 批量重命名提供内置示例和本机预设。保存有效参数、规则和排序，重新载入后预览。加入重名、损坏、过期修改、草稿保留及冲突复查用例。调整最小窗口下的列宽，确保状态列可见。
- 调整图片尺寸支持单次输出多档。复用授权及独占发布，分别统计完成的原图和写出的文件。中英文 README、指南与隐私说明标注开发预览。
- 导出不调用批量改名。两个操作由用户独立发起，处理时保持原有文件系统边界。

## Evidence

Tested commit/worktree: main，基于 b18a84e 的工作区。2026-12-12，arm64，macOS 27.2.1，Xcode 27.2，Swift 6.4.2。以下日志保存在本机 build 目录，随清理构建产物移除。

| 检查 | 状态 | 结果 |
| --- | --- | --- |
| `make verify` | passed | `build/file-workflows-verify-final.log`。核心 504 项、图片 36 项、JSON 5/5 和其余离线检查均通过。图片实测 10 张合成原图各生成 3 个 JPEG，核对 30 个文件名、解码尺寸、原图字节。另覆盖中断、授权失效、小图合并和同名保护。 |
| 未签名 Release 构建 | passed | `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO make build`，见 `build/file-workflows-build-final.log`。主程序、内嵌 Finder 扩展可执行文件均存在。 |
| `make native-qa-plan`、`make verify-native-affected` | passed | 最后一次 `build/native-checks.noindex/run.q3zy6s_p/report.json`。批量重命名 196 项断言，包含保存、跨窗口载入、已占用目标、重名预设、更新、删除、Esc 保护草稿及列表重排。资源工具使用复核过的同一测试构建和全新样例，两个语言各由 2 张 800 px 的原图导出 6 份，回读为 160、320、800 px。 |
| 布局与文档 | passed | 复查中文亮色和英文暗色的重命名视图、820 × 560 图片处理窗口。最小宽度下英文状态列与保存按钮完整。站点 `SITE_BASE=/FileMint/ pnpm run site:build` 含 49 个测试及 VitePress 构建，见 `build/file-workflows-site.log`。核对生成的双语指南、隐私页面和 /FileMint/ 链接。 |

原生验证过程保留了失败记录。第一轮 `run.a5y9chgb` 通过后，从窗口渲染发现英文状态列截断，调整列宽并添加检查。增加用例后的 `run.epmq2jbj` 出现预设等待超时和截图函数窗口参数编译错误。`run.5blenctx` 已修正窗口类型，定位到等待替换确认框获得焦点超时，另有图标窗口未取得焦点。测试按已有键盘用例先核实草稿保护和弹窗，再激活隔离窗口并发送 Esc。最终两套通过，未改生产焦点策略，也未跳过原有焦点检查。

### 2026-12-13 评审修复与复验

在相同基线及环境的主工作区上，选择输出目录时固定对象身份。每批复用目标，暂存、独占发布和清理都通过目录句柄完成。多尺寸导出在首份写出前检查整个尺寸组和临界像素取整。预设库使用稳定的私有同级锁文件，覆盖复读、比对和原子替换。

- `build/review-fixes-diagnostics-final.log` 记录同名替换目录零写入，原目录保留第一档。6001 × 5999 的 JPEG 和 PNG 导出 100、4001 px 时都在落盘前被拒绝，5201 × 5199 的 JPEG 完成两档。`/tmp` 和 `/private/tmp` 两种目标写法均成功。
- 首次跨进程复验中，两个写入方竞争创建锁时一方收到不可用错误。改为独占创建，仅在已存在时打开原锁。复验 100 次首次保存和 25 轮连续写入，每轮恰好一次成功、一次版本冲突，回读的规则与成功方一致，见 `build/review-fixes-process-race-final.log`。已将双进程回归加入 `make verify-batch-rename-access`。
- 初次 `make verify` 的新增测试捕获了不能跨并发边界传递的 FileManager，移入回调后通过。最终 `make verify` 通过 517 个核心测试、40 个图片测试、5 个 JSON 用例和其余离线检查。未签名 Release 构建通过，已确认主程序和内嵌 Finder 扩展可执行。见 `build/review-fixes-verified.log` 与 `build/review-fixes-unsigned.log`。
- `make native-qa-plan` 后按行为选择原生场景。`run.j6_7zvka` 的六项通过。修正首次创建锁文件和输出目录变化提示后，`build/native-checks.noindex/run.8k37ydmc/report.json` 的改名、资源工具两项均通过。已验证选定目录被替换时无输出，明确重选后可生成六份正确尺寸的文件。
- 当输出目录变化时，保留已发布数量和禁止重跑的判断，禁止通过旧路径在 Finder 中选择结果。加入该检查后，`run.x3fl2ka_` 在中文拼图面板可见但未获得焦点时失败。停止其他桌面操作，单独执行 `NATIVE_QA_SUITES=resource-tools make verify-native-affected`，同一输入指纹和同一签名构建 `run.UO1lRO` 使用新样例全部通过，见 `build/native-checks.noindex/run.b1u5ulk8/report.json`。保留首次失败，窗口失焦原因未确定。

## Handoff

- 已完成调研、实现、回归及开发版说明。涉及 FileMintCore、FileMintImages、两处原生工具面板、对应测试、领域契约与双语文档。
- 尚未安装、发布或改变许可。隔离用例不能证明安装版 Finder 回调、实际外部目录授权、macOS 13 或 VoiceOver 的体验。正式发布前可沿用 [Finder QA](../FINDER_QA.md) 中的样例选择和授权流程。竞品功能取舍仍需真实用户验证。
