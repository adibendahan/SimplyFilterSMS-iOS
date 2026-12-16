//
//  ScreenshotStudio.swift
//  Screenshots Automation
//
//  Created by Adi Ben-Dahan on 16/11/2026.
//

import XCTest

@MainActor
final class ScreenshotStudio {
    let device: ShotDevice
    let aiFiltering: AIFilteringScreen
    let blockedTexts: FilterListScreen
    let allowedTexts: FilterListScreen
    let blockedLanguages: BlockedLanguagesScreen
    let filterTester: FilterTesterScreen
    let countries: CountriesScreen
    let communityLists: CommunityListsScreen

    init() throws {
        let filterListsKey = "SCREENSHOT_FILTER_LISTS"
        let filterListsFolder = ProcessInfo.processInfo.environment[filterListsKey]
        let environment = filterListsFolder.map { [filterListsKey: $0] } ?? [:]
        let app = try XCUIApplication.launchSimplyFilter(arguments: ["-ScreenshotData"], environment: environment)
        self.device = ShotDevice(app: app)
        self.aiFiltering = AIFilteringScreen(app: app)
        self.blockedTexts = FilterListScreen(app: app, link: .denyFiltersLink)
        self.allowedTexts = FilterListScreen(app: app, link: .allowFiltersLink)
        self.blockedLanguages = BlockedLanguagesScreen(app: app)
        self.filterTester = FilterTesterScreen(app: app)
        self.countries = CountriesScreen(app: app)
        self.communityLists = CommunityListsScreen(app: app)
    }

    func fillDetailPane() throws {
        guard self.device.usesSplitLayout else { return }
        try self.aiFiltering.show(activeLanguage: .current)
    }
}
