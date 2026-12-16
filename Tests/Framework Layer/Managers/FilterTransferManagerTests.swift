//
//  FilterTransferManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
@testable import Simply_Filter_SMS

@MainActor
final class FilterTransferManagerTests {

    private var persistenceManager: PersistenceManager!
    private var testSubject: FilterTransferManager!

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = PersistenceManager(inMemory: true)
        self.testSubject = FilterTransferManager(persistenceManager: self.persistenceManager)
    }

    @Test
    func `Exported filters import back the same, without language blocks`() throws {
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: "Mom",
                                          type: .allow,
                                          denyFolder: .junk,
                                          filterTarget: .sender,
                                          filterMatching: .exact,
                                          filterCase: .caseSensitive)
        self.persistenceManager.addFilter(text: #"\d{5}"#,
                                          type: .deny,
                                          denyFolder: .promotion,
                                          filterTarget: .all,
                                          filterMatching: .regex,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: NLLanguage.english.filterText,
                                          type: .denyLanguage,
                                          denyFolder: .junk,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let data = try self.testSubject.exportPayload()
        self.persistenceManager.deleteFilters(Set(self.persistenceManager.fetchFilterRecords()))
        #expect(self.persistenceManager.fetchFilterRecords().count == 0)

        let preview = try self.testSubject.queueImport(data: data)
        let result = self.testSubject.importFilters(preview.candidates)

        #expect(result.added == 3)
        #expect(result.duplicateCount == 0)
        #expect(result.invalidCount == 0)
        #expect(self.persistenceManager.fetchFilterRecords().count == 3)

        let deny = self.persistenceManager.fetchFilterRecords(for: .deny)
        #expect(deny.count == 2)
        let containsPromo = deny.contains(where: { $0.text == "promo" && $0.filterTarget == .body && $0.filterMatching == .contains })
        #expect(containsPromo)
        let containsRegex = deny.contains(where: { $0.text == #"\d{5}"# && $0.filterMatching == .regex && $0.messageFolder == .promotion })
        #expect(containsRegex)

        let allow = self.persistenceManager.fetchFilterRecords(for: .allow)
        #expect(allow.count == 1)
        #expect(allow.first?.text == "Mom")
        #expect(allow.first?.filterMatching == .exact)
        #expect(allow.first?.filterCase == .caseSensitive)

        #expect(self.persistenceManager.fetchFilterRecords(for: .denyLanguage).count == 0)
    }

    @Test
    func `Language blocks are not exported`() throws {
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: NLLanguage.english.filterText,
                                          type: .denyLanguage,
                                          denyFolder: .junk,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let preview = self.testSubject.queueExport()
        let object = try JSONSerialization.jsonObject(with: self.testSubject.exportPayload()) as? [String: Any]
        let filters = try #require(object?["filters"] as? [[String: Any]])

        #expect(preview.candidates.map({ $0.text }) == ["promo"])
        #expect(filters.compactMap({ $0["type"] as? String }) == ["deny"])
    }

    @Test
    func `A file from the older app version imports without its language blocks`() throws {
        let json = """
        {
          "format": "simply-filter-sms-filters",
          "version": 1,
          "exportedAt": "2026-08-15T18:00:00Z",
          "appVersion": "3.2.0",
          "filters": [
            { "text": "promo", "type": "deny", "folder": "promotion", "target": "body", "matching": "contains", "case": "insensitive" },
            { "text": "Mom", "type": "allow", "folder": "junk", "target": "sender", "matching": "exact", "case": "sensitive" },
            { "text": "\\\\d{5}", "type": "deny", "folder": "junk", "target": "all", "matching": "regex", "case": "sensitive" },
            { "text": "\(NLLanguage.english.filterText)", "type": "denyLanguage", "folder": "junk", "target": "body", "matching": "contains", "case": "insensitive" }
          ]
        }
        """

        let preview = try self.testSubject.previewImport(data: Data(json.utf8))

        #expect(preview.count == 3)
        #expect(preview.invalidCount == 0)
        #expect(preview.candidates.contains(where: { $0.text == "promo" && $0.denyFolder == .promotion }))
        let containsMom = preview.candidates.contains(where: { $0.text == "Mom" && $0.type == .allow && $0.filterCase == .caseSensitive })
        #expect(containsMom)
        #expect(preview.candidates.contains(where: { $0.text == #"\d{5}"# && $0.filterMatching == .regex }))
        #expect(!preview.candidates.contains(where: { $0.type == .denyLanguage }))
    }

    @Test
    func `Importing skips duplicates and keeps existing filters`() throws {
        self.persistenceManager.addFilter(text: "keep-me",
                                          type: .allow,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let data = try self.payload(filters: [
            record(text: "promo", type: "deny"),
            record(text: "new-one", type: "deny")
        ])

        let preview = try self.testSubject.queueImport(data: data)
        let result = self.testSubject.importFilters(preview.candidates)

        #expect(result.added == 1)
        #expect(result.duplicateCount == 1)
        #expect(result.invalidCount == 0)
        let texts = Set(self.persistenceManager.fetchFilterRecords().compactMap({ $0.text }))
        #expect(texts == ["keep-me", "promo", "new-one"])
    }

    @Test
    func `A file can replace only the filter types it lists`() throws {
        self.persistenceManager.addFilter(text: "old-deny",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: "keep-allow",
                                          type: .allow,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let data = try self.payload(filters: [
            record(text: "old-deny", type: "deny"),
            record(text: "fresh-deny", type: "deny")
        ], forceClearBeforeImport: ["deny"])

        let preview = try self.testSubject.queueImport(data: data)
        let result = self.testSubject.importFilters(preview.candidates)

        #expect(result.added == 2)
        #expect(result.duplicateCount == 0)
        let denyTexts = Set(self.persistenceManager.fetchFilterRecords(for: .deny).compactMap({ $0.text }))
        #expect(denyTexts == ["old-deny", "fresh-deny"])
        #expect(self.persistenceManager.fetchFilterRecords(for: .allow).first?.text == "keep-allow")
    }

    @Test
    func `A file cannot clear language blocks`() throws {
        self.persistenceManager.addFilter(text: NLLanguage.english.filterText,
                                          type: .denyLanguage,
                                          denyFolder: .junk,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let data = try self.payload(filters: [
            record(text: "fresh-deny", type: "deny")
        ], forceClearBeforeImport: ["denyLanguage"])

        let preview = try self.testSubject.queueImport(data: data)
        let result = self.testSubject.importFilters(preview.candidates)

        #expect(result.added == 1)
        #expect(preview.forceClearTypes.isEmpty)
        #expect(self.persistenceManager.fetchFilterRecords(for: .denyLanguage).first?.text == NLLanguage.english.filterText)
    }

    @Test
    func `A filter repeated in the file is previewed once`() throws {
        let data = try self.payload(filters: [
            record(text: "same", type: "deny"),
            record(text: "same", type: "deny")
        ])

        let preview = try self.testSubject.previewImport(data: data)

        #expect(preview.count == 1)
        #expect(preview.duplicateCount == 1)
        #expect(self.persistenceManager.fetchFilterRecords().count == 0)
    }

    @Test
    func `Letter case decides whether filters in a file are duplicates`() throws {
        let data = try self.payload(filters: [
            record(text: "Dana", type: "allow", folder: nil, matching: "exact", filterCase: "sensitive"),
            record(text: "dana", type: "allow", folder: nil, matching: "exact", filterCase: "sensitive"),
            record(text: "DANA", type: "allow", folder: nil, matching: "exact", filterCase: "insensitive"),
            record(text: "[A-Z]+", type: "deny", matching: "regex", filterCase: nil),
            record(text: "[a-z]+", type: "deny", matching: "regex", filterCase: nil)
        ])

        let preview = try self.testSubject.previewImport(data: data)

        #expect(preview.candidates.map(\.text) == ["Dana", "dana", "[A-Z]+", "[a-z]+"])
        #expect(preview.duplicateCount == 1)
    }

    @Test
    func `A file that is not JSON is refused`() {
        #expect(throws: FilterTransferError.invalidFile) {
            try self.testSubject.previewImport(data: Data("not-json".utf8))
        }
    }

    @Test
    func `A file of another format is refused`() throws {
        let data = try self.payload(format: "other", filters: [])
        #expect(throws: FilterTransferError.invalidFile) {
            try self.testSubject.previewImport(data: data)
        }
    }

    @Test
    func `Exports are written as version 2`() throws {
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let exportedData = try self.testSubject.exportPayload()
        let exportedPayload = try FilterExportPayload(data: exportedData)
        #expect(exportedPayload.version == 2)
    }

    @Test
    func `Version 1 files can be imported`() throws {
        let data = try self.payload(version: 1, filters: [record(text: "promo", type: "deny")])
        let preview = try self.testSubject.previewImport(data: data)
        #expect(preview.count == 1)
    }

    @Test
    func `A file of an unknown version is refused`() throws {
        let data = try self.payload(version: 99, filters: [record(text: "x", type: "deny")])
        #expect(throws: FilterTransferError.unsupportedVersion) {
            try self.testSubject.previewImport(data: data)
        }
    }

    @Test
    func `An invalid regex counts as invalid but a language block does not`() throws {
        let data = try self.payload(filters: [
            record(text: "[unclosed", type: "deny", matching: "regex"),
            record(text: NLLanguage.english.filterText, type: "denyLanguage", target: "body"),
            record(text: "ok", type: "deny")
        ])

        let preview = try self.testSubject.previewImport(data: data)

        #expect(preview.count == 1)
        #expect(preview.invalidCount == 1)
        #expect(preview.candidates.first?.text == "ok")
    }

    @Test
    func `Every filter needs a letter case except a regex`() throws {
        let data = try self.payload(filters: [
            record(text: #"\d{5}"#, type: "deny", matching: "regex", filterCase: nil),
            record(text: "(?i)^Apple$", type: "allow", matching: "regex", filterCase: "sensitive"),
            record(text: "promo", type: "deny", filterCase: nil)
        ])

        let preview = try self.testSubject.previewImport(data: data)

        #expect(preview.count == 2)
        #expect(preview.invalidCount == 1)
        #expect(preview.candidates.allSatisfy({ $0.filterMatching == .regex && $0.filterCase == .caseInsensitive }))
    }

    @Test
    func `Only regex filters are exported without a letter case`() throws {
        self.persistenceManager.addFilter(text: #"\d{5}"#,
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .regex,
                                          filterCase: .caseSensitive)
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseSensitive)

        let object = try JSONSerialization.jsonObject(with: self.testSubject.exportPayload()) as? [String: Any]
        let filters = try #require(object?["filters"] as? [[String: Any]])

        #expect(filters.first(where: { $0["matching"] as? String == "regex" })?["case"] == nil)
        #expect(filters.first(where: { $0["matching"] as? String == "contains" })?["case"] as? String == "sensitive")
    }

    @Test
    func `A deny filter needs a folder and an allow filter ignores it`() throws {
        let data = try self.payload(filters: [
            record(text: "Mom", type: "allow", folder: nil),
            record(text: "Dad", type: "allow", folder: "promotion"),
            record(text: "promo", type: "deny", folder: nil)
        ])

        let preview = try self.testSubject.previewImport(data: data)

        #expect(preview.count == 2)
        #expect(preview.invalidCount == 1)
        #expect(preview.candidates.allSatisfy({ $0.type == .allow && $0.denyFolder == .junk }))
    }

    @Test
    func `Only allow filters are exported without a folder`() throws {
        self.persistenceManager.addFilter(text: "Mom",
                                          type: .allow,
                                          denyFolder: .junk,
                                          filterTarget: .sender,
                                          filterMatching: .exact,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .promotion,
                                          filterTarget: .body,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let object = try JSONSerialization.jsonObject(with: self.testSubject.exportPayload()) as? [String: Any]
        let filters = try #require(object?["filters"] as? [[String: Any]])

        #expect(filters.first(where: { $0["type"] as? String == "allow" })?["folder"] == nil)
        #expect(filters.first(where: { $0["type"] as? String == "deny" })?["folder"] as? String == "promotion")
    }

    @Test
    func `A file's name is read but never exported`() throws {
        let named = try FilterExportPayload(data: self.payload(name: "Community", filters: []))
        let unnamed = try FilterExportPayload(data: self.payload(filters: []))
        let exported = try JSONSerialization.jsonObject(with: self.testSubject.exportPayload()) as? [String: Any]

        #expect(named.name == "Community")
        #expect(unnamed.name == nil)
        #expect(exported != nil)
        #expect(exported?["name"] == nil)
    }

    @Test
    func `Older files with a revision can still be read`() throws {
        let payload = try FilterExportPayload(data: self.payload(revision: 3, filters: [self.record(text: "spam", type: "deny")]))

        #expect(payload.filters.count == 1)
    }

    @Test
    func `A file's list details are read but never exported`() throws {
        let described = try FilterExportPayload(data: self.payload(description: "Scam senders", author: "Jane Doe", homepage: "https://example.com", locale: "en-US", filters: []))
        let plain = try FilterExportPayload(data: self.payload(filters: []))
        let exported = try JSONSerialization.jsonObject(with: self.testSubject.exportPayload()) as? [String: Any]

        #expect(described.description == "Scam senders")
        #expect(described.author == "Jane Doe")
        #expect(described.homepage == "https://example.com")
        #expect(described.locale == "en-US")
        #expect(plain.description == nil)
        #expect(plain.author == nil)
        #expect(plain.homepage == nil)
        #expect(plain.locale == nil)
        #expect(exported != nil)
        #expect(exported?["description"] == nil)
        #expect(exported?["author"] == nil)
        #expect(exported?["homepage"] == nil)
        #expect(exported?["locale"] == nil)
    }

    @Test
    func `Only the selected filters are imported`() throws {
        let data = try self.payload(filters: [
            record(text: "one", type: "deny"),
            record(text: "two", type: "deny")
        ])

        let preview = try self.testSubject.previewImport(data: data)
        #expect(preview.candidates.count == 2)

        let result = self.testSubject.importFilters(Array(preview.candidates.prefix(1)))

        #expect(result.added == 1)
        #expect(self.persistenceManager.fetchFilterRecords().count == 1)
        #expect(self.persistenceManager.fetchFilterRecords().first?.text == preview.candidates.first?.text)
    }

    @Test
    func `The export file has a dated name and can be read back`() throws {
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)

        let preview = self.testSubject.queueExport()
        let url = try self.testSubject.writeExportFile(candidates: preview.candidates)
        #expect(url.pathExtension == kFilterExportFileExtension)
        #expect(url.lastPathComponent.range(of: #"^SimplyFilterSMS-filters-\d{4}-\d{2}-\d{2}-\d{4}\.sfsfilters$"#, options: .regularExpression) != nil)
        #expect(FileManager.default.fileExists(atPath: url.path))

        let imported = try self.testSubject.previewImport(data: Data(contentsOf: url))
        #expect(imported.count == 0)
        #expect(imported.duplicateCount == 1)
        self.testSubject.deleteExportFile(at: url)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test
    func `The export preview lists the saved filters`() {
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: "Mom",
                                          type: .allow,
                                          denyFolder: .junk,
                                          filterTarget: .sender,
                                          filterMatching: .exact,
                                          filterCase: .caseSensitive)

        let preview = self.testSubject.queueExport()
        #expect(self.testSubject.pendingKind == .exportFilters)
        #expect(preview.candidates.count == 2)
        #expect(preview.duplicateCount == 0)
        #expect(preview.invalidCount == 0)
    }

    @Test
    func `Only the selected filters are exported`() throws {
        self.persistenceManager.addFilter(text: "promo",
                                          type: .deny,
                                          denyFolder: .junk,
                                          filterTarget: .all,
                                          filterMatching: .contains,
                                          filterCase: .caseInsensitive)
        self.persistenceManager.addFilter(text: "Mom",
                                          type: .allow,
                                          denyFolder: .junk,
                                          filterTarget: .sender,
                                          filterMatching: .exact,
                                          filterCase: .caseSensitive)

        let preview = self.testSubject.queueExport()
        let selected = preview.candidates.filter({ $0.type == .deny })
        let url = try self.testSubject.writeExportFile(candidates: selected)
        self.persistenceManager.deleteFilters(Set(self.persistenceManager.fetchFilterRecords()))
        let imported = try self.testSubject.previewImport(data: Data(contentsOf: url))
        #expect(imported.count == 1)
        #expect(imported.candidates.first?.text == "promo")
        self.testSubject.deleteExportFile(at: url)
    }

    @Test
    func `Only temporary export files can be deleted`() throws {
        let jsonInTemp = FileManager.default.temporaryDirectory.appendingPathComponent("x.json")
        try Data("{}".utf8).write(to: jsonInTemp)
        self.testSubject.deleteExportFile(at: jsonInTemp)
        #expect(FileManager.default.fileExists(atPath: jsonInTemp.path))
        try FileManager.default.removeItem(at: jsonInTemp)

        let outsideTemp = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("x.sfsfilters")
        try Data("{}".utf8).write(to: outsideTemp)
        self.testSubject.deleteExportFile(at: outsideTemp)
        #expect(FileManager.default.fileExists(atPath: outsideTemp.path))
        try FileManager.default.removeItem(at: outsideTemp)
    }

    @Test
    func `Export files are recognized by their extension`() {
        #expect(self.testSubject.isExportFile(URL(fileURLWithPath: "/tmp/x.sfsfilters")))
        #expect(self.testSubject.isExportFile(URL(fileURLWithPath: "/tmp/x.SFSFILTERS")))
        #expect(!self.testSubject.isExportFile(URL(fileURLWithPath: "/tmp/x.json")))
    }

    @Test
    func `A written export file can be read`() throws {
        let url = try self.testSubject.writeExportFile(candidates: [])
        let data = try self.testSubject.readFile(at: url)
        let preview = try self.testSubject.previewImport(data: data)
        #expect(preview.duplicateCount == 0)
        self.testSubject.deleteExportFile(at: url)
    }

    @Test
    func `Reading a missing file fails`() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("missing.sfsfilters")

        #expect(throws: FilterTransferError.invalidFile) {
            try self.testSubject.readFile(at: url)
        }
    }

    @Test
    func `Closing an export deletes its file and preview`() throws {
        self.persistenceManager.addFilter(text: "promo", type: .deny)
        let preview = self.testSubject.queueExport()
        let url = try self.testSubject.writeExportFile(candidates: preview.candidates)
        let existedBeforeClearing = FileManager.default.fileExists(atPath: url.path)

        self.testSubject.clearPendingExport()

        #expect(existedBeforeClearing)
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(self.testSubject.pendingPreview.candidates.isEmpty)
        #expect(self.testSubject.pendingKind == .importFilters)
    }

    @Test
    func `Closing an export keeps a waiting import`() throws {
        let data = try self.payload(filters: [record(text: "promo", type: "deny")])
        _ = try self.testSubject.queueImport(data: data)

        self.testSubject.clearPendingExport()

        #expect(self.testSubject.pendingPreview.candidates.map(\.text) == ["promo"])
    }

    @Test
    func `Starting an import deletes the last export file`() throws {
        let url = try self.testSubject.writeExportFile(candidates: [])
        let data = try self.payload(filters: [record(text: "promo", type: "deny")])

        _ = try self.testSubject.queueImport(data: data)

        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(self.testSubject.pendingKind == .importFilters)
    }

    @Test
    func `The import result is reported once`() throws {
        let data = try self.payload(filters: [
            record(text: "promo", type: "deny"),
            record(text: "promo", type: "deny"),
            record(text: "[unclosed", type: "deny", matching: "regex")
        ])
        let preview = try self.testSubject.queueImport(data: data)
        _ = self.testSubject.importFilters(preview.candidates)

        let result = try #require(self.testSubject.clearPendingImport())

        #expect(result.added == 1)
        #expect(result.duplicateCount == 1)
        #expect(result.invalidCount == 1)
        #expect(result.skippedCount == 2)
        #expect(self.testSubject.pendingPreview.candidates.isEmpty)
        #expect(self.testSubject.clearPendingImport() == nil)
    }

    // MARK: - Helpers

    private func record(text: String,
                        type: String,
                        folder: String? = "junk",
                        target: String = "all",
                        matching: String = "contains",
                        filterCase: String? = "insensitive") -> [String: String] {
        var record = [
            "text": text,
            "type": type,
            "target": target,
            "matching": matching
        ]
        record["folder"] = folder
        record["case"] = filterCase
        return record
    }

    private func payload(format: String = FilterExportPayload.formatIdentifier,
                         version: Int = FilterExportPayload.currentVersion,
                         name: String? = nil,
                         revision: Int? = nil,
                         description: String? = nil,
                         author: String? = nil,
                         homepage: String? = nil,
                         locale: String? = nil,
                         filters: [[String: String]],
                         forceClearBeforeImport: [String]? = nil) throws -> Data {
        var object: [String: Any] = [
            "format": format,
            "version": version,
            "exportedAt": "2026-08-15T18:00:00Z",
            "appVersion": "1.0",
            "filters": filters
        ]
        object["name"] = name
        object["revision"] = revision
        object["description"] = description
        object["author"] = author
        object["homepage"] = homepage
        object["locale"] = locale
        object["forceClearBeforeImport"] = forceClearBeforeImport
        return try JSONSerialization.data(withJSONObject: object)
    }
}
