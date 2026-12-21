//
//  FAQScreen.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

import Testing
import XCTest

struct FAQScreen: Screen {
    enum Question: String {
        case notFiltering
        case iMessage
        case report
        case privacy

        var text: String {
            switch self {
            case .notFiltering: return "Why aren't my messages being filtered?"
            case .iMessage: return "What about iMessages and messages from my contacts?"
            case .report: return "How do I help improve AI Filtering?"
            case .privacy: return "Are my messages exposed to the app developer?"
            }
        }
    }

    let app: XCUIApplication

    static let viewModel = "FAQView.ViewModel"
    static let helpViewModel = "HelpView.ViewModel"

    private var helpMenuItem: XCUIElement {
        return self.app.images["questionmark.circle"].firstMatch
    }

    private var helpNavigationBar: XCUIElement {
        return self.app.navigationBars["Help"].firstMatch
    }

    private var helpList: XCUIElement {
        return self.app.collectionViews.firstMatch
    }

    private var allQuestionsRow: XCUIElement {
        let isAllQuestions = NSPredicate(format: "label BEGINSWITH %@", "All Questions")
        return self.app.buttons.matching(isAllQuestions).firstMatch
    }

    private var navigationBar: XCUIElement {
        return self.app.navigationBars["FAQ"].firstMatch
    }

    private var closeButton: XCUIElement {
        return self.app.buttons[.closeButton].firstMatch
    }

    func openFromHelp() throws {
        try self.step("Open FAQ from Help") {
            self.app.buttons[.appMenuButton].tap()
            try #require(self.helpMenuItem.waitForExistence(timeout: 5), "Help is not in the app menu")
            self.helpMenuItem.tap()
            try #require(self.helpNavigationBar.waitForExistence(timeout: 5), "Help did not open")
            self.recordOpening(of: Self.helpViewModel)
            try self.swipe(self.helpList, .up, until: self.allQuestionsRow)
            self.allQuestionsRow.tap()
            try #require(self.navigationBar.waitForExistence(timeout: 5), "FAQ did not open")
            self.recordOpening(of: Self.viewModel)
        }
    }

    func openAnswer(_ question: Question) throws {
        try self.step("Open the answer to \"\(question.text)\"") {
            let row = self.app.buttons[question.text].firstMatch
            try #require(row.waitForExistence(timeout: 5), "\"\(question.text)\" is not on FAQ")
            row.tap()
            try #require(self.answer(question).waitForExistence(timeout: 5), "The answer to \"\(question.text)\" did not open")
        }
    }

    func expectAnswerClosed(_ question: Question) throws {
        try self.step("Expect the answer to \"\(question.text)\" closed") {
            try #require(self.answer(question).waitForNonExistence(timeout: 5), "The answer to \"\(question.text)\" is still open")
        }
    }

    func search(_ query: String, opens questions: [Question]) throws {
        try self.step("Search FAQ for \"\(query)\"") {
            try #require(self.sheetSearchField.waitForExistence(timeout: 5), "FAQ has no search field")
            try self.type(query, into: self.sheetSearchField)
            for question in questions {
                try #require(self.answer(question).waitForExistence(timeout: 5), "Searching \"\(query)\" did not open the answer to \"\(question.text)\"")
            }
        }
    }

    func cancelSearch() throws {
        try self.step("Cancel the FAQ search") {
            try self.endSheetSearch(revealing: self.closeButton)
        }
    }

    func closeDuringSearch() throws {
        guard self.usesSplitLayout else {
            try self.cancelSearch()
            try self.close()
            return
        }
        try self.close()
    }

    func close() throws {
        try self.step("Close FAQ") {
            self.closeButton.tap()
            try #require(self.navigationBar.waitForNonExistence(timeout: 5), "FAQ did not close")
            try #require(self.helpNavigationBar.waitForNonExistence(timeout: 5), "Help is still open after FAQ closed")
        }
    }


    //MARK: - Private -
    private func answer(_ question: Question) -> XCUIElement {
        return self.app.descendants(matching: .any)["\(TestIdentifier.faqAnswer.rawValue)-\(question.rawValue)"].firstMatch
    }
}
