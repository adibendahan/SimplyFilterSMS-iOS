//
//  StayReachableManagerTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class StayReachableManagerTests {

    private var persistenceManager: mock_PersistenceManager!
    private var defaultsManager: mock_DefaultsManager!
    private var testSubject: StayReachableManager!

    //MARK: Test Lifecycle
    init() {
        self.persistenceManager = mock_PersistenceManager()
        self.defaultsManager = mock_DefaultsManager()
        self.testSubject = StayReachableManager(persistenceManager: self.persistenceManager,
                                                defaultsManager: self.defaultsManager)
    }

    //MARK: Tests
    @Test
    func `Remembered fields show the current text of their filters`() {
        // Prepare
        let filters = self.allowFilters(["Adi", "Herzl"])
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString,
                                                        "street": filters[1].uuid!.uuidString]]
        filters[1].text = "Herzl St"

        // Act
        let sections = self.testSubject.rememberedSections(in: filters)

        // Verify
        #expect(sections.map(\.language) == [.english])
        #expect(sections[0].texts == ["Adi", "", "Herzl St"])
        #expect(sections[0].restoredFilters[.firstName] == filters[0])
        #expect(sections[0].restoredFilters[.street] == filters[1])
        #expect(sections[0].isUnchanged(.street))
    }

    @Test
    func `Fields of deleted filters and empty languages are dropped`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString,
                                                        "surname": UUID().uuidString],
                                                       ["language": "he",
                                                        "firstName": UUID().uuidString]]

        // Act
        let sections = self.testSubject.rememberedSections(in: filters)

        // Verify
        #expect(sections.map(\.language) == [.english])
        #expect(sections[0].texts == ["Adi", "", ""])
        #expect(sections[0].restoredFilters[.surname] == nil)
    }

    @Test
    func `A field's own filter does not count as already allowed`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])

        // Act
        let isAllowedByAnother = self.testSubject.isAlreadyAllowed("ADI", excluding: nil, in: filters)
        let isAllowedExcludingOwn = self.testSubject.isAlreadyAllowed("ADI", excluding: filters[0], in: filters)

        // Verify
        #expect(isAllowedByAnother)
        #expect(!isAllowedExcludingOwn)
    }

    @Test
    func `Saving adds whole-word allow filters that ignore letter case`() {
        // Prepare
        var english = StayReachableSection(language: .english)
        english.firstName = "Adi"
        english.street = " Herzl "
        var addedTexts: [String] = []
        self.persistenceManager.addFilterClosure = { text, type, _, target, matching, filterCase in
            #expect(type == .allow)
            #expect(target == .all)
            #expect(matching == .exact)
            #expect(filterCase == .caseInsensitive)
            addedTexts.append(text)
            return nil
        }

        // Act
        self.testSubject.save([english])

        // Verify
        #expect(addedTexts == ["Adi", "Herzl"])
        #expect(self.persistenceManager.updateFilterTextCounter == 0)
    }

    @Test
    func `Saving an edited field updates its filter`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])
        var english = StayReachableSection(language: .english)
        english.firstName = "Adie"
        english.restoredFilters[.firstName] = filters[0]
        var updatedFilter: Filter?
        var updatedText: String?
        self.persistenceManager.updateFilterTextClosure = { filter, text in
            updatedFilter = filter
            updatedText = text
        }

        // Act
        self.testSubject.save([english])

        // Verify
        #expect(updatedFilter == filters[0])
        #expect(updatedText == "Adie")
        #expect(self.persistenceManager.addFilterCounter == 0)
    }

    @Test
    func `Saving an unchanged field leaves its filter alone`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])
        var english = StayReachableSection(language: .english)
        english.firstName = "Adi"
        english.restoredFilters[.firstName] = filters[0]

        // Act
        self.testSubject.save([english])

        // Verify
        #expect(self.persistenceManager.updateFilterTextCounter == 0)
        #expect(self.persistenceManager.addFilterCounter == 0)
    }

    @Test
    func `Saving a cleared field deletes its filter`() {
        // Prepare
        let filters = self.allowFilters(["Adi", "Herzl"])
        var english = StayReachableSection(language: .english)
        english.firstName = " "
        english.restoredFilters[.firstName] = filters[0]
        english.street = "Herzl"
        english.restoredFilters[.street] = filters[1]
        var deletedFilters: Set<Filter> = []
        self.persistenceManager.deleteFiltersClosure = { deletedFilters = $0 }

        // Act
        self.testSubject.save([english])

        // Verify
        #expect(deletedFilters == [filters[0]])
        #expect(self.persistenceManager.deleteFiltersCounter == 1)
    }

    @Test
    func `Saving without cleared fields deletes nothing`() {
        // Prepare
        var english = StayReachableSection(language: .english)
        english.firstName = "Adi"

        // Act
        self.testSubject.save([english])

        // Verify
        #expect(self.persistenceManager.deleteFiltersCounter == 0)
    }

    @Test
    func `Saving remembers which filter belongs to each field`() {
        // Prepare
        let restoredFilters = self.allowFilters(["Adi"])
        let savedFilters = self.allowFilters(["Herzl"])
        var english = StayReachableSection(language: .english)
        english.firstName = "Adi"
        english.restoredFilters[.firstName] = restoredFilters[0]
        english.street = "Herzl"
        let emptyHebrew = StayReachableSection(language: Locale.LanguageCode("he"))
        self.persistenceManager.fetchFilterRecordsForTypeClosure = { _ in savedFilters }

        // Act
        self.testSubject.save([english, emptyHebrew])

        // Verify
        #expect(self.defaultsManager.stayReachableFilterIDs == [["language": "en",
                                                               "firstName": restoredFilters[0].uuid!.uuidString,
                                                               "street": savedFilters[0].uuid!.uuidString]])
    }

    @Test(arguments: [
        (before: ["Adi", "", ""], after: ["", "Adi", ""]),
        (before: ["", "Adi", ""], after: ["Adi", "", ""]),
        (before: ["", "Levi", ""], after: ["Levi", "Cohen", ""]),
        (before: ["Adi", "Levi", ""], after: ["Levi", "Cohen", ""]),
        (before: ["Adi", "Levi", ""], after: ["Levi", "Adi", ""])
    ])
    func `A text moved to another field stays allowed`(before: [String], after: [String]) {
        // Prepare
        let persistenceManager = PersistenceManager(inMemory: true)
        let testSubject = StayReachableManager(persistenceManager: persistenceManager, defaultsManager: self.defaultsManager)
        testSubject.save([self.fill(StayReachableSection(language: .english), with: before)])
        let rememberedSections = testSubject.rememberedSections(in: persistenceManager.fetchFilterRecords(for: .allow))

        // Act
        testSubject.save(rememberedSections.map { self.fill($0, with: after) })

        // Verify
        let allowFilters = persistenceManager.fetchFilterRecords(for: .allow)
        #expect(Set(allowFilters.compactMap(\.text)) == Set(after.filter { !$0.isEmpty }))
        #expect(testSubject.rememberedSections(in: allowFilters).map(\.texts) == [after])
    }

    @Test
    func `Deleting a language deletes its filters but keeps one another language uses`() {
        // Prepare
        let persistenceManager = PersistenceManager(inMemory: true)
        let testSubject = StayReachableManager(persistenceManager: persistenceManager, defaultsManager: self.defaultsManager)
        let english = self.fill(StayReachableSection(language: .english), with: ["Dana", "", ""])
        let french = self.fill(StayReachableSection(language: Locale.LanguageCode("fr")), with: ["Dana", "Levi", ""])
        testSubject.save([english, french])
        let sections = testSubject.rememberedSections(in: persistenceManager.fetchFilterRecords(for: .allow))

        // Act
        testSubject.delete(sections[1], keepingFiltersOf: [sections[0]])

        // Verify
        let allowFilters = persistenceManager.fetchFilterRecords(for: .allow)
        #expect(allowFilters.compactMap(\.text) == ["Dana"])
        #expect(testSubject.rememberedSections(in: allowFilters).map(\.language) == [.english])
    }

    //MARK: Private
    private func fill(_ section: StayReachableSection, with texts: [String]) -> StayReachableSection {
        var filledSection = section
        for (field, text) in zip(StayReachableField.allCases, texts) {
            filledSection[keyPath: field.keyPath] = text
        }
        return filledSection
    }

    private func allowFilters(_ texts: [String]) -> [Filter] {
        var filters: [Filter] = []
        for text in texts {
            let filter = Filter(context: self.persistenceManager.context)
            filter.uuid = UUID()
            filter.text = text
            filter.filterType = .allow
            filter.filterTarget = .all
            filter.filterMatching = .exact
            filter.filterCase = .caseInsensitive
            filters.append(filter)
        }
        return filters
    }
}
