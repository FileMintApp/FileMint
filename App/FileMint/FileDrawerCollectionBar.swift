import AppKit
import FileMintCore
import SwiftUI

struct FileDrawerCollectionBar: View {
    @ObservedObject var model: FileDrawerModel
    let width: CGFloat
    @Environment(\.fileMintPalette) private var palette

    var body: some View {
        let items = model.collection.items
        let compact = width < 420
        let count = model.text("Collection (\(items.count))", "收集区（\(items.count)）")
        let drag = model.text("Drag All", "整组拖出")
        let copy = model.text("Copy Here", "拷贝到此处")
        let clear = model.text("Clear Collection", "清空收集区")
        VStack(spacing: 5) {
            HStack(spacing: compact ? 5 : 10) {
                Button { model.collectionExpanded.toggle() } label: {
                    HStack(spacing: 4) {
                        Image(systemName: model.collectionExpanded ? "chevron.down" : "chevron.right")
                            .font(.caption)
                        Image(systemName: "tray.full")
                        Text(compact ? "\(items.count)" : count).monospacedDigit()
                    }
                    .foregroundStyle(palette.strong)
                }
                .accessibilityLabel(count).help(count).accessibilityIdentifier("drawer.collection.toggle")
                Spacer(minLength: 0)
                sortMenu
                HStack(spacing: 4) {
                    Image(systemName: "rectangle.stack")
                    if !compact { Text(drag) }
                }
                .padding(.horizontal, 6).frame(minHeight: 26)
                .background(palette.glow, in: Capsule())
                .foregroundStyle(palette.strong)
                .overlay(CollectionDragHandle(model: model))
                .accessibilityElement(children: .ignore).accessibilityLabel(drag)
                .accessibilityIdentifier("drawer.collection.drag")
                .help(model.text("Drag all items to another app as copies", "将全部收集项拖到其他 App，保留原件"))
                Button(action: model.copyCollectionHere) {
                    if compact { Image(systemName: "doc.on.doc").frame(width: 25, height: 26) }
                    else { Text(copy) }
                }
                .disabled(model.location == nil)
                .accessibilityLabel(copy).help(copy).accessibilityIdentifier("drawer.collection.copy")
                Button(action: model.clearCollection) {
                    Image(systemName: "xmark.circle").frame(width: 25, height: 26)
                }
                .accessibilityLabel(clear).help(clear).accessibilityIdentifier("drawer.collection.clear")
            }
            .lineLimit(1).font(.system(size: 12, weight: .medium))
            if model.collectionExpanded {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(items) { item in
                            HStack(spacing: 7) {
                                Image(systemName: item.entry.isDirectory ? "folder" : "doc")
                                    .foregroundStyle(palette.strong).frame(width: 18)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(verbatim: item.entry.name).font(.system(size: 12))
                                    Text(verbatim: item.directory.url.path)
                                        .font(.system(size: 11)).foregroundStyle(.secondary)
                                }
                                .lineLimit(1).truncationMode(.middle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .help(item.entry.url.path)
                                Button { model.removeCollected(item.id) } label: {
                                    Image(systemName: "minus.circle").frame(width: 25, height: 26)
                                }
                                .accessibilityLabel(model.text("Remove \(item.entry.name) from Collection",
                                                               "从收集区移除 \(item.entry.name)"))
                                .help(model.text("Remove from Collection", "从收集区移除"))
                            }.frame(height: 32)
                        }
                    }
                }.frame(height: CGFloat(min(3, items.count)) * 36)
            }
        }
        .buttonStyle(.borderless).padding(.vertical, 6).padding(.horizontal, compact ? 9 : 14)
        .disabled(!model.collectionAvailable)
    }

    private var sortMenu: some View {
        let title = model.text("Sort Collection", "收集区排序")
        let added = model.text("Order Added", "添加顺序")
        let name = model.text("Name", "名称")
        let kind = model.text("Kind (extension)", "类型（扩展名）")
        let current = switch model.collection.sort {
        case .added: added
        case .name: name
        case .kind: kind
        }
        return Menu {
            Picker(title, selection: Binding(get: { model.collection.sort }, set: model.sortCollection)) {
                Text(added).tag(FileDrawerCollectionSort.added)
                Text(name).tag(FileDrawerCollectionSort.name)
                Text(kind).tag(FileDrawerCollectionSort.kind)
            }.pickerStyle(.inline)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .foregroundStyle(model.collection.sort == .added ? FileMintStyle.muted : palette.strong)
                .frame(width: 25, height: 26)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .accessibilityLabel(title).accessibilityValue(current)
        .accessibilityIdentifier("drawer.collection.sort").help(title + " · " + current)
    }
}

