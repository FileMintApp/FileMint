import AppKit
import FileMintCore
import SwiftUI

@MainActor
final class FavoriteQuickPanelController: NSObject, NSWindowDelegate {
    static let shared = FavoriteQuickPanelController()
    private var panel: NSPanel?

    func show(favorites: FavoriteLocationsModel = .shared,
              settings: PreferencesModel = .shared) {
        if let panel {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
            return
        }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 540, height: 360),
            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        panel.title = FavoriteText.title.text(settings.preferences.language)
        panel.contentMinSize = NSSize(width: 430, height: 320)
        panel.backgroundColor = FileMintStyle.backgroundNS
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: FavoriteQuickView(favorites: favorites, settings: settings).fileMintTheme())
        panel.center()
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() { panel?.close() }
    func windowWillClose(_ notification: Notification) { panel = nil }
}

private struct FavoriteQuickView: View {
    @Environment(\.fileMintPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var favorites: FavoriteLocationsModel
    @ObservedObject var settings: PreferencesModel
    @State private var query = ""
    @State private var selectedIndex = 0

    private var language: AppLanguage { settings.preferences.language }
    private var items: [FavoriteLocation] {
        guard query.isEmpty else { return favorites.catalog.search(query) }
        let quick = favorites.catalog.quickItems(pinnedLimit: 1_000, recentLimit: 1_000)
        let ids = Set(quick.map(\.id))
        return quick + favorites.catalog.items.filter { !ids.contains($0.id) }
    }
    private var selected: FavoriteLocation? {
        let visible = items
        return visible.indices.contains(selectedIndex) ? visible[selectedIndex] : visible.first
    }

    var body: some View {
        let visibleItems = items
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "star").foregroundStyle(palette.strong).accessibilityHidden(true)
                Text(FavoriteText.title.text(language)).font(.system(size: 17, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { FavoriteQuickPanelController.shared.close() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }.buttonStyle(.plain).keyboardShortcut(.cancelAction)
                    .accessibilityLabel(FavoriteText.cancel.text(language))
            }
            ScrollViewReader { proxy in
                QuickSearchInputField(text: $query, placeholder: FavoriteText.searchPlaceholder.text(language),
                    move: { offset in
                        guard !visibleItems.isEmpty else { return }
                        selectedIndex = max(0, min(visibleItems.count - 1, selectedIndex + offset))
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                            proxy.scrollTo(visibleItems[selectedIndex].id, anchor: .center)
                        }
                    }, submit: locateSelected,
                    cancel: { FavoriteQuickPanelController.shared.close() })
                    .frame(height: 27).accessibilityIdentifier("favorites.quickSearch")
                    .onChange(of: query) { _ in selectedIndex = 0 }
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                            Button { locate(item.id) } label: {
                                HStack(spacing: 11) {
                                    Image(nsImage: item.kind == .folder ? FileMintStyle.folderGlyph
                                          : FileMintStyle.documentGlyph(item.url.pathExtension))
                                        .resizable().scaledToFit().frame(width: 25, height: 25).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.name).font(.system(size: 12, weight: .medium))
                                            .lineLimit(1).truncationMode(.middle)
                                        Text((item.url.path as NSString).abbreviatingWithTildeInPath).font(.system(size: 11))
                                            .foregroundStyle(FileMintStyle.muted).lineLimit(1).truncationMode(.middle)
                                    }
                                    Spacer()
                                    if favorites.unavailableIDs.contains(item.id) {
                                        Label(FavoriteText.unavailable.text(language), systemImage: "exclamationmark.circle")
                                            .font(.caption).foregroundStyle(.orange)
                                    }
                                    if item.isPinned { Image(systemName: "star.fill").font(.caption).foregroundStyle(palette.accent) }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 11).padding(.vertical, 8)
                            // Position changes during search; only the catalog
                            // identity can safely key both row reuse and scrolling.
                            }.buttonStyle(MintSelectionRowStyle(selected: index == selectedIndex)).id(item.id)
                                .accessibilityAddTraits(index == selectedIndex ? .isSelected : [])
                                .contextMenu {
                                    Button(FavoriteText.relink.text(language)) {
                                        Task { await favorites.relink(item.id, language: language) }
                                    }
                                    if item.kind == .file {
                                        Button(FavoriteText.openFile.text(language)) {
                                            openFile(item.id)
                                        }
                                    }
                                }
                        }
                    }
                    if visibleItems.isEmpty {
                        Text(language.resolved() == .chinese ? "没有匹配的收藏" : "No matching favorites").font(.system(size: 12))
                            .foregroundStyle(FileMintStyle.muted).frame(maxWidth: .infinity).padding(.vertical, 24)
                    }
                }
            }
            if let message = favorites.message {
                Text(message).font(.caption).foregroundStyle(FileMintStyle.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack(spacing: 8) {
                Text("↑↓  ·  ↩  ·  esc").font(.caption.monospaced()).foregroundStyle(FileMintStyle.muted)
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                if let selected, selected.kind == .file {
                    Button(FavoriteText.openFile.text(language)) { openFile(selected.id) }
                        .buttonStyle(MintButtonStyle()).disabled(favorites.isBusy)
                }
                Button(FavoriteText.locate.text(language), action: locateSelected)
                    .buttonStyle(MintButtonStyle(primary: true)).disabled(selected == nil || favorites.isBusy)
            }
        }.padding(18).foregroundStyle(FileMintStyle.ink).background(FileMintStyle.surface)
    }

    private func locateSelected() {
        if let selected { locate(selected.id) }
    }

    private func openFile(_ id: UUID) {
        guard !favorites.isBusy else { return }
        Task {
            do {
                try await favorites.openFile(id)
                FavoriteQuickPanelController.shared.close()
            } catch { favorites.message = FavoriteText.locateFailed.text(language) }
        }
    }

    private func locate(_ id: UUID) {
        guard !favorites.isBusy else { return }
        Task {
            do {
                try await favorites.locate(id)
                FavoriteQuickPanelController.shared.close()
            } catch { favorites.message = FavoriteText.locateFailed.text(language) }
        }
    }
}

