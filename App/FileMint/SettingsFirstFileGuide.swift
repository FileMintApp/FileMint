import AppKit
import FileMintCore
import SwiftUI

struct FirstFileGuide: View {
    @EnvironmentObject private var model: PreferencesModel
    @Environment(\.fileMintPalette) private var palette
    @State private var folder: URL?
    @State private var access: CreationFolderStatus?
    @State private var inScope = false
    @State private var revision = 0
    @State private var checking = true
    @State private var busy = false
    private var zh: Bool { model.preferences.language.resolved() == .chinese }
    private var collapsed: Bool { model.preferences.firstFileGuideCollapsed }
    private var ready: Bool { access?.hasWritableGrant == true }
    private var step: FirstFileStep {
        .next(extensionEnabled: model.extensionEnabled, writableGrant: ready, created: model.firstFileName != nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(zh ? "创建第一个文件" : "Create your first file", systemImage: "doc.badge.plus")
                    .font(.system(size: 14, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button(collapsed ? (zh ? "查看步骤" : "Show steps") :
                    (step == .created ? (zh ? "完成" : "Done") : (zh ? "稍后继续" : "Maybe later"))) {
                    model.preferenceBinding(\.firstFileGuideCollapsed).wrappedValue = !collapsed
                }.accessibilityIdentifier("onboarding.toggle")
            }
            if !collapsed {
                Divider()
                PreferenceRow(title: title(zh ? "1  启用 Finder 扩展" : "1  Enable the Finder extension", for: .enableFinder),
                    detail: model.extensionEnabled ? model.text(.ready) : model.text(.finderSetup) + "\n" + model.finderSettingsPath) {
                    if model.extensionEnabled { checkmark }
                    else {
                        Button(model.text(.openExtensionSettings)) { model.openExtensionSettings() }
                            .buttonStyle(MintButtonStyle(primary: step == .enableFinder))
                            .accessibilityIdentifier("onboarding.openExtensionSettings")
                    }
                }.accessibilityElement(children: .contain)
                    .accessibilityIdentifier("onboarding.finderExtension")
                Divider()
                PreferenceRow(title: title(zh ? "2  授权工作文件夹" : "2  Authorize a working folder", for: .authorizeFolder),
                              detail: folderDetail) {
                    if checking { ProgressView().controlSize(.small) }
                    else {
                        HStack {
                            if ready { checkmark }
                            Button(ready ? (zh ? "更换文件夹…" : "Change Folder…") : model.text(.authorizeAccess)) {
                                model.chooseGuideFolder()
                            }.buttonStyle(MintButtonStyle(primary: step == .authorizeFolder))
                                .accessibilityIdentifier("onboarding.authorize")
                        }
                    }
                }
                if ready && !inScope {
                    PreferenceRow(title: zh ? "此目录未列入手动设置的 Finder 菜单位置。" :
                        "This folder is outside your manually configured Finder locations.") {
                        Button(model.text(.finderAndFolders)) { model.selectedPane = .folders }
                    }
                }
                Divider()
                PreferenceRow(title: title(zh ? "3  创建文件" : "3  Create a file", for: .createFile), detail: creationDetail) {
                    if step == .created { checkmark }
                    else {
                        Button(model.text(.customNewFile)) {
                            let result = model.newFile(in: folder)
                            if case .busy = result { busy = true } else { busy = false }
                        }.buttonStyle(MintButtonStyle(primary: step == .createFile))
                            .disabled(checking)
                            .accessibilityIdentifier("onboarding.create")
                    }
                }.accessibilityElement(children: .contain)
                    .accessibilityIdentifier("onboarding.result")
                if busy { Text(model.workflowText(.settingsBusy)).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .mintSurface()
        .task(id: revision) {
            guard !collapsed else { return }
            checking = true
            do {
                let result = try await model.checkGuideFolder(selected: model.guideFolder)
                guard !Task.isCancelled else { return }
                folder = result?.url
                access = result?.status
                inScope = result?.inScope ?? false
            } catch {
                guard !Task.isCancelled else { return }
                access = .init(saved: .unreadable, problem: .grantStore)
            }
            checking = false
        }
        .onReceive(model.directoryAccessChanged) { recheck() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in recheck() }
        .onChange(of: model.guideFolder) { _ in recheck() }
        .onChange(of: model.preferences.monitoredFolderURLs) { _ in recheck() }
        .onChange(of: collapsed) { _ in recheck() }
    }

    private func recheck() {
        folder = nil
        access = nil
        checking = true
        revision += 1
    }

    private func title(_ text: String, for item: FirstFileStep) -> String {
        guard item == step, !checking || item == .enableFinder else { return text }
        return text + (zh ? " · 下一步" : " · Next step")
    }

    private var checkmark: some View {
        Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.strong)
            .accessibilityLabel(zh ? "已完成" : "Complete")
    }

    private var folderDetail: String {
        if checking { return zh ? "正在检查保存的授权…" : "Checking saved access…" }
        guard let access else { return model.text(.directoryWriteAuthorizationHint) }
        guard let folder else { return CreationRecovery.grantStore.message(model.preferences.language) }
        let path = (folder.path as NSString).abbreviatingWithTildeInPath
        if let issue = access.problem { return path + "\n" + issue.message(model.preferences.language) }
        if access.saved == .unreadable { return path + "\n" + CreationRecovery.grantStore.message(model.preferences.language) }
        if access.saved == .none {
            return path + "\n" + (zh ? "此文件夹没有已保存的授权。需要时可重新授权。" :
                "No access is saved for this folder. Authorize it again if needed.")
        }
        if ready { return path + (zh ? " · 已恢复授权，可写入" : " · Access restored, writable") }
        return path + "\n" + CreationRecovery.renew.message(model.preferences.language)
    }

    private var creationDetail: String {
        if let name = model.firstFileName { return (zh ? "已创建 " : "Created ") + name }
        if model.extensionEnabled && inScope && ready {
            return zh ? "在该文件夹空白处点右键，选择「新建文件」，或在此打开草稿。确认保存后会显示结果。" :
                "Right-click the folder background in Finder and choose New File, or start a draft here. The result appears after saving."
        }
        return zh ? "也可直接从 FileMint 打开草稿，核对保存位置后点「创建」。" :
            "You can start here without Finder. Check the save location in the draft, then choose Create."
    }
}
