import AppKit
import FileMintCore
import SwiftUI

struct FileAccessPane: View {
    var checkDiskRootAccess: @MainActor (PreferencesModel) async -> Bool = { await $0.hasSavedDirectoryWriteAccess() }
    @Environment(\.fileMintPalette) private var palette
    private struct Grant: Hashable {
        let path: String
        let legacy: Bool
    }

    @EnvironmentObject private var model: PreferencesModel
    @State private var writePaths: [String] = []
    @State private var couldNotLoad = false
    @State private var removing: Grant?

    private var grants: [Grant] {
        writePaths.map { Grant(path: $0, legacy: false) }
            + model.preferences.monitoredFolderBookmarks.keys.sorted().map { Grant(path: $0, legacy: true) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        SettingsSectionTitle(title: model.text(.directoryWriteAccess))
                        Spacer()
                        Button(action: model.chooseDirectoryWriteAccess) {
                            Label(model.text(.authorizeOtherDirectory), systemImage: "plus")
                        }
                        .accessibilityIdentifier("fileAccess.authorizeOther")
                    }
                    let saved = grants
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if couldNotLoad {
                            Label(model.text(.directoryAccessLoadFailed), systemImage: "exclamationmark.circle")
                                .font(.callout).foregroundStyle(.secondary).padding(12)
                        } else if saved.isEmpty {
                            Text(model.text(.noDirectoryWriteAccess)).font(.callout).foregroundStyle(FileMintStyle.muted)
                                .padding(12).frame(maxWidth: .infinity)
                        }
                        ForEach(saved, id: \.self) { grant in
                            if grant != saved.first { Divider() }
                            grantRow(grant)
                        }
                    }.mintSurface(padding: 0).accessibilityIdentifier("fileAccess.savedFolders")
                    Text(model.text(.directoryAccessRemovalHint))
                        .font(.caption).foregroundStyle(FileMintStyle.muted).fixedSize(horizontal: false, vertical: true)
                }
                DiskRootAccessRow(checkAccess: checkDiskRootAccess).mintSurface()
            }.padding(1)
        }
        .alert(model.text(.removeDirectoryAccess), isPresented: Binding(get: { removing != nil }, set: {
            if !$0 { removing = nil }
        }), presenting: removing) { grant in
            Button(model.text(.cancel), role: .cancel) {}
            Button(model.text(.removeDirectoryAccess), role: .destructive) {
                _ = model.forgetDirectoryWriteAccess(path: grant.path, legacy: grant.legacy)
            }
        } message: { grant in
            Text((grant.path as NSString).abbreviatingWithTildeInPath + "\n\n" + model.text(.directoryAccessRemovalHint))
        }
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: RememberedFileAccess.directoryWritesChanged)) { _ in refresh() }
    }

    private func grantRow(_ grant: Grant) -> some View {
        let path = (grant.path as NSString).abbreviatingWithTildeInPath
        return HStack(spacing: 10) {
            Image(systemName: "folder.badge.person.crop").foregroundStyle(palette.strong).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: path).font(.system(size: 13)).lineLimit(1).truncationMode(.middle)
                Text(model.text(grant.legacy ? .legacyDirectoryAccess : .folderAccessSaved))
                    .font(.caption).foregroundStyle(FileMintStyle.muted)
            }.help(path)
            Spacer(minLength: 0)
            Button(model.text(.removeDirectoryAccess), role: .destructive) {
                removing = grant
            }.accessibilityLabel(model.text(.removeDirectoryAccess) + " — " + path)
                .accessibilityIdentifier("fileAccess.remove")
        }.padding(.horizontal, 14).padding(.vertical, 8)
    }

    private func refresh() {
        do {
            writePaths = try model.rememberedFileAccess.directoryWritePaths()
            couldNotLoad = false
        } catch { couldNotLoad = true }
    }
}

struct DiskRootAccessRow: View {
    @EnvironmentObject private var model: PreferencesModel
    @Environment(\.fileMintPalette) private var palette
    let checkAccess: @MainActor (PreferencesModel) async -> Bool
    @State private var authorized: Bool?
    @State private var accessRevision = 0
    @State private var failure: FileMintTextKey?

    var body: some View {
        PreferenceRow(title: model.text(.diskRootAccess), detail: model.text(.diskRootAccessHint)) {
            if authorized == true {
                Label(model.text(.diskRootAuthorized), systemImage: "checkmark.circle")
                    .font(.callout).foregroundStyle(palette.strong)
                    .accessibilityIdentifier("diskRootAccess.authorized")
            } else if authorized == false {
                Button(model.text(.authorizeDiskRoot), action: authorize)
                    .accessibilityIdentifier("diskRootAccess.authorize")
            } else {
                ProgressView().controlSize(.small).accessibilityLabel(model.text(.diskRootAccess))
            }
        }
        .task(id: accessRevision) {
            let available = await checkAccess(model)
            if !Task.isCancelled { authorized = available }
        }
        .onReceive(model.directoryAccessChanged) { _ in recheck() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in recheck() }
        .alert(model.text(.diskRootAccess), isPresented: Binding(get: { failure != nil }, set: {
            if !$0 { failure = nil }
        }), presenting: failure) { _ in
            Button(model.preferences.language.resolved() == .chinese ? "确定" : "OK", role: .cancel) {}
        } message: { message in
            Text(model.text(message))
        }
    }

    private func recheck() {
        authorized = nil
        accessRevision += 1
    }

    private func authorize() {
        do { try model.chooseDiskRootAccess() }
        catch FileInfoError.invalidSelection { failure = .diskRootSelectionRequired }
        catch { failure = .directoryAccessChangeFailed }
    }
}
