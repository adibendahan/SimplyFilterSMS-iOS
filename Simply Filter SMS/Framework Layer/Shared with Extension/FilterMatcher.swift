//
//  FilterMatcher.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 05/12/2026.
//

import Foundation

enum FilterMatcher {

    //MARK: - Public API -

    static func isMatching(text: String, target: FilterTarget, matching: FilterMatching, filterCase: FilterCase, body: String, sender: String?) -> Bool {
        let messages: [String]
        switch target {
        case .all:
            messages = [body, sender].compactMap { $0 }
        case .sender:
            messages = [sender].compactMap { $0 }
        case .body:
            messages = [body]
        }
        let isMatching: Bool
        if matching == .regex {
            let regexMessages: [String]
            if target == .all, let sender {
                let joinedMessage = body + " " + sender
                regexMessages = messages + [joinedMessage]
            } else {
                regexMessages = messages
            }
            isMatching = self.isMatchingRegex(text, in: regexMessages)
        } else {
            isMatching = messages.contains { message in
                return self.isMatchingText(text, matching: matching, filterCase: filterCase, in: message)
            }
        }
        return isMatching
    }


    //MARK: - Private -

    private static func isMatchingRegex(_ pattern: String, in messages: [String]) -> Bool {
        var isMatching = false
        do {
            let regex = try Regex(pattern)
            isMatching = messages.contains { message in
                return message.contains(regex)
            }
        } catch {
            Log.error("invalid regex, text: \(private: pattern) → no match", error: error)
        }
        return isMatching
    }

    private static func isMatchingText(_ text: String, matching: FilterMatching, filterCase: FilterCase, in message: String) -> Bool {
        var messageForEvaluation = message
        var textForEvaluation = text
        if filterCase == .caseInsensitive {
            messageForEvaluation = messageForEvaluation.lowercased()
            textForEvaluation = textForEvaluation.lowercased()
        }
        guard matching == .exact else {
            return messageForEvaluation.contains(textForEvaluation)
        }
        var isMatching = false
        var searchRange = messageForEvaluation.startIndex..<messageForEvaluation.endIndex
        while !isMatching,
              let range = messageForEvaluation.range(of: textForEvaluation, options: filterCase.compareOption, range: searchRange) {
            isMatching = self.isWholeWord(range, in: messageForEvaluation)
            let nextSearchStart = messageForEvaluation.index(after: range.lowerBound)
            searchRange = nextSearchStart..<messageForEvaluation.endIndex
        }
        return isMatching
    }

    private static func isWholeWord(_ range: Range<String.Index>, in message: String) -> Bool {
        let hasWordCharacterBefore: Bool
        if range.lowerBound > message.startIndex {
            let indexBefore = message.index(before: range.lowerBound)
            hasWordCharacterBefore = self.isWordCharacter(message[indexBefore])
        } else {
            hasWordCharacterBefore = false
        }
        let hasWordCharacterAfter: Bool
        if range.upperBound < message.endIndex {
            hasWordCharacterAfter = self.isWordCharacter(message[range.upperBound])
        } else {
            hasWordCharacterAfter = false
        }
        return !hasWordCharacterBefore && !hasWordCharacterAfter
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        return character.isLetter || character.isNumber
    }
}
