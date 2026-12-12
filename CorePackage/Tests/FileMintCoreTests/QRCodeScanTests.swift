import FileMintCore
import Foundation
import Testing

@Suite("Scan QR Code in File & Folder Tools")
struct QRCodeScanTests {
    @Test("the opt-in switch, placement and icon survive reload independently")
    func preferences() throws {
        #expect(!FileToolsPreferences().scanQRCode)
        for json in [#"{"copyNames":false}"#, #"{"copyNames":false,"scanQRCode":"yes"}"#] {
            let old = try JSONDecoder().decode(FileToolsPreferences.self, from: Data(json.utf8))
            #expect(!old.scanQRCode && !old.copyNames)
        }
        var tools = FileToolsPreferences()
        tools.setEnabled(true, for: .scanQRCode)
        tools.mainMenuTools = [.scanQRCode]
        var saved = try JSONDecoder().decode(FileToolsPreferences.self, from: JSONEncoder().encode(tools))
        #expect(saved.isToolEnabled(.scanQRCode) && !saved.allows(.scanQRCode))
        saved.isEnabled = true
        let layout = FileToolsMenuLayout(tools: [.scanQRCode], hasMoveDestination: false, preferences: saved)
        #expect(layout.main == [.scanQRCode] && !layout.showsSubmenu)
        #expect(FileTool.scanQRCode.menuIconSlot.defaultSymbolName == "qrcode.viewfinder")
        #expect(FileMintStrings.text(FileTool.scanQRCode.title, language: .chinese) == "扫描二维码")
        #expect(FileMintStrings.text(FileTool.scanQRCode.title, language: .english) == "Scan QR Code")
    }

    @Test("only complete image selections in the file tools scope get the action")
    func menuAndTicket() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.resolvingSymlinksInPath().appendingPathComponent(UUID().uuidString)
        try manager.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: root) }
        let first = root.appendingPathComponent("二维码.PNG"), second = root.appendingPathComponent("another.jpeg")
        let other = root.appendingPathComponent("readme.txt"), link = root.appendingPathComponent("link.png")
        let folder = root.appendingPathComponent("folder.png")
        for file in [first, second, other] { try Data("metadata only".utf8).write(to: file) }
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        try manager.createSymbolicLink(at: link, withDestinationURL: first)
        var settings = FileMintPreferences.default
        settings.monitoredFolderURLs = [root]
        settings.fileTools.isEnabled = true
        func offered(_ files: [URL], item: Bool = true) -> Bool {
            FileToolsPolicy.availableTools(selection: files, isItemMenu: item, preferences: settings).contains(.scanQRCode)
        }
        #expect(!offered([first]))
        settings.fileTools.scanQRCode = true
        #expect(!settings.resourceTools.isEnabled && offered([first]) && offered([second, first]))
        #expect(!offered([first], item: false))
        #expect(!FileToolsPolicy.availableTools(target: .directory(root), preferences: settings).contains(.scanQRCode))
        for urls in [[], [other], [first, other], [link], [first, first], [folder], [URL(string: "file://host/a.png")!]] {
            #expect(!offered(urls))
            #expect(throws: FileInfoError.invalidSelection) { try QRCodeScanPolicy.capture(urls) }
        }
        let tooMany = (0...100).map { root.appendingPathComponent("\($0).jpg") }
        #expect(!QRCodeScanPolicy.isEnabled(for: tooMany, preferences: settings))
        let urls = [second, first]
        let actions = FileToolsPolicy.menuActions(directory: root, selection: urls, isItemMenu: true,
                                                  isContainer: false, preferences: settings)
        let action = try #require(actions.first { $0.tool == .scanQRCode })
        let items = try QRCodeScanPolicy.capture(action.selection)
        #expect(items.map(\.source) == urls)
        let request = FileOperationRequest.scanQRCode(items)
        let tickets = FileOperationTicketStore(directory: root.appendingPathComponent("tickets"))
        let now = Date()
        let url = try tickets.enqueue(request, now: now)
        #expect(url.host == "scan-qr-code" && FileOperationTicketStore.isScanQRCodeURL(url))
        #expect(try tickets.consume(url, now: now) == request)
        #expect(try tickets.consume(url, now: now) == nil)
        let expired = try tickets.enqueue(request, now: now)
        #expect(try tickets.consume(expired, now: now.addingTimeInterval(61)) == nil)
        let crossed = try tickets.enqueue(request, now: now)
        let wrong = try #require(URL(string: crossed.absoluteString.replacingOccurrences(of: "scan-qr-code", with: "move")))
        #expect(try tickets.consume(wrong, now: now) == nil)
        #expect(try tickets.consume(URL(string: "filemint://scan-qr-code?path=/sample.png")!) == nil)
        settings.monitoredFolderURLs = []
        #expect(!offered(urls) && !QRCodeScanPolicy.isEnabled(for: urls, preferences: settings))
    }
}
