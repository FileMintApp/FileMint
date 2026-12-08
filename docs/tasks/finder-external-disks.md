# FileMint 外接磁盘右键菜单

状态：方案审核、实现和本地验证完成，物理盘验收待补

下一步：有已连接的 APFS 和 exFAT 外接物理盘时，在签名安装版核对 Finder 实际回调。

## 目标

用户在「Finder 与文件夹」打开「在外接磁盘显示右键菜单」后，已由 macOS 启用的 FileMint 扩展自动覆盖符合条件的已挂载卷。首版覆盖进入卷后的根目录、子目录背景和盘内选中项目，沿用各菜单项及工具自身的开关、条件和权限流程。侧栏磁盘项和桌面磁盘图标的右键属于独立的 Finder 入口，实际回调单独记录。

开关默认关闭，旧设置、缺失值和无效值采用相同默认值。开关旁说明 Finder 可能改变外接磁盘的侧栏图标，文件访问会在使用时按需授权。手工添加的目录和已有授权继续走原流程。

## 设计

1. **发现与注册**。Finder 扩展订阅 `NSWorkspace` 的挂载、卸载、卷重命名通知以及现有设置通知，再加载启动快照。用 `FileManager.mountedVolumeURLs` 枚举可见卷，结合 Disk Arbitration 的设备和卷信息挑出能够确认身份的本地外置设备卷。系统根、镜像、网络挂载及未知类型留在自动范围之外。逐卷注册实际挂载 URL，与原观察目录合并去重。刷新串行化，菜单回调读取不可变快照。发现只读取卷元数据。
2. **配置与范围**。主应用通过现有设置保存流程持久化布尔值。两进程用 `CorePackage` 的同一规则从手工目录和当前卷快照得到有效 Finder 范围。运行时范围与保存、导入和导出分开。Finder 观察祖先用于交付回调，菜单和操作只用有效范围。关闭开关及设置恢复失败时，自动覆盖失效。
3. **请求和执行**。从 `FileMenuAction` 固定相关卷的挂载路径与身份，经现有一次性短期票据转交，消费端以最新设置及系统卷身份复核。已有旧票据和普通深链接继续按手工范围检查。新建文件面板保留卷绑定到提交及授权重试，明确选择新位置后采用原有的手工选址语义。快速新建仍使用目录句柄绑定写入。跨两步的移动记录保留源卷绑定，目的卷从第二次菜单取得。需要弹窗确认或异步执行的工具，在现有操作边界带上同一绑定复核；普通撤销维持当前范围与对象检查，恢复沿用已有精确对象授权。授权选择器和文件写入由主应用处理。
4. **验证**。用 Core 回归覆盖卷筛选、路径去重、设置兼容、关闭与卸载、同路径更换卷、旧票据与跨步移动请求。用 `make verify` 和无签名构建验证两目标及现有工作流。通过 Harness 选取相关原生夹具。签名安装版在 APFS 和 exFAT 物理卷上单独记录 Finder 回调、主应用退出后的热插拔、菜单位置、侧栏图标、授权后创建与拔盘拒绝。

## 依据

