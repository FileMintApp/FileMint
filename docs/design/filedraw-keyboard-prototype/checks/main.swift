import Foundation
import PDFKit
import Darwin

private enum CheckFailure: Error { case unexpectedlySucceeded }

private func rejects(_ operation: () throws -> Void) throws {
    do { try operation() }
    catch { return }
    throw CheckFailure.unexpectedlySucceeded
}

let scratch = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let fm = FileManager.default
let initial = try makeSamples(in: scratch)
let browser = SampleBrowser(items: initial)
precondition(browser.isAtRoot && browser.locationTitle == "下载")
precondition(browser.items.map(\.url.lastPathComponent) == ["报价-C.pdf", "报价归档", "报价-B.pdf", "报价-A.pdf"])
precondition(browser.items.map(\.time) == ["10:42", "10:38", "10:31", "09:15"])
let rootURL = try browser.currentDirectoryURL()
precondition(rootURL == initial[0].url.deletingLastPathComponent())
precondition(browser.items.map(\.modified) == browser.items.map(\.modified).sorted(by: >))
for (item, clause) in zip([initial[0], initial[2], initial[3]], ["不含运费", "含运费", "旧报价"]) {
    let pdf = try PDFDocument(data: item.previewData())
    precondition(pdf?.pageCount == 2 && pdf?.page(at: 0)?.string?.contains(clause) == true)
}
try rejects { _ = try makeSamples(in: scratch) }
let file = initial[0], archive = initial[1]
let orderedPaths = try browser.pathsForCopying([initial[2], file])
precondition(orderedPaths == initial[2].url.path + "\n" + file.url.path)
for name in ["", ".", "..", "../escaped.pdf", "bad:name", "bad\nname", " trailing ", initial[2].url.lastPathComponent] {
    try rejects { _ = try browser.rename(file, to: name) }
}
try rejects { try browser.enter(file) }
let renamed = try browser.rename(file, to: "本轮报价.pdf")
precondition(!fm.fileExists(atPath: file.url.path) && fm.fileExists(atPath: renamed.url.path))
try rejects { _ = try browser.rename(file, to: "过期选区.pdf") }

let newArchive = try browser.rename(archive, to: "历史记录")
try browser.enter(newArchive)
precondition(!browser.isAtRoot && browser.locationTitle.contains("历史记录") && browser.items.count == 1)
let historic = browser.items[0]
precondition(historic.url.deletingLastPathComponent() == newArchive.url)
precondition(historic.time == "09:00" && historic.modified < initial[3].modified)
let historicalPDF = try PDFDocument(data: historic.previewData())
precondition(historicalPDF?.page(at: 0)?.string?.contains("归档报价") == true)
try rejects { _ = try browser.rename(renamed, to: "其他目录.pdf") }
let newHistoric = try browser.rename(historic, to: "归档明细.pdf")
let restoredSelection = try browser.goBack()
precondition(restoredSelection == newArchive.url && browser.isAtRoot)
try browser.enter(newArchive)
precondition(browser.items[0].url == newHistoric.url)
try browser.goToDownloads()
precondition(browser.isAtRoot)
let finalArchive = try browser.rename(newArchive, to: "采购历史")
try browser.enter(finalArchive)
precondition(browser.items[0].url.lastPathComponent == "归档明细.pdf")
let finalHistoric = browser.items[0]
try finalHistoric.validate()
let work = try browser.createFolder(named: "待确认")
try rejects { _ = try browser.createFolder(named: "待确认") }
try rejects { _ = try browser.createFolder(named: "../越界") }
try browser.enter(work)
let emptyURL = try browser.currentDirectoryURL()
precondition(browser.items.isEmpty && emptyURL == work.url)
let child = try browser.createFolder(named: "附件")
try browser.enter(child)
let childURL = try browser.currentDirectoryURL()
precondition(childURL == child.url && browser.locationTitle == "下载 / 采购历史 / 待确认 / 附件")
let backToWork = try browser.goBack()
precondition(backToWork == childURL && browser.items.map(\.url) == [childURL])
try browser.goToDownloads()
try browser.enter(finalArchive)
try browser.enter(work)
precondition(browser.items.map(\.url) == [childURL])
try browser.goToDownloads()

// Foreign files, including collisions not in the sample manifest, remain untouched.
let foreign = file.url.deletingLastPathComponent().appendingPathComponent("其他文件.pdf")
let marker = Data("unchanged".utf8)
try marker.write(to: foreign)
try rejects { _ = try browser.rename(renamed, to: foreign.lastPathComponent) }
try fm.removeItem(at: renamed.url)
try marker.write(to: renamed.url)
try rejects { _ = try browser.pathsForCopying([initial[2], renamed]) }
try rejects { _ = try browser.rename(renamed, to: "错误改名.pdf") }
try rejects { _ = try renamed.previewData() }
let replacement = try Data(contentsOf: renamed.url)
precondition(replacement == marker)

