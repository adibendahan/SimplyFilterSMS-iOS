//
//  FilterEditorScenarios.swift
//  Regression Tests
//
//  Created by Adi Ben-Dahan on 19/12/2026.
//

import Testing

@Suite(.pauseBeforeTest)
@MainActor
struct FilterEditorScenarios {

    @Test
    func `Add Filter saves a filter with its options, remembers More, and refuses a duplicate`() throws {
        let app = try SimplyFilterApp()
        try app.denyList.add("SALE", folder: .promotions, letterCase: .sensitive)

        try app.testYourFilters { tester in
            try tester.expect(Message(from: "Store", "Big SALE today only"), toBe: .promotion)
            try tester.expect(Message(from: "Store", "big sale today only"), toBe: .allowed)
        }

        try app.denyList.openAddFilter()
        try app.denyList.expectOptionsShownWithoutMore()
        try app.denyList.typeFilterText("SALE")
        try app.denyList.expectDuplicate()
        try app.denyList.closeEditor()
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Editing a filter saves its new text and options, and a pattern keeps its matching`() throws {
        let app = try SimplyFilterApp()
        try app.denyList.add("SALE")
        try app.denyList.edit("SALE", to: "DEAL", folder: .promotions, target: .body)

        try app.testYourFilters { tester in
            try tester.expect(Message(from: "Store", "Big deal today"), toBe: .promotion)
            try tester.expect(Message(from: "DEAL", "Your order has shipped"), toBe: .allowed)
        }

        try app.allowList.addRegex("^Pharm", matching: "Pharmacy")
        try app.allowList.expectNoMatchingChoiceWhenEditing("^Pharm")
        try app.probe.expectNoErrorsLogged()
    }

    @Test
    func `Closed editors leave nothing behind after saving with every option shown`() throws {
        let app = try SimplyFilterApp()
        try app.denyList.add("Lottery", folder: .promotions, letterCase: .sensitive)
        try app.denyList.add("Casino", target: .sender, matching: .exact)

        try app.probe.expect(.alive(FilterListScreen.editorViewModel), toBe: 0)
        try app.probe.expectNoErrorsLogged()
    }
}