- 目录、授权及观察规则见 [Finder 权限规范](../../specs/domains/finder-permissions.md)。设置、创建及独立操作约束见 [启动与偏好](../../specs/domains/startup.md)、[文件创建](../../specs/domains/creation.md)、[文件工具](../../specs/domains/file-tools.md)、[打开方式](../../specs/domains/open-with.md)、[资源工具](../../specs/domains/resource-tools.md)和[常用位置](../../specs/domains/favorite-locations.md)。
- 代码入口是 [Finder 扩展](../../FinderSyncExtension/FileMintFinderSync/FinderSync.swift)、[目录范围](../../CorePackage/Sources/FileMintCore/FolderScope.swift)、[创建接收端](../../App/FileMint/PreferencesModel.swift)和[文件操作接收端](../../App/FileMint/FileOperationCoordinator.swift)。验证遵循 [Harness](../../specs/HARNESS.md) 及 [Finder 验收清单](../FINDER_QA.md#finder)。
- Finder 逐卷注册已有公开实现和 USB 用户回报，侧栏图标变化也已报告。以本项目的授权和请求架构实现同一注册方式。 [Apple Finder Sync 指南](https://developer.apple.com/library/archive/documentation/General/Conceptual/ExtensibilityPG/Finder.html) · [Finder Menu 实现](https://github.com/nikgrbn/finder-menu/commit/299ccaf50a13d857beb19eaac110e38bc7ceb9ab) · [侧栏现象](https://github.com/nikgrbn/finder-menu/issues/14)

## 方案审核

| 核对项 | 结果 |
| --- | --- |
| 回调交付与进程生命周期 | 注册实际卷根，Finder 扩展自行订阅，适用于主应用未运行的场景。设置和装卸共用串行刷新，避免较早的更新覆盖当前开关。 |
| 识别与系统兼容 | 优先用系统卷清单和 Disk Arbitration 的正向设备信息。卷身份使用 UUID 和设备标识，缺字段时保留手动入口。相关 API 在 macOS 13 部署目标可用。 |
| 两种创建入口 | 普通 Finder 自定义草稿原先经裸 URL 交付。自动卷草稿也改走带卷绑定的一次性票据，早期发行版和普通路径继续接受原入口。提交和权限重试均检查绑定。 |
| 异步操作和跨阶段动作 | 文件信息窗口可在接收请求返回后再次计算，需要在窗口状态保留绑定。移动源同时保存在待执行记录里，两次动作各自校验自己的授权范围。删除、打开、资源工具和批量重命名通过其原有校验门复核，保留各自的存储支持和补偿规则。 |
| 权限与回退 | 卷发现无需打开文件。路径替换、权限撤回和无法连接由消费端检查，安全范围书签仍需系统面板。设置关闭后手工目录仍可用。 |
| 验收边界 | 源码及平台文档足够进入实现。安装版是否收到回调、外接设备的实际分类、侧栏图标和真实授权仍以真机观察为准。 |

## 实现与验证

Finder 扩展保存卷 URL 和 UUID、BSD 设备名的内存快照。设置持久化开关，手工范围和书签继续使用原字段。格式完整的旧设置可直接加载，损坏的目录配置会收起自动范围。跨步移动按各自请求校验源和目的，并随事务进度仅保留未完成项所需的源卷绑定。

工作区基于 `cce2559`，本地 arm64 macOS 27.2.1。原生报告 `run.odsgcrmu` 包含最后一次移动范围调整前的七组现有夹具结果。复核两次工作区之间的行为差异仅涉及两步移动和相应的回归，七组夹具未执行该交互移动入口。

| 检查 | 结果 |
| --- | --- |
| 最终 `make verify` | 通过。455 个 Core 测试、25 个图像测试、5 个 CLI 场景及其余 Harness 检查均通过。新增测试包括替换卷、失效请求、移动部分完成和目标写入拒绝。 |
| 最终无签名 Release 构建 | 通过。在 `FileMint.bundle` 核对了主应用和内嵌 Finder Sync 的可执行文件。 |
| 七组签名原生夹具 | `batch-rename`、`creation-opening`、`open-with`、`default-application`、`file-info`、`resource-tools`、`design-ui` 均通过。 |
| Developer ID 签名的隔离卷探针 | App Sandbox 中能读取 Disk Arbitration 元数据。测试 APFS 镜像列在可见卷中，卷识别排除了它。 |
| 隔离移动夹具 | 通过。原生选择器分别授权测试源和目标，待移动项从 2 变为 0。回读确认源的两项已移除，目标文件字节和测试应用包内的内容完整。夹具使用独立沙盒和本地测试目录。 |
| 安装版 Finder 外接盘验收 | 本机没有接入外接物理盘。仍需 APFS、exFAT 外接设备上实测已挂载启动、热插拔和改名、卷根和盘内菜单、侧栏图标及按需写入。 |
