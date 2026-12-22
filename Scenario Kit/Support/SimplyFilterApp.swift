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
    enum Setting {
        case testLists
        case sampleFilters
        case offline
        case fakeStore
        case phoneLanguages([Language])

        var launchArgument: String? {
            switch self {
            case .testLists:
                return "-UITestData"
            case .sampleFilters:
                return "-DebugData"
            case .offline:
                return "-Offline"
            case .fakeStore:
                return "-FakeStore"
            case .phoneLanguages:
                return nil
            }
        }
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
    let reportMessage: ReportMessageScreen
    let blockedLanguages: BlockedLanguagesScreen
    let probe: Probe
    private let filterTester: FilterTesterScreen
    private let startedAtLaunch: [String: Int]

    init(_ settings: Setting...) throws {
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeRight
        }
        let phoneLanguages = Self.phoneLanguages(in: settings)
        let languageCodes = phoneLanguages.map(\.rawValue).joined(separator: ", ")
        var arguments = ["-AppleLanguages", "(\(languageCodes))", "-AppleLocale", "en_US", "-RegressionProbe"]
        for setting in settings {
            guard let argument = setting.launchArgument else { continue }
            arguments.append(argument)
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
        self.reportMessage = ReportMessageScreen(app: app)
        self.blockedLanguages = BlockedLanguagesScreen(app: app)
        self.startedAtLaunch = try self.probe.settledCounts()
        Openings.reset()
    }

    func finish(allowingErrorsFrom allowed: Set<String> = Probe.simulatorLaunchErrors) throws {
        try self.home.expectShown()
        try self.probe.expectNothingLeftBehind(startedAtLaunch: self.startedAtLaunch,
                                               openings: Openings.counts,
                                               isSplitLayout: self.home.usesSplitLayout)
        try self.probe.expectNoErrorsLogged(except: allowed)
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


    //MARK: - Private -
    private static func phoneLanguages(in settings: [Setting]) -> [Language] {
        var result: [Language] = [.english]
        for setting in settings {
            guard case .phoneLanguages(let languages) = setting else { continue }
            result = languages
        }
        return result
    }
}
