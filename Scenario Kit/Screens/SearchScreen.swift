//
//  SearchScreen.swift
//  Scenario Tests
//
//  Created by Adi Ben-Dahan on 21/11/2026.
//

import Foundation
import Testing
import XCUIAutomation

struct SearchScreen: Screen {
    enum ResultKind: String {
        case aiLanguage
        case smartFilter
        case communityList
        case allowFilter
        case denyFilter
        case languageFilter
        case help
        case action
    }

    enum Destination {
        case filter(String)
        case screenTitled(String)
        case expandedCommunityList
        case faqAnswer(String)
        case aiFiltering(Language)
        case filterTester
        case home(SmartFilter)
    }

    let app: XCUIApplication

    private let landingTimeout: TimeInterval = 8
    private let reopenTimeout: TimeInterval = 2

    func drillDown(searching query: String, to title: String, kind: ResultKind, landsOn destination: Destination) throws {
        try self.step("Search \"\(query)\" and open the \(kind.rawValue) result \"\(title)\"") {
            try self.search(query)
            let result = self.app.buttons["\(TestIdentifier.searchResult.rawValue)-\(kind.rawValue)-\(title)"].firstMatch
            try #require(result.waitForExistence(timeout: 5), "No \(kind.rawValue) result \"\(title)\" for \"\(query)\"")
            result.tap()

            try #require(self.element(of: destination).waitForExistence(timeout: self.landingTimeout),
                          "Opening \"\(title)\" did not land on \(destination)")
            if let viewModel = self.viewModel(of: destination) {
                self.recordOpening(of: viewModel)
            }
            self.leave(destination)
            try self.expectSearchClosed()
        }
    }

    func reopen(expecting query: String) throws {
        try self.step("Reopen search and find \"\(query)\" restored") {
            let field = self.searchField
            field.tap()
            try #require(field.waitForValue(query), "Search reopened with \"\(field.value as? String ?? "")\" instead of \"\(query)\"")
            try #require(self.anyResult.waitForExistence(timeout: 5), "The restored search shows no results")
        }
    }

    func retype(_ letters: String, completingTo completion: String) throws {
        try self.step("Clear search, type \"\(letters)\" and get \"\(completion)\" after every letter") {
            let field = self.searchField
            let clearButton = field.buttons.firstMatch
            let clearButtonClosesSearch = self.usesSplitLayout
            if clearButtonClosesSearch {
                field.typeText(XCUIKeyboardKey.delete.rawValue)
            }
            else {
                clearButton.tap()
            }
            try #require(clearButton.waitForNonExistence(timeout: 5), "Search did not clear")
            for letter in letters {
                field.typeText(String(letter))
                try #require(field.waitForValue(completion),
                             "After \"\(letter)\" of \"\(letters)\" search shows \"\(field.value as? String ?? "")\" instead of \"\(completion)\"")
            }
        }
    }

    func close() throws {
        try self.step("Close search") {
            try self.endSheetSearch(revealing: self.app.buttons[.appMenuButton])
        }
    }


    //MARK: - Private -
    private var searchField: XCUIElement {
        return self.app.searchFields.firstMatch
    }

    private var anyResult: XCUIElement {
        let predicate = NSPredicate(format: "identifier BEGINSWITH %@", TestIdentifier.searchResult.rawValue)
        return self.app.buttons.matching(predicate).firstMatch
    }

    private func search(_ query: String) throws {
        try #require(self.searchField.waitForExistence(timeout: 5), "Home has no search field")
        try self.type(query, into: self.searchField)
    }

    private func element(of destination: Destination) -> XCUIElement {
        let element: XCUIElement
        switch destination {
        case .filter(let text):
            element = self.app.collectionViews.textFields[text].firstMatch
        case .screenTitled(let title):
            element = self.app.navigationBars[title].firstMatch
        case .expandedCommunityList:
            element = self.app.descendants(matching: .any)[.communityListDetails]
        case .faqAnswer(let faq):
            element = self.app.descendants(matching: .any)["\(TestIdentifier.faqAnswer.rawValue)-\(faq)"].firstMatch
        case .aiFiltering(let language):
            element = self.app.switches[language.element].firstMatch
        case .filterTester:
            element = self.app.textFields[.testSenderInput]
        case .home(let smartFilter):
            element = self.app.switches[smartFilter.element]
        }
        return element
    }

    private func viewModel(of destination: Destination) -> String? {
        let viewModel: String?
        switch destination {
        case .filter:
            viewModel = FilterListScreen.viewModel
        case .expandedCommunityList:
            viewModel = CommunityListsScreen.viewModel
        case .faqAnswer:
            viewModel = FAQScreen.viewModel
        case .aiFiltering:
            viewModel = AIFilteringScreen.viewModel
        case .filterTester:
            viewModel = FilterTesterScreen.viewModel
        case .screenTitled, .home:
            viewModel = nil
        }
        return viewModel
    }

    private func leave(_ destination: Destination) {
        switch destination {
        case .filter, .screenTitled, .expandedCommunityList, .aiFiltering:
            self.backToHome()
        case .faqAnswer, .filterTester:
            self.app.buttons[.closeButton].tap()
        case .home:
            break
        }
    }

    private func expectSearchClosed() throws {
        try #require(self.anyResult.waitForNonExistence(timeout: 5), "Search results are still showing after the drill-down")
        try #require(!self.anyResult.waitForExistence(timeout: self.reopenTimeout), "Search opened again after going back to Home")
    }
}
