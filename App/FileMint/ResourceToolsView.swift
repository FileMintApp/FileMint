import SwiftUI
import FileMintCore

@ViewBuilder
private func resourceToolIcon(_ tool: ResourceTool, size: CGFloat,
                              customization: MenuIconCustomization? = nil,
                              style: FinderMenuIconStyle = .colored) -> some View {
    if let image = FileToolAppearance.image(for: tool, size: size, customization: customization, style: style) {
        Image(nsImage: image).renderingMode(style == .systemMonochrome ? .template : .original)
            .resizable().interpolation(.high).scaledToFit().foregroundStyle(.primary)
    } else {
        Image(systemName: tool.symbol).font(.system(size: size, weight: .regular))
    }
}

struct ResourceToolsPane: View {
    var launchTool: (ResourceTool) -> Void = { FileOperationCoordinator.shared.chooseImages(for: $0) }
    @EnvironmentObject private var model: PreferencesModel
    @State private var expanded = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                FinderMenuSection(language: model.preferences.language) {
                    PreferenceRow(title: InterfaceText.menuEnabled.text(model.preferences.language),
                        detail: ResourceText.hint.text(model.preferences.language)) {
                        Toggle(InterfaceText.menuEnabled.text(model.preferences.language),
                            isOn: model.preferenceBinding(\.resourceTools.isEnabled))
                            .labelsHidden().toggleStyle(SmallSettingsSwitchStyle())
                            .accessibilityIdentifier("resourceTools.enabled")
                    }
                    Divider()
                    PreferenceRow(title: model.text(.resourceTools)) {
                        MenuIconControl(slot: .resourceTools, customization: model.menuIconBinding(for: .resourceTools),
                            language: model.preferences.language)
                    }
                    Divider()
                    DisclosureGroup(isExpanded: $expanded) {
                        VStack(spacing: 14) {
                            ForEach(ResourceTool.allCases) { tool in
                                if tool != ResourceTool.allCases.first { Divider() }
                                PreferenceRow(title: tool.title(model.preferences.language).replacingOccurrences(of: "…", with: ""),
                                    detail: tool.summary(model.preferences.language)) {
                                    HStack(spacing: 12) {
                                        MenuIconControl(slot: tool.menuIconSlot,
                                            customization: model.menuIconBinding(for: tool.menuIconSlot),
                                            language: model.preferences.language)
                                        Toggle(tool.title(model.preferences.language), isOn: Binding(
                                            get: { model.preferences.resourceTools.enabledTools.contains(tool) },
                                            set: { value in
                                                var tools = model.preferences.resourceTools.enabledTools
                                                if value { tools.insert(tool) } else { tools.remove(tool) }
                                                model.preferenceBinding(\.resourceTools.enabledTools).wrappedValue = tools
                                            })).labelsHidden().toggleStyle(SmallSettingsSwitchStyle())
                                            .accessibilityIdentifier("resourceTools.\(tool.rawValue)")
                                    }
                                }
                            }
                        }.padding(.top, 12).disabled(!model.preferences.resourceTools.isEnabled)
                            .saturation(model.preferences.resourceTools.isEnabled ? 1 : 0)
                            .opacity(model.preferences.resourceTools.isEnabled ? 1 : 0.5)
                    } label: {
                        Text(model.preferences.language.resolved() == .chinese
                            ? "Finder 中已启用 \(enabledCount) / \(ResourceTool.allCases.count) 项"
                            : "Enabled in Finder: \(enabledCount) / \(ResourceTool.allCases.count)")
                            .font(.callout)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    SettingsSectionTitle(title: InterfaceText.useTools.text(model.preferences.language))
                    let outline = RoundedRectangle(cornerRadius: FileMintStyle.radius, style: .continuous)
                    VStack(spacing: 0) {
                        ForEach(ResourceTool.allCases) { tool in
                            if tool != ResourceTool.allCases.first { Divider() }
                            ResourceToolRow(tool: tool, language: model.preferences.language,
                                customization: model.preferences.menuIcons[tool.menuIconSlot.rawValue]) { launchTool(tool) }
                        }
                    }
                    .clipShape(outline)
                    .mintContainer()
                }
                Label(model.preferences.language.resolved() == .chinese
                    ? "图片在这台 Mac 上处理，原文件保留。" : "Images are processed on this Mac. Originals are preserved.",
                    systemImage: "checkmark.shield")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(1)
        }
    }
    private var enabledCount: Int {
        model.preferences.resourceTools.isEnabled ? model.preferences.resourceTools.enabledTools.count : 0
    }
}

