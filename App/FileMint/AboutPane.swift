import AppKit
import FileMintCore
import SwiftUI

struct AboutPane: View {
    @EnvironmentObject private var model: PreferencesModel
    @EnvironmentObject private var updater: UpdateModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 16) {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable().frame(width: 72, height: 72)
                        .rotationEffect(.degrees(-6))
                        .shadow(color: FileMintStyle.shadow.opacity(0.16), radius: 5, y: 3)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("FileMint").font(.system(size: 27, weight: .bold)).tracking(-0.65)
                        Text("\(model.text(.version)) \(updater.currentVersion) (\(updater.buildNumber))")
                            .font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
                updateSection
                SettingsSection(title: model.preferences.language.resolved() == .chinese ? "制作人员" : "Credits") {
                    PreferenceRow(title: model.text(.copyright)) {
                        Text("© \(FileMintAbout.copyright)").textSelection(.enabled)
                    }
                    Divider()
                    PreferenceRow(title: model.text(.developers)) {
                        Text(FileMintAbout.developers.joined(separator: " · ")).textSelection(.enabled)
                    }
                    Divider()
                    PreferenceRow(title: model.text(.specialThanks), detail: model.text(.signingThanks)) {
                        Link(FileMintAbout.specialThanksName, destination: FileMintAbout.specialThanksURL)
                            .buttonStyle(.link)
                    }
                }
                SettingsSection(title: model.preferences.language.resolved() == .chinese ? "支持" : "Support") {
                    PreferenceRow(title: model.text(.userGuide), detail: model.text(.onlineGuideHint)) {
                        UserGuideLink(language: model.preferences.language).buttonStyle(.link)
                    }
                    Divider()
                    PreferenceRow(title: model.text(.projectPage)) {
                        HStack(spacing: 12) {
                            Link(model.text(.projectPage), destination: FileMintAbout.projectURL)
                            Link(model.text(.license), destination: FileMintAbout.licenseURL)
                            Link(model.text(.privacyPolicy), destination: FileMintAbout.privacyURL)
                        }.buttonStyle(.link)
                    }
                }
            }.padding(1).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var updateSection: some View {
        SettingsSection(title: model.text(.updates)) {
            Text(model.text(updater.statusKey))
                .font(.callout).foregroundStyle(updater.isFailure ? Color.red : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("updateStatus")
            if let update = updater.update {
                HStack(spacing: 8) {
                    Text("\(model.text(.availableVersion)) \(update.version.description)")
                    Text(ByteCountFormatter.string(fromByteCount: update.size, countStyle: .file))
                        .foregroundStyle(.secondary)
                }.font(.callout)
                UpdateSummaryView(notes: update.releaseNotes, language: model.preferences.language)
            }
            if updater.state == .downloading {
                HStack {
                    ProgressView(value: updater.progress).accessibilityLabel(model.text(.updateDownloading))
                    Text(updater.progress, format: .percent.precision(.fractionLength(0)))
                        .font(.caption.monospacedDigit()).frame(width: 38, alignment: .trailing)
                }
            } else if updater.isBusy {
                ProgressView().controlSize(.small)
                    .accessibilityLabel(model.text(updater.statusKey))
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { updateActions }
                VStack(alignment: .leading, spacing: 10) { updateActions }
            }
            if updater.update != nil {
                Text(model.text(.updateInstallHint)).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var updateActions: some View {
        Button(model.text(.checkForUpdates)) { updater.checkForUpdates() }.disabled(updater.isBusy)
        if updater.canCancel {
            Button(model.text(.cancel)) { updater.cancel() }
        } else if !updater.isBusy {
            if updater.canDownload {
                Button(model.text(.downloadUpdate)) { updater.downloadUpdate() }
                    .buttonStyle(MintButtonStyle(primary: true))
            }
        }
        if updater.state == .waitingToRestart {
            Button(model.text(.updateRestartNow)) { updater.retryInstallationRestart() }
        }
        Link(model.text(.releaseNotes), destination: updater.update?.releaseURL ?? FileMintAbout.releasesURL)
            .buttonStyle(.link)
    }

}

struct UpdateSummaryView: View {
    let notes: UpdateReleaseNotes?
    let language: AppLanguage

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(FileMintStrings.text(.updateSummary, language: language))
                .font(.callout.weight(.semibold)).accessibilityAddTraits(.isHeader)
            if let summary = notes?.summary(for: language) {
                Text(verbatim: summary.headline).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("update.summary.headline")
                ForEach(Array(summary.highlights.enumerated()), id: \.offset) { index, highlight in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("•").accessibilityHidden(true)
                        Text(verbatim: highlight).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("update.summary.highlight.\(index)")
                    }.font(.callout).foregroundStyle(.secondary)
                }
            } else {
                Text(FileMintStrings.text(.updateSummaryUnavailable, language: language))
                    .font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("update.summary.unavailable")
            }
        }.textSelection(.enabled).padding(.vertical, 4)
    }
}
