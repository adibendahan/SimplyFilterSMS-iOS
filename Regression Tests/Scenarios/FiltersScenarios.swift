//
//  FiltersScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FiltersScenarios {

    @Test
    func `A filter's text changed in its row is saved`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.denyList.editInPlace("Loan", to: "Lottery")
        try app.denyList.expectInList("Lottery", notIn: "Loan")
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Swipe deletes one filter, and Edit deletes several until the list is empty`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.denyList.delete("Bet")
        try app.home.expectCount(.denyFiltersLink, "4 filters")

        try app.denyList.deleteWithEdit(["Bitcoin", "Cash", "Loan", "Mortgage"])
        try app.denyList.expectEmptyState()
        try app.home.expectCount(.denyFiltersLink, "No filters")
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `A blocked language moves to another folder, and deleting it unblocks it`() throws {
        let app = try SimplyFilterApp(.sampleFilters)
        try app.blockedLanguages.expect("Arabic", in: "Junk")

        try app.blockedLanguages.move("Arabic", to: "Promotions")
        try app.blockedLanguages.expect("Arabic", in: "Promotions")

        try app.blockedLanguages.delete("Arabic")
        try app.home.expectCount(.denyLanguageLink, "No filters")
        try app.probe.expectNoErrorsLogged()
    }
}
