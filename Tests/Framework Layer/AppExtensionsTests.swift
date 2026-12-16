//
//  AppExtensionsTests.swift
//  Tests
//
//  Created by Adi Ben-Dahan on 16/12/2026.
//

import Foundation
import Testing
@testable import Simply_Filter_SMS

@MainActor
struct AppExtensionsTests {

    //MARK: Tests
    @Test(arguments: [
        ("https://www.example.com/", "example.com"),
        ("http://example.com/lists", "example.com/lists"),
        ("https://lists.example.com/www.html", "lists.example.com/www.html")
    ])
    func `A shown link drops its scheme and trailing slash`(link: String, expectedLink: String) throws {
        let url = try #require(URL(string: link))
        #expect(url.displayLink == expectedLink)
    }

    @Test(arguments: [
        ("https://github.com/example/lists", true),
        ("https://www.GitHub.com/example", true),
        ("https://example.github.io/lists", true),
        ("https://notgithub.com", false),
        ("https://github.com.example.com", false)
    ])
    func `GitHub links are recognized`(link: String, isGitHubLink: Bool) throws {
        let url = try #require(URL(string: link))
        #expect(url.isGitHubLink == isGitHubLink)
    }

    @Test(arguments: [
        ("https://example.com", true),
        ("HTTP://example.com", true),
        ("https://apps.apple.com/app/id1603222959", false),
        ("mailto:someone@example.com", false),
        ("sfs://filters", false)
    ])
    func `Only web links outside the App Store open in the in-app browser`(link: String, opensInAppBrowser: Bool) throws {
        let url = try #require(URL(string: link))
        #expect(url.opensInAppBrowser == opensInAppBrowser)
    }

    @Test(arguments: ["https://example.com/a(b)?", "^\\d{5}$", "[unclosed", "הלוואה|מבצע", ""])
    func `Highlighting a regex keeps its text`(text: String) {
        #expect(String(text.highlightedAsRegex.characters) == text)
    }
}
