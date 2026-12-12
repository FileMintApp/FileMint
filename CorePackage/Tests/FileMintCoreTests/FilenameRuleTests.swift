import Foundation
import Testing
@testable import FileMintCore

struct FilenameRuleTests {
    private let midnight = Date(timeIntervalSince1970: 1_767_225_600)

    private func make(_ pattern: String, project: String? = nil, suffix: String = "md",
                      replacing previous: String? = nil) throws -> FileTemplate {
        try TemplateCatalog.customTemplate(name: "Report", fileExtension: suffix,
            content: "{{fileName}} | {{date}} | {{year}} | {{project}}", id: "custom-report", in: [],
            suggestedFileName: pattern, replacingFileExtension: previous, filenameRule: .init(defaultProject: project))
    }

    private func workspace() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        return folder
    }

    @Test func utcRolloverLiteralSubstitutionsAndSuffixChanges() throws {
        let template = try make(".{{project}}.{{date}}-{{year}}", project: "  海岸 计划 {{year}}  ", suffix: "d.ts")
        #expect(template.exampleFileName == ".海岸 计划 {{year}}.2026-01-01-2026.d.ts")
        #expect(try template.resolvedFileName(capturedAt: midnight.addingTimeInterval(-1)) == ".海岸 计划 {{year}}.2025-12-31-2025.d.ts")
        #expect(try template.resolvedFileName(capturedAt: midnight, project: "$1{{project}}") == ".$1{{project}}.2026-01-01-2026.d.ts")
        #expect(template.filenameRule?.defaultProject == "海岸 计划 {{year}}")
        #expect(throws: FilenameRuleError.missingProject) { try template.resolvedFileName(capturedAt: midnight, project: " ") }
        #expect(try make("Report.{{date}}.d.ts", suffix: "ts", replacing: "d.ts").exampleFileName == "Report.2026-01-01.ts")
        #expect(try make("{{year}}.d.ts", suffix: "d.ts", replacing: "ts").exampleFileName == "2026.d.ts")
        #expect(try make("{{year}}{{date}}.md").exampleFileName == "20262026-01-01.md")
    }

    @Test func invalidRulesAndMissingInputNeverCreate() throws {
        let root = try workspace()
        defer { try? FileManager.default.removeItem(at: root) }
        for pattern in ["{{fileName}}", "{{isoDate}}", "{{missing}}", "{{date}", "{{{date}}}", "x}}", "{{project}}.{{oops}}"] {
            #expect(throws: FilenameRuleError.invalidToken) { try make(pattern) }
        }
        for unsafe in ["../outside", "a:b", "a\\b", "a\u{0}b", "a\nb", "/\u{301}"] {
            #expect(throws: FilenameRuleError.unsafeName) { try make(unsafe + "{{year}}") }
            #expect(throws: FilenameRuleError.unsafeName) { try make("{{project}}", project: unsafe) }
        }
        #expect(throws: FilenameRuleError.tooLong) { try make("{{project}}{{project}}", project: String(repeating: "a", count: 128)) }
        let shortProject = try make(String(repeating: "甲", count: 82) + "{{project}}")
        #expect(shortProject.filenameExample.sampleProject == "X")
        #expect(try shortProject.resolvedFileName(capturedAt: midnight, project: "A").utf8.count == 250)
        let missing = try make("{{project}}-{{date}}", project: "   ")
        #expect(missing.exampleFileName == "FileMint-2026-01-01.md")
        var request = FileCreationRequest(destinationDirectory: root, template: missing, capturedAt: midnight)
        #expect(throws: FilenameRuleError.missingProject) { try FileCreationService().createFile(request) }
        request.template.suggestedFileName = "../{{date}}.md"
        #expect(throws: FilenameRuleError.unsafeName) { try FileCreationService().createFile(request) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
        request.template = missing
        request.requestedFileName = "{{project}}-{{year}}.md"
        let output = try FileCreationService().createFile(request)
        #expect(output.createdURL.lastPathComponent == "{{project}}-{{year}}.md")
        #expect(try String(contentsOf: output.createdURL, encoding: .utf8) == "{{project}}-{{year}}.md | 2026-01-01 | 2026 | {{project}}")
    }

    @Test func concurrentWritersShareThePreviewInstantAndRenderEachActualName() async throws {
        let root = try workspace()
        defer { try? FileManager.default.removeItem(at: root) }
        let template = try make("{{project}}.{{date}}", project: "报告 {{year}}", suffix: "d.ts")
        let request = FileCreationRequest(destinationDirectory: root, template: template,
            capturedAt: midnight.addingTimeInterval(-1))
        let preserved = root.appendingPathComponent("报告 {{year}}.2025-12-31.d.ts")
        try Data("original".utf8).write(to: preserved, options: .withoutOverwriting)
        let urls = try await withThrowingTaskGroup(of: URL.self) { group in
            for _ in 0..<8 {
                group.addTask { try FileCreationService().createFile(request, now: .distantFuture).createdURL }
            }
            var urls = [URL]()
            for try await url in group { urls.append(url) }
            return urls
        }
        let expected = Set((2...9).map { "报告 {{year}}.2025-12-31 \($0).d.ts" })
        #expect(Set(urls.map(\.lastPathComponent)) == expected)
        for url in urls {
            #expect(url.deletingLastPathComponent().standardizedFileURL == root.standardizedFileURL)
            #expect(try Data(contentsOf: url) == Data("\(url.lastPathComponent) | 2025-12-31 | 2025 | {{project}}".utf8))
        }
        #expect(try Data(contentsOf: preserved) == Data("original".utf8))
        #expect(try Set(FileManager.default.contentsOfDirectory(atPath: root.path)) == expected.union([preserved.lastPathComponent]))
    }

    @Test func draftsCopyPersistenceAndExchangeKeepAnExplicitRuleDistinctFromALiteral() throws {
        var preferences = FileMintPreferences.default
        let template = try make("{{project}}-{{date}}", project: "评审")
        var literal = template
        literal.filenameRule = nil
        let old = try JSONDecoder().decode(FileTemplate.self, from: JSONEncoder().encode(literal))
        #expect(try old.resolvedFileName(capturedAt: midnight) == "{{project}}-{{date}}.md")
        preferences.templates.append(template)
        let restored = try FileMintPreferencesStore.decode(JSONEncoder().encode(preferences))
        let saved = try #require(restored.templates.first { $0.id == template.id })
        #expect(TemplateCatalog.copyDraft(saved, copySuffix: "Copy").exampleFileName == "评审-2026-01-01.md")
        let draft = try ExternalDraftRequest(templateID: template.id).resolve(preferences: restored, capturedAt: midnight)
        #expect(!draft.hasExplicitName && draft.fileName == "评审-2026-01-01.md")
        let manual = try ExternalDraftRequest(name: "{{year}}.md", templateID: template.id).resolve(preferences: restored, capturedAt: midnight)
        #expect(manual.hasExplicitName && manual.fileName == "{{year}}.md")
        let package = try TemplatePackageCodec.decode(TemplatePackageCodec.encode(templates: [template], defaults: [:], assets: .init()))
        preferences.templates.removeLast()
        preferences.templates.append(literal)
        let plan = try TemplateImportPlanner.plan(package, into: preferences)
        #expect(plan.rows.first?.choice == .copy)
        #expect(plan.preferences.templates.last?.exampleFileName == "评审-2026-01-01.md")
        preferences.templates.removeLast()
        preferences.templates.append(try make("{{project}}"))
        let pending = try ExternalDraftRequest(templateID: template.id).resolve(preferences: preferences, capturedAt: midnight)
        #expect(pending.fileName.isEmpty && !pending.hasExplicitName && pending.draft.selectedTemplateID == template.id)
    }

    @Test func officeNameDoesNotChangeDocumentBytes() throws {
        let root = try workspace()
        defer { try? FileManager.default.removeItem(at: root) }
        var template = try #require(TemplateCatalog.builtInTemplates.first { $0.document != nil })
        let document = try #require(template.document)
        let assets = DocumentTemplateStore()
        let bytes = try assets.data(for: document)
        template.suggestedFileName = "{{project}}-{{year}}." + template.fileExtension
        template.filenameRule = .init(defaultProject: "Plan")
        let result = try FileCreationService(documentTemplates: assets).createFile(
            .init(destinationDirectory: root, template: template, capturedAt: midnight))
        #expect(result.createdURL.lastPathComponent == "Plan-2026." + template.fileExtension)
        #expect(try Data(contentsOf: result.createdURL) == bytes)
    }
}