try fm.removeItem(at: initial[2].url)
try fm.createSymbolicLink(at: initial[2].url, withDestinationURL: foreign)
try rejects { _ = try initial[2].previewData() }
try rejects { _ = try browser.rename(initial[2], to: "链接.pdf") }
let original = try Data(contentsOf: foreign)
precondition(original == marker && browser.items.count == 4)

try fm.moveItem(at: finalArchive.url, to: scratch.appendingPathComponent("moved-archive"))
try fm.createSymbolicLink(at: finalArchive.url, withDestinationURL: scratch)
try rejects { try browser.enter(finalArchive) }
try rejects { _ = try finalHistoric.previewData() }
let atRootBack = try browser.goBack()
precondition(atRootBack == nil)

func checkMovingFiles(in scratch: URL) throws {
    let fixture = scratch.appendingPathComponent("批量移动", isDirectory: true)
    try fm.createDirectory(at: fixture, withIntermediateDirectories: false)
    let samples = try makeSamples(in: fixture)
    let model = SampleBrowser(items: samples)
    let c = samples[0], folder = samples[1], b = samples[2], a = samples[3]
    let target = try model.createFolder(named: "本轮采购")
    let pair = [b, c]
    precondition(model.moveDestinations(for: pair).map(\.url) == [folder.url, target.url])
    for invalid in [[b], [b, b], [b, folder], [b, initial[3]]] {
        precondition(model.moveDestinations(for: invalid).isEmpty)
        try rejects { _ = try model.move(invalid, into: target) }
    }
    try rejects { _ = try model.move(pair, into: a) }
    try rejects { _ = try model.move(pair, into: finalArchive) }

    // The second item collides, including when the destination entry is outside the manifest.
    let occupied = target.url.appendingPathComponent(c.url.lastPathComponent)
    try marker.write(to: occupied)
    try rejects { _ = try model.move(pair, into: target) }
    let unchanged = try Data(contentsOf: occupied)
    precondition(unchanged == marker)
    try c.validate()
    try b.validate()
    precondition(!fm.fileExists(atPath: target.url.appendingPathComponent(b.url.lastPathComponent).path))
    try fm.removeItem(at: occupied)

    // Replacing the second source also rejects the whole batch before the first rename.
    let saved = fixture.appendingPathComponent("原始.pdf")
    try fm.moveItem(at: c.url, to: saved)
    try marker.write(to: c.url)
    try rejects { _ = try model.move(pair, into: target) }
    try b.validate()
    try fm.removeItem(at: c.url)
    try fm.moveItem(at: saved, to: c.url)

    let moved = try model.move(pair, into: folder)
    precondition(moved.map(\.url.lastPathComponent) == pair.map(\.url.lastPathComponent))
    precondition(model.items.map(\.url) == [folder.url, a.url, target.url])
    let stamp = try folder.url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate!
    precondition(abs(model.items[0].modified.timeIntervalSince(stamp)) < 0.001)
    for old in pair {
        precondition(!fm.fileExists(atPath: old.url.path))
        try rejects { try old.validate() }
    }
    try model.enter(folder)
    precondition(model.items.count == 3 && model.items.suffix(2).map(\.url) == moved.map(\.url))
    let copied = try model.pathsForCopying(moved)
    precondition(copied == moved.map(\.url.path).joined(separator: "\n"))
    let movedPDF = try PDFDocument(data: moved[0].previewData())
    precondition(movedPDF?.page(at: 0)?.string?.contains("本报价含运费") == true)
    let renamedB = try model.rename(moved[0], to: "入选报价.pdf")
    let nested = try model.createFolder(named: "本期")
    try rejects { _ = try model.move([renamedB, moved[1]], into: target) }

    // A filesystem-level write failure occurs after preflight. Only the first item moves.
    let oldSecond = moved[1].url
    guard chflags(oldSecond.path, UInt32(UF_IMMUTABLE)) == 0 else { throw CheckFailure.unexpectedlySucceeded }
    defer { _ = chflags(oldSecond.path, 0) }
    do {
        _ = try model.move([renamedB, moved[1]], into: nested)
        throw CheckFailure.unexpectedlySucceeded
    } catch let SampleMoveError.partial(completed, total, _) {
        precondition(total == 2 && completed.count == 1 && completed[0].isSameItem(as: renamedB))
    }
    try moved[1].validate()
    try rejects { try renamedB.validate() }
    precondition(!model.items.contains(where: { $0.isSameItem(as: renamedB) }))
    try model.enter(nested)
    precondition(model.items.count == 1 && model.items[0].isSameItem(as: renamedB))
    try model.items[0].validate()
    try model.goToDownloads()
    try model.enter(folder)
    try model.enter(nested)
    precondition(model.items.count == 1 && model.items[0].url.lastPathComponent == "入选报价.pdf")
}
try checkMovingFiles(in: scratch)
print("PASS · PDF content, navigation, rename, ordered paths, batch moves, collisions, partial failure, substitutions and symlinks")
