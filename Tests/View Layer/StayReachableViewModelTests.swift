//
//  StayReachableViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class StayReachableViewModelTests {

    private var appManager: mock_AppManager!
    private var persistenceManager: mock_PersistenceManager!
    private var defaultsManager: mock_DefaultsManager!
    private var testSubject: StayReachableView.ViewModel!

    //MARK: Test Lifecycle
    init() {
        self.appManager = mock_AppManager()
        self.persistenceManager = mock_PersistenceManager()
        self.defaultsManager = mock_DefaultsManager()
        self.appManager.persistenceManager = self.persistenceManager
        self.appManager.defaultsManager = self.defaultsManager
        self.appManager.stayReachableManager = StayReachableManager(persistenceManager: self.persistenceManager,
                                                                    defaultsManager: self.defaultsManager)
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)
    }

    //MARK: Tests
    @Test
    func `In English, it starts with English and the next phone language`() {
        // Prepare
        let hebrew = Locale.LanguageCode("he")
        let french = Locale.LanguageCode("fr")

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english, hebrew, french])

        // Verify
        #expect(self.testSubject.sections.map(\.language) == [.english, hebrew])
        #expect(self.testSubject.appLanguage == .english)
        #expect(self.testSubject.phoneLanguages == [hebrew, french])
        #expect(!self.testSubject.otherLanguages.contains(.english))
        #expect(!self.testSubject.otherLanguages.contains(hebrew))
        #expect(!self.testSubject.otherLanguages.contains(french))
    }

    @Test
    func `In English with no other phone language, it starts with English only`() {
        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])

        // Verify
        #expect(self.testSubject.sections.map(\.language) == [.english])
        #expect(self.testSubject.phoneLanguages.isEmpty)
    }

    @Test
    func `In another language, it starts with that language and English`() {
        // Prepare
        let hebrew = Locale.LanguageCode("he")
        let arabic = Locale.LanguageCode("ar")

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: hebrew,
                                                       phoneLanguages: [hebrew, arabic])

        // Verify
        #expect(self.testSubject.sections.map(\.language) == [hebrew, .english])
        #expect(self.testSubject.appLanguage == hebrew)
        #expect(self.testSubject.phoneLanguages == [arabic])
        #expect(self.testSubject.otherLanguages.contains(.english))
        #expect(!self.testSubject.otherLanguages.contains(hebrew))
        #expect(!self.testSubject.otherLanguages.contains(arabic))
    }

    @Test
    func `Empty, repeated and already allowed texts are not added`() {
        // Prepare
        var english = StayReachableView.LanguageSection(language: .english)
        english.firstName = " Adi "
        english.surname = "Ben-Dahan"
        var hebrew = StayReachableView.LanguageSection(language: Locale.LanguageCode("he"))
        hebrew.firstName = "adi"
        hebrew.surname = "בן דהן"
        hebrew.street = "הרצל"
        let existingFilters = self.allowFilters(["Ben-Dahan"])
        self.persistenceManager.fetchFilterRecordsClosure = {
            return existingFilters
        }
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)

        // Act
        self.testSubject.sections = [english, hebrew]

        // Verify
        #expect(self.testSubject.newFilterTexts == ["Adi", "בן דהן", "הרצל"])
        #expect(self.testSubject.isAlreadyAllowed("Ben-Dahan"))
        #expect(!self.testSubject.isAlreadyAllowed("  "))
    }

    @Test
    func `Only the later of two repeated texts is skipped`() {
        // Prepare
        var english = StayReachableView.LanguageSection(language: .english)
        english.firstName = "Adi"
        english.surname = "Herzl"
        english.street = " herzl "
        var hebrew = StayReachableView.LanguageSection(language: Locale.LanguageCode("he"))
        hebrew.firstName = "ADI"

        // Act
        self.testSubject.sections = [english, hebrew]

        // Verify
        #expect(!self.testSubject.isSkipped(.firstName, in: english))
        #expect(!self.testSubject.isSkipped(.surname, in: english))
        #expect(self.testSubject.isSkipped(.street, in: english))
        #expect(self.testSubject.isSkipped(.firstName, in: hebrew))
        #expect(self.testSubject.newFilterTexts == ["Adi", "Herzl"])
    }

    @Test
    func `The note names texts that are already allowed or repeated`() {
        // Prepare
        var english = StayReachableView.LanguageSection(language: .english)
        english.firstName = "Adi"
        english.surname = "Cohen"
        english.street = "Cohen"
        let existingFilters = self.allowFilters(["Adi"])
        self.persistenceManager.fetchFilterRecordsClosure = {
            return existingFilters
        }
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)

        // Act
        self.testSubject.sections = [english]

        // Verify
        #expect(self.testSubject.skippedNote(for: english) == "\u{2068}Adi\u{2069} is already allowed. \u{2068}Cohen\u{2069} is entered twice.")
        #expect(self.testSubject.skippedNote(for: StayReachableView.LanguageSection(language: .english)) == "")
    }

    @Test
    func `The note names each text once`() {
        // Prepare
        var english = StayReachableView.LanguageSection(language: .english)
        english.firstName = "Aaa"
        english.surname = "aaa"
        english.street = "Aaa"
        let existingFilters = self.allowFilters(["Aaa", "aaa"])
        self.persistenceManager.fetchFilterRecordsClosure = {
            return existingFilters
        }
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)

        // Act
        self.testSubject.sections = [english]

        // Verify
        #expect(self.testSubject.skippedNote(for: english) == "\u{2068}Aaa\u{2069} is already allowed.")
    }

    @Test
    func `Each section's labels use its own language`() {
        // Prepare
        let polish = StayReachableView.LanguageSection(language: Locale.LanguageCode("pl"))
        let persian = StayReachableView.LanguageSection(language: Locale.LanguageCode("fa"))
        let hebrew = StayReachableView.LanguageSection(language: Locale.LanguageCode("he"))
        let klingon = StayReachableView.LanguageSection(language: Locale.LanguageCode("tlh"))

        // Verify
        #expect(self.testSubject.title(for: .firstName, in: polish) == "Imię")
        #expect(self.testSubject.title(for: polish) == Locale.LanguageCode("pl").nativeName)
        #expect(self.testSubject.layoutDirection(for: polish) == .leftToRight)
        #expect(self.testSubject.prompt(for: .street, in: persian) == "فقط نام، بدون پلاک")
        #expect(self.testSubject.layoutDirection(for: persian) == .rightToLeft)
        #expect(self.testSubject.title(for: .street, in: hebrew) == "רחוב")
        #expect(self.testSubject.title(for: .street, in: klingon) == "stayReachable_street"~)
        #expect(self.testSubject.title(for: klingon) == Locale.LanguageCode("tlh").displayName)
        #expect(self.testSubject.layoutDirection(for: klingon) == nil)
    }

    @Test
    func `Allowed texts are loaded once`() {
        // Prepare
        var english = StayReachableView.LanguageSection(language: .english)
        english.firstName = "Adi"
        english.surname = "Cohen"
        let existingFilters = self.allowFilters(["Adi"])
        self.persistenceManager.fetchFilterRecordsClosure = {
            return existingFilters
        }
        self.persistenceManager.resetCounters()

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)
        self.testSubject.sections = [english]
        let newFilterTexts = self.testSubject.newFilterTexts
        let skippedNote = self.testSubject.skippedNote(for: english)

        // Verify
        #expect(newFilterTexts == ["Cohen"])
        #expect(!skippedNote.isEmpty)
        #expect(self.persistenceManager.fetchFilterRecordsCounter == 1)
        #expect(self.persistenceManager.isDuplicateFilterCounter == 0)
    }

    @Test
    func `Already allowed texts are found in any letter case`() {
        // Prepare
        let existingFilters = self.allowFilters(["dana", "LEVI"])
        self.persistenceManager.fetchFilterRecordsClosure = {
            return existingFilters
        }

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(self.testSubject.isAlreadyAllowed("Dana"))
        #expect(self.testSubject.isAlreadyAllowed(" levi "))
        #expect(!self.testSubject.isAlreadyAllowed("Danaher"))
    }

    @Test
    func `Only a whole-word allow filter counts as already allowed`() {
        // Prepare
        let caseSensitive = self.allowFilters(["Herzl"], filterCase: .caseSensitive)
        let containsMatching = self.allowFilters(["Cohen"], filterMatching: .contains)
        self.persistenceManager.fetchFilterRecordsClosure = {
            return caseSensitive + containsMatching
        }

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager)

        // Verify
        #expect(self.testSubject.isAlreadyAllowed("herzl"))
        #expect(!self.testSubject.isAlreadyAllowed("Cohen"))
    }

    @Test
    func `Remembered fields come back with their filters' current text`() {
        // Prepare
        let filters = self.allowFilters(["Adi", "Herzl"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString,
                                                        "street": filters[1].uuid!.uuidString]]
        filters[1].text = "Herzl St"

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english, Locale.LanguageCode("he")])

        // Verify
        #expect(self.testSubject.sections.map(\.language) == [.english])
        #expect(self.testSubject.sections[0].texts == ["Adi", "", "Herzl St"])
        #expect(self.testSubject.changeCount == 0)
        #expect(!self.testSubject.isSkipped(.firstName, in: self.testSubject.sections[0]))
        #expect(self.testSubject.skippedNote(for: self.testSubject.sections[0]).isEmpty)
    }

    @Test
    func `Editing a remembered field counts as an edit, not a new text`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString]]
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])

        // Act
        self.testSubject.sections[0].firstName = "ADI"
        let section = self.testSubject.sections[0]

        // Verify
        #expect(!self.testSubject.isSkipped(.firstName, in: section))
        #expect(self.testSubject.skippedNote(for: section).isEmpty)
        #expect(self.testSubject.newFilterTexts.isEmpty)
        #expect(self.testSubject.editedTexts == ["ADI"])
        #expect(self.testSubject.changeCount == 1)
    }

    @Test
    func `Clearing a remembered field counts as a change`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString]]
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])

        // Act
        self.testSubject.sections[0].firstName = ""

        // Verify
        #expect(self.testSubject.clearedFieldCount == 1)
        #expect(self.testSubject.changeCount == 1)
        #expect(self.testSubject.addButtonTitle == "stayReachable_saveChanges"~)
    }

    @Test
    func `The button counts only new texts, not edits`() {
        // Prepare
        let filters = self.allowFilters(["Adi"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString]]
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])

        // Act
        self.testSubject.sections[0].firstName = "Adie"
        self.testSubject.sections[0].street = "Herzl"

        // Verify
        #expect(self.testSubject.changeCount == 2)
        #expect(self.testSubject.addButtonTitle == String.localizedStringWithFormat("stayReachable_addFilters"~, 1))
    }

    @Test
    func `A remembered field changed to another allowed text is skipped`() {
        // Prepare
        let filters = self.allowFilters(["Adi", "Dana"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "en",
                                                        "firstName": filters[0].uuid!.uuidString]]
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])

        // Act
        self.testSubject.sections[0].firstName = "Dana"
        let section = self.testSubject.sections[0]

        // Verify
        #expect(self.testSubject.isSkipped(.firstName, in: section))
        #expect(!self.testSubject.skippedNote(for: section).isEmpty)
        #expect(self.testSubject.changeCount == 0)
    }

    @Test
    func `Confirming saves the sections`() {
        // Prepare
        let stayReachableManager = mock_StayReachableManager()
        self.appManager.stayReachableManager = stayReachableManager
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])
        self.testSubject.sections[0].firstName = "Adi"
        var savedSections: [StayReachableSection] = []
        stayReachableManager.saveClosure = { savedSections = $0 }

        // Act
        self.testSubject.addFilters()

        // Verify
        #expect(stayReachableManager.saveCounter == 1)
        #expect(savedSections.map(\.firstName) == ["Adi"])
    }

    @Test
    func `The app's language stays first when only another was remembered`() {
        // Prepare
        let hebrew = Locale.LanguageCode("he")
        let filters = self.allowFilters(["עדי"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "he",
                                                        "firstName": filters[0].uuid!.uuidString]]

        // Act
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english, hebrew])

        // Verify
        #expect(self.testSubject.sections.map(\.language) == [.english, hebrew])
        #expect(self.testSubject.sections[1].firstName == "עדי")
    }

    @Test
    func `Removing a language makes it available again`() {
        // Prepare
        let french = Locale.LanguageCode("fr")
        self.testSubject.sections = [StayReachableView.LanguageSection(language: .english)]

        // Act
        self.testSubject.addSection(language: french)
        let unusedAfterAdd = self.testSubject.unusedLanguages(in: [french])
        let frenchSection = self.testSubject.sections[1]
        self.testSubject.removeSection(frenchSection)

        // Verify
        #expect(!unusedAfterAdd.contains(french))
        #expect(self.testSubject.unusedLanguages(in: [french]) == [french])
    }

    @Test
    func `Removing a language without saved texts does not ask first`() {
        // Prepare
        let french = Locale.LanguageCode("fr")
        self.testSubject.sections = [StayReachableView.LanguageSection(language: .english),
                                     StayReachableView.LanguageSection(language: french)]

        // Act
        self.testSubject.requestRemoval(of: self.testSubject.sections[1])

        // Verify
        #expect(self.testSubject.sectionToConfirm == nil)
        #expect(self.testSubject.sections.map(\.language) == [.english])
        #expect(self.testSubject.changeCount == 0)
    }

    @Test
    func `Removing a language with saved texts asks first, then deletes them at once`() throws {
        // Prepare
        let filters = self.allowFilters(["Dana"])
        self.persistenceManager.fetchFilterRecordsClosure = { filters }
        self.defaultsManager.stayReachableFilterIDs = [["language": "fr",
                                                        "firstName": filters[0].uuid!.uuidString]]
        var deletedFilters: Set<Filter> = []
        self.persistenceManager.deleteFiltersClosure = { deletedFilters = $0 }
        self.testSubject = StayReachableView.ViewModel(appManager: self.appManager,
                                                       appLanguage: .english,
                                                       phoneLanguages: [.english])

        // Act
        self.testSubject.requestRemoval(of: self.testSubject.sections[1])
        let section = try #require(self.testSubject.sectionToConfirm)
        let sectionCountBeforeConfirming = self.testSubject.sections.count
        self.testSubject.confirmRemoval(of: section)

        // Verify
        #expect(sectionCountBeforeConfirming == 2)
        #expect(self.testSubject.sectionToConfirm == nil)
        #expect(self.testSubject.sections.map(\.language) == [.english])
        #expect(self.testSubject.changeCount == 0)
        #expect(deletedFilters == Set(filters))
        #expect(self.defaultsManager.stayReachableFilterIDs.isEmpty)
    }

    @Test
    func `A section can keep its language but not take another section's`() {
        // Prepare
        let french = Locale.LanguageCode("fr")
        let german = Locale.LanguageCode("de")
        let frenchSection = StayReachableView.LanguageSection(language: french)
        let germanSection = StayReachableView.LanguageSection(language: german)
        self.testSubject.sections = [frenchSection, germanSection]

        // Act
        let choices = self.testSubject.languageChoices(in: [french, german], for: frenchSection)

        // Verify
        #expect(choices == [french])
    }

    @Test
    func `Changing a section's language leaves the others alone`() {
        // Prepare
        let french = Locale.LanguageCode("fr")
        let german = Locale.LanguageCode("de")
        let frenchSection = StayReachableView.LanguageSection(language: french)
        self.testSubject.sections = [StayReachableView.LanguageSection(language: .english), frenchSection]

        // Act
        self.testSubject.setLanguage(german, for: frenchSection)

        // Verify
        #expect(self.testSubject.sections.map(\.language) == [.english, german])
    }


    //MARK: Private
    private func allowFilters(_ texts: [String],
                              filterMatching: FilterMatching = .exact,
                              filterCase: FilterCase = .caseInsensitive) -> [Filter] {
        var filters: [Filter] = []
        for text in texts {
            let filter = Filter(context: self.persistenceManager.context)
            filter.uuid = UUID()
            filter.text = text
            filter.filterType = .allow
            filter.filterTarget = .all
            filter.filterMatching = filterMatching
            filter.filterCase = filterCase
            filters.append(filter)
        }
        return filters
    }
}
