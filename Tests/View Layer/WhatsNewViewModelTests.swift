//
//  WhatsNewViewModelTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
final class WhatsNewViewModelTests {

    private let appManager = mock_AppManager()
    private let defaultsManager = mock_DefaultsManager()

    //MARK: Test Lifecycle
    init() {
        self.appManager.defaultsManager = self.defaultsManager
    }


    //MARK: Tests
    @Test
    func `Every entry shows once under its release`() throws {
        // Act
        let testSubject = WhatsNewView.ViewModel(appManager: self.appManager)
        let currentSection = try #require(testSubject.currentSection)
        let sections = [currentSection] + testSubject.earlierSections
        let shownEntries = sections.flatMap(\.entries)

        // Verify
        #expect(Set(currentSection.entries) == Set(WhatsNewEntry.allCases.filter(\.isCurrent)))
        #expect(shownEntries.count == WhatsNewEntry.allCases.count)
        #expect(Set(shownEntries) == Set(WhatsNewEntry.allCases))
        for section in sections {
            #expect(Set(section.entries.map(\.release)) == [section.release])
        }
    }

    @Test
    func `The orbit shows each of its entries once`() {
        // Act
        let testSubject = WhatsNewView.ViewModel(appManager: self.appManager)

        // Verify
        let expectedEntries = WhatsNewEntry.allCases.filter(\.isInOrbit)
        #expect(testSubject.orbitEntries.count == expectedEntries.count)
        #expect(Set(testSubject.orbitEntries) == Set(expectedEntries))
    }

    @Test(arguments: [(currentWhatsNewVersion - 1, 1), (currentWhatsNewVersion, 0)])
    func `Only a newer version is saved as seen`(lastSeenVersion: Int, expectedSaves: Int) {
        // Prepare
        self.defaultsManager.lastSeenWhatsNewVersionClosure = { return lastSeenVersion }
        let testSubject = WhatsNewView.ViewModel(appManager: self.appManager)

        // Act
        testSubject.markAsSeen()

        // Verify
        #expect(self.defaultsManager.lastSeenWhatsNewVersionSetCounter == expectedSaves)
    }
}
