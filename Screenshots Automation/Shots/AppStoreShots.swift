//
//  AppStoreShots.swift
//  Screenshots Automation
//
//  Created by Adi Ben-Dahan on 16/11/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct AppStoreShots {

    @Test func home() throws {
        let studio = try ScreenshotStudio()
        if studio.device.usesSplitLayout {
            try Test.cancel("The split layout shows Home next to every other shot")
        }
        try studio.capture(.home)
    }

    @Test func aiFiltering() throws {
        let studio = try ScreenshotStudio()
        try studio.aiFiltering.show(activeLanguage: .current)
        try studio.capture(.aiFiltering)
    }

    @Test func blockedTexts() throws {
        let studio = try ScreenshotStudio()
        try studio.blockedTexts.show()
        try studio.capture(.blockedTexts)
    }

    @Test func allowedTexts() throws {
        let studio = try ScreenshotStudio()
        try studio.allowedTexts.show()
        try studio.capture(.allowedTexts)
    }

    @Test func addFilter() throws {
        let studio = try ScreenshotStudio()
        try studio.blockedTexts.showAddFilter(StudioLanguage.current.blockedText, folder: .junk, target: .body, matching: .exact, letterCase: .insensitive)
        try studio.capture(.addFilter)
    }

    @Test func blockedLanguages() throws {
        let studio = try ScreenshotStudio()
        try studio.blockedLanguages.show()
        try studio.capture(.blockedLanguages)
    }

    @Test func filterTester() throws {
        let studio = try ScreenshotStudio()
        try studio.fillDetailPane()
        try studio.filterTester.show(Message(from: "Apple", "Your Apple ID Code is: 444291. Don't share it with anyone."))
        try studio.capture(.testYourFilters)
    }

    @Test func countries() throws {
        let studio = try ScreenshotStudio()
        try studio.fillDetailPane()
        try studio.countries.show()
        try studio.capture(.countries)
    }

    @Test func communityLists() throws {
        let studio = try ScreenshotStudio()
        try studio.communityLists.show(subscribingTo: StudioLanguage.current.subscribedListURLs)
        try studio.capture(.communityLists)
    }
}
