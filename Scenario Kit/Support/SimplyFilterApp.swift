//
//  SimplyFilterApp.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 15/11/2026.
//

import UIKit
import XCUIAutomation

@MainActor
final class SimplyFilterApp {
    enum RemoteLists {
        case off
        case testCatalog
    }

    enum StartingData {
        case empty
        case debug
    }

    enum Traps {
        case off
        case on
    }

    let home: HomeScreen
    let allowList: FilterListScreen
    let denyList: FilterListScreen
    let aiFiltering: AIFilteringScreen
    let communityLists: CommunityListsScreen
    let filterTransfer: FilterTransferScreen
    let stayReachable: StayReachableScreen
    let search: SearchScreen
    let about: AboutScreen
    let accentColor: AccentColorScreen
    let faq: FAQScreen
    let help: HelpScreen
    let whatsNew: WhatsNewScreen
    let tipJar: TipJarScreen
    let countryList: CountryListScreen
    let blockLanguage: BlockLanguageScreen
    let probe: Probe
    private let filterTester: FilterTesterScreen

    init(remoteLists: RemoteLists = .off, phoneLanguages: [Language] = [.english], startingData: StartingData = .empty, traps: Traps = .off) throws {
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeRight
        }
        let languageCodes = phoneLanguages.map(\.rawValue).joined(separator: ", ")
        var arguments = ["-AppleLanguages", "(\(languageCodes))", "-AppleLocale", "en_US"]
        if remoteLists == .testCatalog {
            arguments.append("-UITestData")
        }
        if startingData == .debug {
            arguments.append("-DebugData")
        }
        if traps == .on {
            arguments.append("-RegressionProbe")
        }
        let app = try XCUIApplication.launchSimplyFilter(arguments: arguments)

        self.home = HomeScreen(app: app)
        self.allowList = FilterListScreen(app: app, kind: .allow)
        self.denyList = FilterListScreen(app: app, kind: .deny)
        self.aiFiltering = AIFilteringScreen(app: app)
        self.communityLists = CommunityListsScreen(app: app)
        self.filterTransfer = FilterTransferScreen(app: app)
        self.stayReachable = StayReachableScreen(app: app, phoneLanguages: phoneLanguages)
        self.search = SearchScreen(app: app)
        self.about = AboutScreen(app: app)
        self.accentColor = AccentColorScreen(app: app)
        self.faq = FAQScreen(app: app)
        self.help = HelpScreen(app: app)
        self.whatsNew = WhatsNewScreen(app: app)
        self.tipJar = TipJarScreen(app: app)
        self.countryList = CountryListScreen(app: app)
        self.blockLanguage = BlockLanguageScreen(app: app)
        self.probe = Probe(app: app)
        self.filterTester = FilterTesterScreen(app: app)
    }

    func expect(_ message: Message, toBe verdict: Verdict) throws {
        try self.testYourFilters { tester in
            try tester.expect(message, toBe: verdict)
        }
    }

    func testYourFilters(_ checks: (FilterTesterScreen) throws -> Void) throws {
        try self.filterTester.open()
        try checks(self.filterTester)
        try self.filterTester.close()
    }
}