private struct CollectionDragHandle: NSViewRepresentable {
    let model: FileDrawerModel

    func makeNSView(context: Context) -> FileDrawerCollectionSource {
        let view = FileDrawerCollectionSource()
        view.model = model
        return view
    }
    func updateNSView(_ view: FileDrawerCollectionSource, context: Context) {}
}

/// Both sources use native URL writers. Internal-only drags never publish URLs.
@MainActor
enum FileDrawerDrag {
    static let localType = NSPasteboard.PasteboardType("io.github.daigua.filemint.drawer-session")

    static func items(_ entries: [FileDrawerEntry], at point: NSPoint, exportable: Bool) -> [NSDraggingItem] {
        entries.map { entry in
            let drag: NSDraggingItem
            if exportable {
                drag = NSDraggingItem(pasteboardWriter: entry.url as NSURL)
            } else {
                let item = NSPasteboardItem()
                item.setString("move", forType: localType)
                drag = NSDraggingItem(pasteboardWriter: item)
            }
            let icon = entry.isDirectory ? NSImage(systemSymbolName: "folder.fill", accessibilityDescription: nil)
                : FileMintStyle.documentGlyph(entry.url.pathExtension)
            drag.setDraggingFrame(NSRect(x: point.x - 14, y: point.y - 14, width: 28, height: 28), contents: icon)
            return drag
        }
    }
}

/// The collection handle offers external copies only.
@MainActor
final class FileDrawerCollectionSource: NSView, NSDraggingSource {
    weak var model: FileDrawerModel?
    var dragDidBegin: ((Int) -> Void)?
    var dragDidEnd: ((Int, NSDragOperation) -> Void)?
    private var held: FileDrawerModel.Collection?
    private var pending: Task<Void, Never>?
    private var startPoint: NSPoint?

    // Finder or the receiving app is usually key when the pinned drawer is
    // picked up. The first gesture must reach the handle in that state.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        pending?.cancel()
        startPoint = event.locationInWindow
    }

    override func mouseUp(with event: NSEvent) {
        startPoint = nil
        pending?.cancel()
    }

    override func mouseDragged(with event: NSEvent) {
        let point = event.locationInWindow
        guard let model, let startPoint, held == nil, pending == nil,
              hypot(point.x - startPoint.x, point.y - startPoint.y) >= 3 else { return }
        self.startPoint = nil
        pending = Task {
            defer { pending = nil }
            guard let snapshot = await model.prepareCollectionDrag() else { return }
            // Mouse-up cancels this specific gesture, including while the
            // worker revalidates the selection. Do not poll global input.
            guard !Task.isCancelled, let window, window === model.window,
                  window.isVisible else {
                model.dragging = false
                return
            }
            held = snapshot
            let items = Self.dragItems(for: snapshot, at: convert(point, from: nil))
            let session = beginDraggingSession(with: items, event: event, source: self)
            session.draggingFormation = .pile
        }
    }

    static func dragItems(for snapshot: FileDrawerModel.Collection, at point: NSPoint) -> [NSDraggingItem] {
        FileDrawerDrag.items(snapshot.items.map(\.entry), at: point, exportable: true)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? .copy : []
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        dragDidBegin?(session.draggingSequenceNumber)
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        dragDidEnd?(session.draggingSequenceNumber, operation)
        held = nil
        startPoint = nil
        model?.dragging = false
    }
}
