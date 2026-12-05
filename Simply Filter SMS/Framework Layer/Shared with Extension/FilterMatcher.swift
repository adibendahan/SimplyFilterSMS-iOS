//
//  FilterMatcher.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 05/12/2026.
//

import Foundation

enum FilterMatcher {

    //MARK: - Public API -

    static func isMatching(text: String, target: FilterTarget, matching: FilterMatching, filterCase: FilterCase, body: String, sender: String) -> Bool {
        var messageForEvaluation = ""
        var textForEvaluation = text
        switch target {
        case .all:
            messageForEvaluation = body + " " + sender
        case .sender:
            messageForEvaluation = sender
        case .body:
            messageForEvaluation = body
        }
        if matching == .regex {
            do {
                let regex = try Regex(textForEvaluation)
                return messageForEvaluation.contains(regex)
            } catch {
                Log.error("invalid regex, text: \(private: textForEvaluation) → no match", error: error)
                return false
            }
        }
        if filterCase == .caseInsensitive {
            messageForEvaluation = messageForEvaluation.lowercased()
            textForEvaluation = textForEvaluation.lowercased()
        }
        guard matching == .exact else {
            return messageForEvaluation.contains(textForEvaluation)
        }
        var isMatching = false
        guard let range = messageForEvaluation.range(of: textForEvaluation, options: filterCase.compareOption) else { return isMatching }
        let nsRange = NSRange(range, in: messageForEvaluation)
        isMatching = true
        if nsRange.location > 0,
           let indexBefore = messageForEvaluation.index(at: nsRange.location - 1),
           messageForEvaluation[indexBefore].isLetter {
            isMatching = false
        }
        if isMatching,
           nsRange.location + nsRange.length < messageForEvaluation.count,
           let indexAfter = messageForEvaluation.index(at: nsRange.location + nsRange.length),
           messageForEvaluation[indexAfter].isLetter {
            isMatching = false
        }
        return isMatching
    }
}