struct QuickSearchInputField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let move: (Int) -> Void
    let submit: () -> Void
    let cancel: () -> Void
    var onCreate: ((NSSearchField) -> Void)? = nil
    // Opt in only for the command palette; the favorite picker retains its
    // compact native field and the same editing/IME delegate.
    var paletteStyle = false
    var onAttach: ((NSSearchField) -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = QuickSearchNativeField()
        field.stringValue = text
        field.placeholderString = placeholder
        field.delegate = context.coordinator
        // Let AppKit's input context consume composition first. The shared action
        // also fires on clear, so its target accepts only a Return key event.
        field.target = context.coordinator
        field.action = #selector(Coordinator.submitFromReturn(_:))
        field.sendsWholeSearchString = true
        field.maximumRecents = 0
        if paletteStyle {
            field.isBezeled = false
            field.drawsBackground = false
            field.focusRingType = .none
            field.font = .systemFont(ofSize: 22, weight: .regular)
            (field.cell as? NSSearchFieldCell)?.searchButtonCell = nil
            field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        } else {
            MintFocusOutline.install(on: field)
        }
        if let onAttach {
            onCreate?(field)
            field.didAttach = onAttach
        } else if paletteStyle {
            // Hosted views can mount after the panel becomes key. Notify the
            // owner when the field actually belongs to its native window.
            field.didAttach = onCreate
        } else {
            onCreate?(field)
            Task { @MainActor [weak field] in
                await Task.yield()
                guard let field else { return }
                field.window?.makeFirstResponder(field)
            }
        }
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        if (field.currentEditor() as? NSTextView)?.hasMarkedText() != true, field.stringValue != text {
            field.stringValue = text
        }
        field.placeholderString = placeholder
        context.coordinator.parent = self
    }

    @MainActor
    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: QuickSearchInputField
        init(_ parent: QuickSearchInputField) { self.parent = parent }
        @objc func submitFromReturn(_ field: NSSearchField) {
            guard let event = NSApp.currentEvent,
                  event.type == .keyDown || event.type == .keyUp,
                  event.keyCode == 36 || event.keyCode == 76,
                  (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            parent.submit()
        }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField,
                  (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            parent.text = field.stringValue
        }
        func control(_ control: NSControl, textView: NSTextView,
                     doCommandBy commandSelector: Selector) -> Bool {
            guard !textView.hasMarkedText() else { return false }
            switch commandSelector {
            case #selector(NSResponder.moveDown(_:)):
                parent.move(1)
            case #selector(NSResponder.moveUp(_:)):
                parent.move(-1)
            case #selector(NSResponder.insertNewline(_:)):
                parent.submit()
            case #selector(NSResponder.cancelOperation(_:)):
                parent.cancel()
            default:
                return false
            }
            return true
        }
    }
}

private final class QuickSearchNativeField: NSSearchField {
    var didAttach: ((NSSearchField) -> Void)?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { didAttach?(self) }
    }
}
