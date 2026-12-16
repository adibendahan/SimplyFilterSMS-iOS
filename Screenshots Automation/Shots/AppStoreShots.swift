//
//  AppStoreShots.swift
//  Screenshots Automation
//
//  Created by Adi Ben-Dahan on 16/11/2026.
//

import XCTest

final class AppStoreShots: ScreenshotTestCase {

    func testHome() throws {
        let studio = try self.launchStudio()
        try XCTSkipIf(studio.device.usesSplitLayout, "The split layout shows Home next to every other shot")
        self.capture(.home)
    }

    func testAIFiltering() throws {
        let studio = try self.launchStudio()
        try studio.aiFiltering.show(activeLanguage: .current)
        self.capture(.aiFiltering)
    }

    func testBlockedTexts() throws {
        let studio = try self.launchStudio()
        try studio.blockedTexts.show()
        self.capture(.blockedTexts)
    }

    func testAllowedTexts() throws {
        let studio = try self.launchStudio()
        try studio.allowedTexts.show()
        self.capture(.allowedTexts)
    }

    func testAddFilter() throws {
        let studio = try self.launchStudio()
        try studio.blockedTexts.showAddFilter(StudioLanguage.current.blockedText, folder: .junk, target: .body, matching: .exact, letterCase: .insensitive)
        self.capture(.addFilter)
    }

    func testBlockedLanguages() throws {
        let studio = try self.launchStudio()
        try studio.blockedLanguages.show()
        self.capture(.blockedLanguages)
    }

    func testFilterTester() throws {
        let studio = try self.launchStudio()
        try studio.fillDetailPane()
        try studio.filterTester.show(Message(from: "Apple", "Your Apple ID Code is: 444291. Don't share it with anyone."))
        self.capture(.testYourFilters)
    }

    func testCountries() throws {
        let studio = try self.launchStudio()
        try studio.fillDetailPane()
        try studio.countries.show()
        self.capture(.countries)
    }

    func testCommunityLists() throws {
        let studio = try self.launchStudio()
        try studio.communityLists.show(subscribingTo: StudioLanguage.current.subscribedListURLs)
        self.capture(.communityLists)
    }
}
