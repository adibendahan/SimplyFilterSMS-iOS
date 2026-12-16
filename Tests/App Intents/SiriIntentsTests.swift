//
//  SiriIntentsTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
import NaturalLanguage
import IdentityLookup
@testable import Simply_Filter_SMS

@MainActor
final class SiriIntentsTests {

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = PersistenceManager(inMemory: true)
        self.filterListManager = mock_FilterListManager()
        let appManager = mock_AppManager()
        appManager.persistenceManager = self.persistenceManager
        appManager.filterListManager = self.filterListManager
        appManager.messageEvaluationManager = MessageEvaluationManager(persistenceManager: self.persistenceManager)
        SimplyFilterSMSShortcuts.appManager = appManager
    }


    //MARK: Tests
    @Test
    func test_checkMessage_reply_namesFolderAndFilter() {
        let result = MessageEvaluationResult(action: .junk, match: .userFilter("casino"))
        let reply = CheckMessageIntent.reply(for: result)
        let expectedVerdict = String(format: "siri_checkMessage_folder"~, "addFilter_folder_junk"~)
        #expect(reply.hasPrefix(expectedVerdict))
        #expect(reply.contains("casino"))
    }

    @Test(arguments: [
        (ILMessageFilterAction.promotion, "addFilter_folder_promotions"),
        (.transaction, "addFilter_folder_transactions"),
        (.junk, "addFilter_folder_junk")
    ])
    func test_checkMessage_reply_namesEachFolder(action: ILMessageFilterAction, folderKey: String) {
        let reply = CheckMessageIntent.reply(for: MessageEvaluationResult(action: action))
        #expect(reply == String(format: "siri_checkMessage_folder"~, folderKey~))
    }

    @Test(arguments: [nil, "  ", " 12345 "])
    func test_checkMessage_passesTheSenderOnlyWhenGiven(sender: String?) async throws {
        let evaluator = mock_MessageEvaluationManager()
        var checkedSenders: [String] = []
        evaluator.evaluateMessageClosure = { _, sender in
            checkedSenders.append(sender)
            return MessageEvaluationResult(action: .allow, match: .noMatch)
        }
        (SimplyFilterSMSShortcuts.appManager as? mock_AppManager)?.messageEvaluationManager = evaluator
        let intent = CheckMessageIntent()
        intent.message = "hello"
        intent.sender = sender

        _ = try await intent.perform()

        let expectedSenders = sender?.contains("12345") == true ? ["12345"] : []
        #expect(checkedSenders == expectedSenders)
    }

    @Test
    func test_removeFilter_confirmed_removesOnlyThatFilter() throws {
        let casino = try #require(self.persistenceManager.addFilter(text: "casino", type: .deny))
        _ = self.persistenceManager.addFilter(text: "loan", type: .deny)
        let entity = try #require(FilterEntity(filter: casino))

        let reply = RemoveFilterIntent.remove(entity, isConfirmed: true)

        #expect(reply == String(format: "siri_removeFilter_removed"~, "casino"))
        #expect(self.persistenceManager.fetchFilterRecords().map(\.text) == ["loan"])
    }

    @Test
    func test_removeFilter_notConfirmed_keepsTheFilter() throws {
        let casino = try #require(self.persistenceManager.addFilter(text: "casino", type: .deny))
        let entity = try #require(FilterEntity(filter: casino))

        let reply = RemoveFilterIntent.remove(entity, isConfirmed: false)

        #expect(reply == "siri_removeFilter_cancelled"~)
        #expect(self.persistenceManager.fetchFilterRecords().map(\.text) == ["casino"])
    }

    @Test
    func test_removeFilter_alreadyDeleted_saysNotFound() throws {
        let casino = try #require(self.persistenceManager.addFilter(text: "casino", type: .deny))
        let entity = try #require(FilterEntity(filter: casino))
        self.persistenceManager.deleteFilters([casino])

        let reply = RemoveFilterIntent.remove(entity, isConfirmed: true)

        #expect(reply == "siri_removeFilter_notFound"~)
    }

    @Test
    func test_filterQuery_findsFiltersByID() async throws {
        let casino = try #require(self.persistenceManager.addFilter(text: "casino", type: .deny))
        _ = self.persistenceManager.addFilter(text: "loan", type: .deny)
        let identifier = try #require(casino.uuid)

        let entities = try await FilterEntityQuery().entities(for: [identifier, UUID()])

        #expect(entities.map(\.name) == ["casino"])
    }

    @Test
    func test_languageQuery_dropsUnknownLanguages() async throws {
        let entities = try await LanguageEntityQuery().entities(for: [NLLanguage.german.rawValue, "xx"])

        #expect(entities.map(\.id) == [NLLanguage.german.rawValue])
    }

    @Test
    func test_checkMessage_reply_noMatchSaysInboxOnly() {
        let result = MessageEvaluationResult(action: .allow, match: .noMatch)
        #expect(CheckMessageIntent.reply(for: result) == "siri_checkMessage_inbox"~)
    }

    @Test
    func test_evaluateMessageBody_usesUserFilters() {
        _ = self.persistenceManager.addFilter(text: "casino", type: .deny, denyFolder: .junk,
                                              filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        let evaluator = SimplyFilterSMSShortcuts.appManager.messageEvaluationManager

        #expect(evaluator.evaluateMessage(body: "Win big at the casino").action == .junk)
        #expect(evaluator.evaluateMessage(body: "See you at dinner").action == .allow)
    }

    @Test
    func test_filterQuery_matchesSpokenText() async throws {
        _ = self.persistenceManager.addFilter(text: "Casino", type: .deny, denyFolder: .junk,
                                              filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)
        _ = self.persistenceManager.addFilter(text: "bank", type: .allow, denyFolder: .junk,
                                              filterTarget: .all, filterMatching: .contains, filterCase: .caseInsensitive)

        let matches = try await FilterEntityQuery().entities(matching: "casino.")

        #expect(matches.map(\.name) == ["Casino"])
        #expect(matches.first?.listName == FilterType.deny.name)
    }

    @Test
    func test_filterEntity_languageFilterUsesLanguageName() async throws {
        _ = self.persistenceManager.addFilter(text: NLLanguage.german.filterText, type: .denyLanguage, denyFolder: .junk,
                                              filterTarget: .body, filterMatching: .contains, filterCase: .caseInsensitive)

        let entities = try await FilterEntityQuery().suggestedEntities()

        #expect(entities.map(\.name) == [NLLanguage.german.localizedName])
    }

    @Test
    func test_blockLanguage_addsLanguageFilterOnce() async throws {
        let intent = BlockLanguageIntent()
        intent.language = LanguageEntity(id: NLLanguage.german.rawValue)

        _ = try await intent.perform()
        _ = try await intent.perform()

        let filters = self.persistenceManager.fetchFilterRecords(for: .denyLanguage)
        #expect(filters.map({ $0.text }) == [NLLanguage.german.filterText])
    }

    @Test
    func test_languageQuery_listsEverySupportedLanguage() async throws {
        let entities = try await LanguageEntityQuery().allEntities()
        #expect(Set(entities.map(\.id)) == Set(NLLanguage.allSupportedCases.map(\.rawValue)))
    }

    @Test
    func test_updateLists_refreshes() async throws {
        var lastUpdated: Date? = nil
        self.filterListManager.filterListsLastUpdatedClosure = { lastUpdated }
        self.filterListManager.refreshFilterListsClosure = { lastUpdated = Date() }

        _ = try await UpdateFilterListsIntent().perform()

        #expect(self.filterListManager.refreshFilterListsCounter == 1)
    }


    //MARK: Private
    private var persistenceManager: PersistenceManager!
    private var filterListManager: mock_FilterListManager!
}
