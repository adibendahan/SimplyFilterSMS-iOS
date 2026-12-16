//
//  SearchScenarios.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 21/11/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct SearchScenarios {

    @Test
    func `Filter results open their screens and search reopens with the last query`() throws {
        let app = try SimplyFilterApp(startingData: .debug)

        try app.search.drillDown(searching: "Bitcoin", to: "Bitcoin", kind: .denyFilter, landsOn: .filter("Bitcoin"))
        try app.search.drillDown(searching: "Arabic", to: "Arabic", kind: .languageFilter, landsOn: .screenTitled("Blocked Languages"))
        try app.search.drillDown(searching: "Apple", to: "Apple", kind: .allowFilter, landsOn: .filter("Apple"))
        try app.search.reopen(expecting: "Apple")
    }

    @Test
    func `App results open their screens`() throws {
        let app = try SimplyFilterApp()

        try app.search.drillDown(searching: "Hebrew", to: "Hebrew", kind: .aiLanguage, landsOn: .aiFiltering(.hebrew))
        try app.search.drillDown(searching: "Community Lists",
                             to: "What are Community Lists?",
                             kind: .help,
                             landsOn: .faqAnswer("communityLists"))
        try app.search.drillDown(searching: "Test Your", to: "Test Your Filters", kind: .action, landsOn: .filterTester)
        try app.search.drillDown(searching: "Links", to: "Block Links", kind: .smartFilter, landsOn: .home(.links))
    }

    @Test
    func `Community List result opens the list expanded`() throws {
        let app = try SimplyFilterApp(remoteLists: .testCatalog)

        try app.search.drillDown(searching: "UI Test",
                             to: TestLists.curatedPromotions,
                             kind: .communityList,
                             landsOn: .expandedCommunityList)
    }
}