private struct ResourceToolRow: View {
    @Environment(\.finderMenuIconStyle) private var iconStyle
    let tool: ResourceTool
    let language: AppLanguage
    let customization: MenuIconCustomization?
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 11) {
                resourceToolIcon(tool, size: 21, customization: customization, style: iconStyle)
                    .frame(width: 24, height: 24).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(tool.title(language).replacingOccurrences(of: "…", with: "")).font(.system(size: 13, weight: .medium))
                    Text(tool.summary(language)).font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "arrow.up.right").font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
                    .accessibilityHidden(true)
            }.padding(.horizontal, 14).padding(.vertical, 9).frame(maxWidth: .infinity, minHeight: 49, alignment: .leading)
                .contentShape(Rectangle())
        }.buttonStyle(ResourceToolRowStyle()).accessibilityIdentifier("resource.launch.\(tool.rawValue)")
    }
}

private struct ResourceToolRowStyle: ButtonStyle {
    @Environment(\.isFocused) private var focused
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(hovering || configuration.isPressed ? FileMintStyle.soft : Color.clear, in: Rectangle())
            .overlay(MintSelectionOutline(selected: false, focused: focused, radius: 0))
            .onHover { hovering = $0 }
    }
}

struct ResourceToolsView: View {
    @Environment(\.fileMintPalette) private var palette
    @ObservedObject var model: ResourceToolsController
    @State private var details = false
    @State private var editingPreset = false
    @State private var deletingPreset: ImageExportPreset?
    private func text(_ key: ResourceText) -> String { key.text(model.language) }
    private func label(_ key: InterfaceText) -> String { key.text(model.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MintPanelHeading(title: model.tool.title(model.language).replacingOccurrences(of: "…", with: ""),
                subtitle: model.tool.summary(model.language), symbol: model.tool.symbol)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.vertical, 20)
                .background(MintCanvas(base: FileMintStyle.surface))
            Divider()
            HStack(spacing: 0) {
                preview.frame(maxWidth: .infinity, maxHeight: .infinity)
                FileMintStyle.line.frame(width: 0.7)
                inspector.frame(width: model.tool == .ocr || model.tool.isImageExport ? 305 : 265)
            }
            .background(FileMintStyle.surface)
            if let message = model.message {
                Text(message).font(.system(size: 11)).foregroundStyle(model.result?.failure == nil ? Color.secondary : Color.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20).padding(.vertical, 8)
            }
            Divider()
            footer.padding(.horizontal, 20).padding(.vertical, 12).background(FileMintStyle.background)
        }.foregroundStyle(FileMintStyle.ink).background(FileMintStyle.background)
            .frame(minWidth: 800, minHeight: 530)
    }

    private var preview: some View {
        let image = model.selectedInput.flatMap { model.thumbnails[$0.url] }
        let usesTransparency = model.tool == .icons || model.tool == .stitch
            || image?.representations.contains { ($0 as? NSBitmapImageRep)?.hasAlpha == true } == true
        return VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                ZStack {
                    if usesTransparency {
                        TransparencyGrid()
                    }
                    if model.tool == .stitch {
                        stitchPreview(size: proxy.size)
                    } else if let input = model.selectedInput, let image {
                        Image(nsImage: image).resizable().scaledToFit()
                            .frame(width: model.tool == .icons ? max(1, min(210, proxy.size.width - 38)) : max(1, proxy.size.width - 38),
                                   height: max(1, proxy.size.height - 38))
                            .accessibilityLabel(input.url.lastPathComponent)
                    } else {
                        VStack(spacing: 9) {
                            Image(systemName: "photo").font(.system(size: 27))
                            Text(label(.previewMissing)).font(.system(size: 11))
                        }.foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }.frame(minHeight: 150)
                .background(FileMintStyle.surface, in: RoundedRectangle(cornerRadius: 7))
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(FileMintStyle.line, lineWidth: 0.7)
                    .allowsHitTesting(false))
            HStack {
                Text(model.selectedInput?.url.lastPathComponent ?? text(.selected))
                    .font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle)
                Spacer()
                if model.isPreparing { ProgressView().controlSize(.mini) }
                if let input = model.selectedInput, let size = model.dimensions[input.url] {
                    Text("\(size.width.formatted()) × \(size.height.formatted()) px")
                        .font(.system(size: 10, design: .monospaced)).foregroundStyle(FileMintStyle.muted)
                }
            }
            if let input = model.selectedInput, let failure = model.result?.failures[input.url] {
                Text(failure.message(model.language)).font(.caption).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack(spacing: 10) {
                ScrollView(.horizontal) {
                    HStack(spacing: 7) {
                    ForEach(Array(model.inputs.enumerated()), id: \.element.url) { index, input in
                        Button { model.select(index) } label: {
                            ZStack {
                                if let image = model.thumbnails[input.url] {
                                    Image(nsImage: image).resizable().scaledToFit()
                                } else { Image(systemName: "photo").foregroundStyle(.secondary) }
                            }.frame(width: 42, height: 32).padding(3)
                                .background(FileMintStyle.surface, in: RoundedRectangle(cornerRadius: 5))
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(
                                    model.selectedIndex == index ? palette.accent : Color.clear, lineWidth: 1))
                                .overlay(alignment: .topTrailing) {
                                    if model.result?.failures[input.url] != nil {
                                        Image(systemName: "exclamationmark.circle.fill").foregroundStyle(.red)
                                            .background(.white, in: Circle())
                                    }
                                }
                        }.buttonStyle(.plain).accessibilityLabel(input.url.lastPathComponent)
                            .accessibilityValue(model.result?.failures[input.url]?.message(model.language) ?? "")
                            .accessibilityAddTraits(model.selectedIndex == index ? .isSelected : [])
                    }
                    }.padding(1)
                }.scrollIndicators(.hidden).frame(height: 42)
                Text("\(text(.selected)) · \(model.inputs.count.formatted())")
                    .font(.system(size: 11)).foregroundStyle(FileMintStyle.muted)
            }
            if model.tool == .stitch {
                HStack {
                    Spacer()
                    Button { model.move(model.selectedIndex, by: -1) } label: { Image(systemName: "arrow.left") }
                        .disabled(model.selectedIndex == 0).help(text(.moveUp)).accessibilityLabel(text(.moveUp))
                    Button { model.move(model.selectedIndex, by: 1) } label: { Image(systemName: "arrow.right") }
                        .disabled(model.selectedIndex + 1 >= model.inputs.count).help(text(.moveDown)).accessibilityLabel(text(.moveDown))
                }.disabled(model.isRunning || model.result != nil).controlSize(.small)
            }
        }.padding(.horizontal, 20).padding(.vertical, 15).background(FileMintStyle.background)
    }

    private func stitchPreview(size: CGSize) -> some View {
        let shown = Array(model.inputs.prefix(20))
        let dimensions = shown.compactMap { model.dimensions[$0.url] }
        let layout = dimensions.count == shown.count
            ? try? ImageStitchLayout(inputs: dimensions, edge: model.options.stitchEdge, horizontal: model.options.horizontal) : nil
        return Canvas { context, canvas in
            guard let layout else { return }
            let factor = min((canvas.width - 24) / CGFloat(layout.canvas.width),
                             (canvas.height - 24) / CGFloat(layout.canvas.height))
            let origin = CGPoint(x: (canvas.width - CGFloat(layout.canvas.width) * factor) / 2,
                                 y: (canvas.height - CGFloat(layout.canvas.height) * factor) / 2)
            var offset: CGFloat = 0
            for (index, input) in shown.enumerated() {
                let part = layout.sizes[index]
                let rect = CGRect(x: origin.x + (model.options.horizontal ? offset : 0),
                                  y: origin.y + (model.options.horizontal ? 0 : offset),
                                  width: CGFloat(part.width) * factor, height: CGFloat(part.height) * factor)
                if let image = model.thumbnails[input.url] { context.draw(Image(nsImage: image), in: rect) }
                else { context.fill(Path(rect), with: .color(FileMintStyle.line)) }
                offset += (model.options.horizontal ? rect.width : rect.height)
            }
        }.overlay(alignment: .bottom) {
            if model.inputs.count > 20 { Text(text(.previewHint)).font(.system(size: 10)).padding(8).background(FileMintStyle.surface) }
            else if layout == nil && !model.isPreparing {
                Text(ResourceError.dimensionsTooLarge.message(model.language)).font(.system(size: 11))
                    .foregroundStyle(.secondary).padding(12)
            }
        }
    }

    private var inspector: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if model.result != nil && model.tool.isImageExport {
                    resultSummary
                    Divider()
                }
                if model.tool == .ocr { ocrResult }
                else {
                    if model.previous?.hasPartialSizes == true {
                        Text(text(.partialSizes)).font(.caption).foregroundStyle(.secondary)
                    }
                    if model.tool.isImageExport && model.result == nil {
                        presetMenu.disabled(model.isRunning || model.previous?.hasPartialSizes == true)
                    }
                    options.disabled(model.isRunning || model.result != nil || model.previous?.hasPartialSizes == true)
                    VStack(alignment: .leading, spacing: 9) {
                        inspectorLabel(text(.output))
                        Button { model.chooseDestination() } label: {
                            HStack {
                                Image(systemName: "folder")
                                Text(model.destination?.lastPathComponent ?? text(.sourceFolder)).lineLimit(1)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.down").font(.system(size: 9))
                            }
                        }.buttonStyle(MintButtonStyle()).disabled(model.isRunning || (model.result != nil && !model.canRetryMetadata))
                        if let destination = model.destination {
                            Text(destination.path).lineLimit(2).truncationMode(.middle).textSelection(.enabled)
                                .font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                    }
                }
                Divider()
                DisclosureGroup(label(.more), isExpanded: $details) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(text(.limits))
                        Text(text(model.tool == .ocr ? .accuracyHint :
                            model.tool == .removeMetadata ? .metadataDetail : .originalHint))
                    }.font(.system(size: 10)).foregroundStyle(.secondary).padding(.top, 8)
                }.font(.system(size: 11))
                if !model.tool.isImageExport { resultSummary }
            }.padding(18)
        }
    }

    @ViewBuilder private var resultSummary: some View {
        if let result = model.result {
            let status: ResourceText = result.cancelled ? .cancelled :
                result.failure != nil && result.failures.isEmpty ? .failed : .completed
            Text("\(text(status)) · \(result.completed)/\(model.inputs.count)")
                .font(.system(size: 11, weight: .medium)).fixedSize(horizontal: false, vertical: true)
            if model.canEditOptions {
                Button(text(result.hasPartialSizes ? .chooseFolder : model.tool.isImageExport ? .adjustRetry : .editOptions)) {
                    if !result.hasPartialSizes || model.chooseDestination() { model.editOptions() }
                }.buttonStyle(MintButtonStyle()).accessibilityIdentifier("resource.adjustRetry")
            }
            if !result.failures.isEmpty {
                Text(String(format: text(.failedCount), result.failures.count)).font(.caption).foregroundStyle(.red)
                ForEach(model.inputs.indices, id: \.self) { index in
                    let input = model.inputs[index]
                    if let issue = result.failures[input.url] {
                        Button { model.select(index) } label: {
                            Text(input.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        }.buttonStyle(.link).help(issue.message(model.language))
                    }
                }
            }
            if model.tool == .compress, result.compressions.count > 1 {
                let total = result.compressions.reduce(Int64(0)) { $0 + $1.outputBytes }
                Text("\(text(.batchSize)) · \(total.formatted()) B").font(.caption).monospacedDigit()
            }
            if model.tool == .compress,
               let compression = result.compressions.first(where: { $0.source == model.selectedInput?.url }) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(text(.originalSize)): \(ByteCountFormatter.string(fromByteCount: compression.originalBytes, countStyle: .file))")
                    Text("\(text(.compressedSize)): \(ByteCountFormatter.string(fromByteCount: compression.outputBytes, countStyle: .file))")
                    Text("\(text(.sizeChange)): \(compression.changeFraction.formatted(.percent.precision(.fractionLength(1)).sign(strategy: .always(includingZero: true))))")
                }.font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .help("\(compression.originalBytes) B → \(compression.outputBytes) B")
            }
            if model.tool == .resize && model.options.resizeEdges.count > 1 {
                Text(String(format: text(.exportedCount), result.outputs.count))
                    .font(.system(size: 12, weight: .medium)).monospacedDigit()
            }
        }
    }

    private func inspectorLabel(_ value: String) -> some View {
        Text(value).font(.system(size: 12, weight: .semibold)).foregroundStyle(FileMintStyle.ink)
    }

    @ViewBuilder private var options: some View {
        if model.tool == .convert || model.tool == .resize || model.tool == .icons {
            VStack(alignment: .leading, spacing: 10) {
                inspectorLabel(text(.format))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                    ForEach(model.formats) { format in
                        Button { model.options.format = format } label: {
                            Text(format == .pngSet ? text(.pngSet) : format.rawValue.uppercased())
                                .font(.system(size: 11)).frame(maxWidth: .infinity).padding(.vertical, 9)
                                .background(model.options.format == format ? palette.selection : FileMintStyle.background,
                                            in: RoundedRectangle(cornerRadius: 6))
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(
                                    model.options.format == format ? palette.accent : FileMintStyle.line, lineWidth: 0.7))
                        }.buttonStyle(.plain).accessibilityAddTraits(model.options.format == format ? .isSelected : [])
                    }
                }
                if model.options.format == .jpeg { Text(text(.whiteBackground)).font(.system(size: 10)).foregroundStyle(.secondary) }
            }
        }
        if model.tool == .compress {
            Picker(text(.sizeMode), selection: $model.usesLimit) {
                Text(text(.standard)).tag(false)
                Text(text(.cappedJPEG)).tag(true)
            }.pickerStyle(.segmented).labelsHidden().accessibilityIdentifier("resource.compressMode")
            if model.usesLimit { limitOptions }
        }
        if (model.tool == .compress && !model.usesLimit) || ((model.tool == .convert || model.tool == .resize) && model.options.format.isLossy) {
            VStack(spacing: 8) {
                HStack {
                    inspectorLabel(text(.quality)); Spacer()
                    Text(model.options.quality, format: .percent.precision(.fractionLength(0))).font(.system(size: 11)).monospacedDigit()
                }
                Slider(value: $model.options.quality, in: 0.1...1, step: 0.05).accessibilityLabel(text(.quality))
            }
        }
        if model.tool == .compress && !model.usesLimit { Text(text(.compressHint)).font(.system(size: 10)).foregroundStyle(.secondary) }
        if model.tool == .resize { resizeOptions }
        if model.tool == .icons { Text(text(.iconHint)).font(.system(size: 10)).foregroundStyle(.secondary) }
        if model.tool == .removeMetadata { Text(text(.metadataHint)).font(.system(size: 11)).foregroundStyle(.secondary) }
        if model.tool == .stitch {
            VStack(alignment: .leading, spacing: 10) {
                inspectorLabel(text(.direction))
                Picker(text(.direction), selection: $model.options.horizontal) {
                    Text(text(.vertical)).tag(false); Text(text(.horizontal)).tag(true)
                }.pickerStyle(.segmented).labelsHidden()
                inspectorLabel(label(model.options.horizontal ? .pixelHeight : .pixelWidth))
                TextField(label(.outputSize), value: $model.options.stitchEdge, format: .number.grouping(.never))
            }
        }
    }

    private var limitOptions: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                inspectorLabel(text(.cap))
                Spacer()
                TextField("500", text: $model.capText).frame(width: 78).monospacedDigit()
                    .accessibilityLabel(text(.cap)).accessibilityIdentifier("resource.limitKB")
            }
            HStack {
                ForEach([500, 1000, 2000], id: \.self) { kb in
                    Button(kb == 500 ? "500 KB" : "\(kb / 1000) MB") { model.capText = String(kb) }
                        .controlSize(.small)
                }
            }
            HStack {
                inspectorLabel(text(.floor))
                Spacer()
                Text("\(model.options.jpegLimit?.minimumQuality ?? 40)%").monospacedDigit()
            }
            Slider(value: Binding(get: { Double(model.options.jpegLimit?.minimumQuality ?? 40) },
                                  set: { model.options.jpegLimit?.minimumQuality = Int($0.rounded()) }),
                   in: 10...100, step: 1).accessibilityLabel(text(.floor))
            HStack {
                inspectorLabel(text(.optionalEdge))
                Spacer()
                TextField("", text: $model.edgeText).frame(width: 78).monospacedDigit()
                    .accessibilityLabel(text(.optionalEdge)).accessibilityIdentifier("resource.limitEdge")
            }
            Text(text(model.invalidLimit ? .invalidCap : .capHint)).font(.caption)
                .foregroundStyle(model.invalidLimit ? Color.red : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var presetMenu: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Menu(text(.presets)) {
                    ForEach(model.presets) { preset in
                        Button(preset.name) { model.apply(preset) }
                    }
                    Divider()
                    Menu(FileMintStrings.text(.remove, language: model.language)) {
                        ForEach(model.presets) { preset in
                            Button(preset.name) { deletingPreset = preset }
                        }
                    }
                }.disabled(model.presets.isEmpty).accessibilityIdentifier("resource.presets")
                Button(text(.savePreset)) { editingPreset = true }
                    .disabled(model.invalidLimit || model.resizeError == .invalidOptions || model.presetError == .presetUnavailable)
                    .accessibilityIdentifier("resource.savePreset")
            }
            if let key = model.presetError { Text(text(key)).font(.caption).foregroundStyle(.red) }
        }
        .sheet(isPresented: $editingPreset) { ExportPresetEditor(model: model) }
        .alert(text(.deletePreset), isPresented: Binding(get: { deletingPreset != nil },
            set: { if !$0 { deletingPreset = nil } }), presenting: deletingPreset) { preset in
            Button(FileMintStrings.text(.remove, language: model.language), role: .destructive) {
                model.deletePreset(preset)
            }
            Button(text(.cancel), role: .cancel) {}
        } message: { preset in Text(preset.name) }
    }

    private var resizeOptions: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                inspectorLabel(text(.longestEdge))
                Spacer(minLength: 4)
                Menu(text(.sizeSets)) {
                    sizeSet(.webSizes, "480, 960, 1920")
                    sizeSet(.thumbnailSizes, "160, 320, 640")
                    sizeSet(.singleSize, "1920")
                }
                .menuStyle(.borderlessButton).fixedSize()
                .accessibilityIdentifier("resource.resizeSets")
            }
            TextField(text(.longestEdge), text: $model.resizeText)
                .monospacedDigit().accessibilityIdentifier("resource.resizeEdges")
            if let error = model.resizeError {
                Text(error == .invalidOptions ? text(.invalidSizes) : error.message(model.language))
                    .font(.caption).foregroundStyle(.red)
            } else {
                Text(text(.sizeHint)).font(.caption).foregroundStyle(.secondary)
                if let edges = model.resizePreview {
                    Text(text(.selectedEdges)).font(.caption).foregroundStyle(.secondary)
                    Text(edges.map(String.init).joined(separator: " · ") + " px")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .accessibilityIdentifier("resource.resizePreview")
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func sizeSet(_ title: ResourceText, _ sizes: String) -> some View {
        Button(text(title) + " · " + sizes + " px") { model.resizeText = sizes }
    }

    private var ocrResult: some View {
        VStack(alignment: .leading, spacing: 12) {
            inspectorLabel(label(.textResult))
            if model.result != nil {
                if model.hasText || model.editedText != nil {
                    PlainTextEditor(text: Binding(get: { model.text }, set: { model.setEditedText($0) }), label: label(.textResult))
                        .font(.system(size: 12)).frame(minHeight: 245)
                        .clipShape(RoundedRectangle(cornerRadius: 7))
                    Button(text(.copyText)) { model.copyText() }.buttonStyle(MintButtonStyle()).disabled(model.isRunning || !model.hasText)
                } else { Text(text(.noText)).font(.system(size: 12)).foregroundStyle(.secondary) }
            } else {
                Text(text(.ocrHint)).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                if model.isRunning {
                    ProgressView(value: Double(model.completed), total: Double(max(1, model.inputs.count))).frame(width: 160)
                    Text(model.isCancelling ? text(.cancelling) : "\(text(.working)) \(model.completed)/\(model.inputs.count)")
                } else if let remaining = (model.previous ?? model.result)?.unfinished, !remaining.isEmpty {
                    Text(String(format: text(.retryReady), remaining.count))
                } else {
                    Label(label(.keepOriginal), systemImage: "checkmark.shield").foregroundStyle(FileMintStyle.muted)
                }
            }.font(.system(size: 11)).foregroundStyle(.secondary)
            Spacer()
            Button(text(model.isRunning ? .cancel : .close)) { model.cancel() }.keyboardShortcut(.cancelAction)
                .buttonStyle(MintButtonStyle()).disabled(model.isCancelling || model.isSavingText)
            if let result = model.result, model.canEditOptions, model.tool.isImageExport {
                Button(text(result.unfinished.count == result.failures.count ? .retryFailed : .remaining)) {
                    model.editOptions()
                    model.run()
                }.buttonStyle(MintButtonStyle(primary: true)).disabled(model.isPreparing)
                    .accessibilityIdentifier("resource.retryFailed")
            }
            if model.canRetryMetadata {
                Button(FileMintStrings.text(.retry, language: model.language)) { model.run() }
                    .buttonStyle(MintButtonStyle(primary: true))
                    .accessibilityIdentifier("resource.retryMetadata")
            } else if model.result == nil && model.tool != .removeMetadata {
                Button(model.previous != nil ? text(.remaining) : model.tool == .ocr
                    ? model.tool.title(model.language).replacingOccurrences(of: "…", with: "") : label(.start)) { model.run() }
                    .keyboardShortcut(.defaultAction).buttonStyle(MintButtonStyle(primary: true))
                    .disabled(model.isRunning || model.isPreparing || model.inputs.isEmpty || model.resizeError != nil || model.invalidLimit)
            } else if model.tool == .ocr && model.hasText {
                Button(text(.saveText)) { model.saveText() }.buttonStyle(MintButtonStyle(primary: true)).disabled(model.isRunning)
            } else if model.result?.canRevealOutputs == true {
                Button(text(.showOutputs)) { model.showOutputs() }.buttonStyle(MintButtonStyle(primary: true))
            }
        }
    }
}

private struct ExportPresetEditor: View {
    @ObservedObject var model: ResourceToolsController
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var confirm = false
    @State private var showError = false

    private func save(replacing: Bool) {
        if model.savePreset(name, replacing: replacing) { dismiss() }
        else { showError = true }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(ResourceText.presetName.text(model.language)).font(.headline)
            TextField(ResourceText.presetName.text(model.language), text: $name)
            if showError, let key = model.presetError {
                Text(key.text(model.language)).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button(ResourceText.cancel.text(model.language)) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(FileMintStrings.text(.save, language: model.language)) {
                    let candidate = try? ImageExportPreset(name: name, tool: model.tool, options: model.options)
                    if model.presets.contains(where: { $0.id == candidate?.id }) { confirm = true }
                    else { save(replacing: false) }
                }.keyboardShortcut(.defaultAction).disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.frame(width: 320).padding(22)
        .alert(ResourceText.overwritePreset.text(model.language), isPresented: $confirm) {
            Button(FileMintStrings.text(.replace, language: model.language), role: .destructive) { save(replacing: true) }
            Button(ResourceText.cancel.text(model.language), role: .cancel) {}
        } message: { Text(name) }
    }
}

private struct TransparencyGrid: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(FileMintStyle.surface))
            for row in 0...Int(size.height / 12) {
                for column in 0...Int(size.width / 12) where (row + column).isMultiple(of: 2) {
                    context.fill(Path(CGRect(x: column * 12, y: row * 12, width: 12, height: 12)),
                                 with: .color(FileMintStyle.soft))
                }
            }
        }.accessibilityHidden(true)
    }
}
