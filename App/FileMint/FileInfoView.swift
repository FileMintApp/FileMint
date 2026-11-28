import FileMintCore
import SwiftUI
import UniformTypeIdentifiers

struct FileInfoView: View {
    @Environment(\.fileMintPalette) private var palette
    @ObservedObject var model: FileInfoController
    @State private var pathExpanded = false
    @State private var comparisonExpanded = false
    private func text(_ key: FileInfoText) -> String { model.text(key) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    summary
                    Divider()
                    algorithm
                    results
                    DisclosureGroup(text(.comparison), isExpanded: $comparisonExpanded) {
                        VStack(alignment: .leading, spacing: 9) {
                            Text(text(.expected)).font(.callout)
                            TextField(text(.expected), text: $model.expectedChecksum)
                                .textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
                                .accessibilityIdentifier("fileInfo.expected")
                                .disabled(model.choice == .all || model.isWorking)
                            Label(comparisonText, systemImage: comparisonSymbol)
                                .font(.callout).foregroundStyle(comparisonColor)
                                .fixedSize(horizontal: false, vertical: true)
                        }.padding(.top, 10)
                    }.disabled(model.metadata?.canCalculate != true)
                }.padding(.horizontal, 25).padding(.vertical, 18).frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                if let feedback = model.feedback {
                    Text(text(feedback)).font(.callout).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("fileInfo.status")
                }
                HStack(spacing: 8) {
                    Spacer()
                    Button(text(.close)) { model.requestClose() }
                        .accessibilityIdentifier("fileInfo.close")
                    if model.isWorking {
                        Button(text(.cancel)) { model.cancel() }.disabled(model.isCancelling)
                            .accessibilityIdentifier("fileInfo.cancel")
                    } else {
                        Button(text(model.result == nil ? .calculate : .recalculate)) { model.calculate() }
                            .buttonStyle(MintButtonStyle(primary: true)).disabled(!model.canCalculate)
                            .accessibilityIdentifier("fileInfo.calculate")
                    }
                }
            }.padding(.horizontal, 22).padding(.vertical, 12).background(FileMintStyle.background)
        }.buttonStyle(MintButtonStyle()).foregroundStyle(FileMintStyle.ink).background(FileMintStyle.surface)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 15) {
                let symbol = model.metadata?.kind == .directory ? FileMintStyle.folderGlyph
                    : FileMintStyle.documentGlyph(model.selection?.source.pathExtension ?? "")
                Image(nsImage: symbol).resizable().scaledToFit().frame(width: 43, height: 47).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.selection?.source.lastPathComponent ?? text(.title))
                        .font(.system(size: 23, weight: .semibold)).tracking(-0.45).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("fileInfo.name")
                        .accessibilityAddTraits(.isHeader)
                    Text(typeDescription).font(.system(size: 12)).foregroundStyle(FileMintStyle.muted)
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                row(.size, model.metadata?.logicalSize.map {
                    "\(ByteCountFormatter.string(fromByteCount: $0, countStyle: .file)) (\($0) B)"
                } ?? text(.unavailable))
                row(.created, model.metadata?.createdAt.map(date) ?? text(.unavailable))
                row(.modified, model.metadata?.modifiedAt.map(date) ?? text(.unavailable))
            }.font(.system(size: 12))
            DisclosureGroup(text(.location), isExpanded: $pathExpanded) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(model.selection?.source.path ?? text(.unavailable))
                        .font(.system(size: 11, design: .monospaced)).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("fileInfo.path")
                    Button(text(.copyPath)) {
                        if let value = model.selection?.source.path { model.copy(value) }
                    }
                }.padding(.top, 8).frame(maxWidth: .infinity, alignment: .leading)
            }.font(.callout)
        }
    }

    private func row(_ label: FileInfoText, _ value: String) -> some View {
        GridRow(alignment: .top) {
            Text(text(label)).foregroundStyle(FileMintStyle.muted)
            Text(value).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var algorithm: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(model.language.resolved() == .chinese ? "文件校验" : "Checksum")
                    .font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Picker(text(.algorithm), selection: Binding(get: { model.choice }, set: { model.select($0) })) {
                    ForEach(FileDigestChoice.allCases, id: \.self) { value in
                        Text(text(value.title)).tag(value)
                    }
                }
                .settingsMenu(width: nil)
                .disabled(model.isWorking || model.metadata?.canCalculate != true)
                .accessibilityIdentifier("fileInfo.algorithm")
            }
            Label(text(model.choice.hint), systemImage: "info.circle")
                .font(.system(size: 12)).foregroundStyle(model.choice.includesLegacy
                    ? Color(nsColor: FileMintStyle.adaptive(0x805A16, 0xE2BB73)) : FileMintStyle.muted)
                .fixedSize(horizontal: false, vertical: true)
            if let reason = unsupportedReason {
                Text(text(reason)).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.isWorking {
                if let progress = model.progress {
                    ProgressView(value: Double(progress.bytesRead), total: Double(max(1, progress.totalBytes)))
                        .accessibilityLabel(text(.calculate))
                    Text("\(progress.bytesRead) / \(progress.totalBytes) B")
                        .font(.system(.callout, design: .monospaced))
                }
                Text(text(model.isCancelling ? .stopping : model.isPreparing ? .preparing : model.progress == nil ? .waiting : .reading)).font(.callout)
            } else if let result = model.result {
                ForEach(result.values, id: \.algorithm) { value in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(value.algorithm.rawValue).font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Button(text(.copy)) { model.copyResult(value.algorithm) }
                                .accessibilityLabel("\(text(.copy)) \(value.algorithm.rawValue)")
                        }
                        Text(value.hexadecimal).font(.system(.body, design: .monospaced))
                            .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel(value.hexadecimal)
                    }.mintSurface(padding: 11)
                }
                if model.choice == .all { Button(text(.copyAll)) { model.copyResult() } }
                Text(text(.readScope)).font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(text(.notCalculated)).font(.system(size: 12)).foregroundStyle(FileMintStyle.muted)
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(FileMintStyle.background, in: RoundedRectangle(cornerRadius: 7))
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func date(_ value: Date) -> String {
        value.formatted(.dateTime.locale(Locale(identifier: model.language.resolved() == .chinese ? "zh_CN" : "en_US"))
            .year().month().day().hour().minute().second())
    }
    private var typeDescription: String {
        if let identifier = model.metadata?.typeIdentifier, let type = UTType(identifier)?.localizedDescription { return type }
        guard let kind = model.metadata?.kind else { return text(.unavailable) }
        return text(kind == .directory ? .directory : kind == .file ? .file : .unsupported)
    }
    private var unsupportedReason: FileInfoText? {
        guard let metadata = model.metadata else { return nil }
        if metadata.isPlaceholder { return .placeholder }
        switch metadata.kind { case .file: return nil; case .directory: return .directoryHint; case .unsupported: return .unsupported }
    }
    private var comparisonText: String {
        let key: FileInfoText = switch model.comparison {
        case .empty: .emptyComparison; case .chooseSingleAlgorithm: .chooseSingle
        case .invalid: .invalidComparison; case .unavailable: .calculateFirst; case .match: .match; case .mismatch: .mismatch
        }
        return text(key)
    }
    private var comparisonSymbol: String {
        switch model.comparison { case .match: "checkmark.circle"; case .mismatch: "xmark.circle"; default: "info.circle" }
    }
    private var comparisonColor: Color {
        switch model.comparison {
        case .match: palette.strong
        case .mismatch, .invalid: Color(nsColor: FileMintStyle.adaptive(0xA44937, 0xF3AE99))
        default: FileMintStyle.muted
        }
    }
}
