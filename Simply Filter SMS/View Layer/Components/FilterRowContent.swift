//
//  FilterRowContent.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 04/12/2026.
//

import Foundation


//MARK: - Public API -
enum FilterRowContent {

    static func leadingIconName(type: FilterType, target: FilterTarget, folder: MessageFolder) -> String {
        let iconName: String
        if type == .denyLanguage {
            iconName = folder.iconName
        } else {
            iconName = target.icon
        }
        return iconName
    }

    static func optionIconNames(matching: FilterMatching, filterCase: FilterCase) -> [String] {
        var names: [String] = []
        if matching == .exact {
            names.append(FilterMatching.exact.icon)
        }
        if Self.isCaseSensitive(matching: matching, filterCase: filterCase) {
            names.append(FilterCase.caseSensitive.icon)
        }
        return names
    }

    static func optionsSummary(target: FilterTarget, matching: FilterMatching, filterCase: FilterCase) -> String {
        let sentence: String
        switch (target, matching) {
        case (.all, .contains):
            sentence = "filterSummary_all_contains"~
        case (.all, .exact):
            sentence = "filterSummary_all_exact"~
        case (.all, .regex):
            sentence = "filterSummary_all_regex"~
        case (.sender, .contains):
            sentence = "filterSummary_sender_contains"~
        case (.sender, .exact):
            sentence = "filterSummary_sender_exact"~
        case (.sender, .regex):
            sentence = "filterSummary_sender_regex"~
        case (.body, .contains):
            sentence = "filterSummary_body_contains"~
        case (.body, .exact):
            sentence = "filterSummary_body_exact"~
        case (.body, .regex):
            sentence = "filterSummary_body_regex"~
        }
        let isCaseSensitive = Self.isCaseSensitive(matching: matching, filterCase: filterCase)
        let summary = isCaseSensitive ? String.localizedStringWithFormat("filterSummary_caseSensitive"~, sentence) : sentence
        return summary
    }


    //MARK: - Private -
    private static func isCaseSensitive(matching: FilterMatching, filterCase: FilterCase) -> Bool {
        return matching != .regex && filterCase == .caseSensitive
    }
}
