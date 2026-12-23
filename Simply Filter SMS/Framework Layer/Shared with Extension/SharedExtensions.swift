//
//  Extensions.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 11/01/2022.
//

import Foundation
import NaturalLanguage
import IdentityLookup

extension Collection {
    
    subscript (safe index: Index) -> Element? {
        return indices.contains(index) ? self[index] : nil
    }
}

extension Locale {
    static func listLocale(from identifier: String?) -> Locale? {
        guard let identifier else { return nil }
        let locale = Locale(identifier: identifier)
        guard let languageCode = locale.language.languageCode, languageCode.isISOLanguage else { return nil }
        if let region = locale.region, !region.isISORegion {
            return nil
        }
        return locale
    }
}

extension Sequence where Element: Hashable {
    func uniqued() -> [Element] {
        var seenElements: Set<Element> = []
        return self.filter { seenElements.insert($0).inserted }
    }
}

#if !REPORTING_EXTENSION
extension Filter {

    var filterType: FilterType {
        get {
            return FilterType(rawValue: self.type) ?? .deny
        }
        set {
            self.type = newValue.rawValue
        }
    }

    var blockedLanguage: NLLanguage? {
        guard self.filterType == .denyLanguage else { return nil }
        let language = NLLanguage(filterText: self.text)
        return language == .undetermined ? nil : language
    }

    var messageFolder: MessageFolder {
        get {
            return MessageFolder(rawValue: self.folderType) ?? .junk
        }
        set {
            self.folderType = newValue.rawValue
        }
    }

    var filterMatching: FilterMatching {
        get {
            return FilterMatching(rawValue: self.matchingValue) ?? .contains
        }
        set {
            self.matchingValue = newValue.rawValue
        }
    }

    var filterCase: FilterCase {
        get {
            return FilterCase(rawValue: self.caseValue) ?? .caseInsensitive
        }
        set {
            self.caseValue = newValue.rawValue
        }
    }

    var filterTarget: FilterTarget {
        get {
            return FilterTarget(rawValue: self.targetValue) ?? .all
        }
        set {
            self.targetValue = newValue.rawValue
        }
    }

    var signature: FilterSignature {
        return FilterSignature(text: self.text ?? "",
                               filterTarget: self.filterTarget,
                               filterMatching: self.filterMatching,
                               filterCase: self.filterCase)
    }
}

extension AutomaticFiltersRule {
    var smartFilterType: SmartFilterType? {
        get {
            return SmartFilterType(rawValue: self.ruleId)
        }
        set {
            self.ruleId = newValue?.rawValue ?? -1
        }
    }
}
#endif


extension NLLanguage: @retroactive Identifiable {
    public var id: String {
        self.rawValue
    }
    
    
    init(filterText: String?) {
        var language = NLLanguage.undetermined
        let langName = filterText?.split(separator: ":")[safe: 1] ?? "unknown"
        for supportedLanguage in NLLanguage.allSupportedCases {
            let realLangName = Locale(identifier: "en_US").localizedString(forIdentifier: supportedLanguage.rawValue)?.lowercased() ?? "unknown"
            
            if langName == realLangName {
                language = supportedLanguage
                break
            }
        }
        self = language
    }
    
    static let allSupportedCases: [NLLanguage] = [.amharic, .arabic, .armenian, .bengali, .bulgarian, .burmese,
                                                  .catalan, .cherokee, .croatian, .czech, .danish, .dutch,
                                                  .english, .finnish, .french, .georgian, .german, .greek,
                                                  .gujarati, .hebrew, .hindi, .hungarian, .icelandic,
                                                  .indonesian, .italian, .japanese, .kannada, .kazakh, .khmer,
                                                  .korean, .lao, .malay, .malayalam, .marathi, .mongolian,
                                                  .norwegian, .oriya, .persian, .polish, .portuguese, .punjabi,
                                                  .romanian, .russian, .simplifiedChinese, .sinhalese, .slovak,
                                                  .spanish, .swedish, .tamil, .telugu, .thai, .tibetan,
                                                  .traditionalChinese, .turkish, .ukrainian, .urdu, .vietnamese]

    static func dominantLanguage(for string: String) -> NLLanguage? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(string)
        return recognizer.dominantLanguage
    }
        
    var filterText: String {
        guard NLLanguage.allSupportedCases.contains(self) else { return "$lang:unknown" }
        let langName = Locale(identifier: "en_US").localizedString(forIdentifier: self.rawValue) ?? "unknown"
        return "$lang:\(langName.lowercased())"
    }
    
    var localizedName: String? {
        return Locale.current.localizedString(forIdentifier: self.rawValue)
    }

    var nativeName: String? {
        let nativeLocale = Locale(identifier: self.rawValue)
        let nativeName = nativeLocale.localizedString(forIdentifier: self.rawValue)
        return nativeName?.capitalized(with: nativeLocale)
    }
}


#if os(iOS)
extension ILMessageFilterAction {
    var isFiltered: Bool {
        switch self {
        case .none:
            return false
        case .allow, .junk, .filter, .promotion, .transaction:
            return true
        @unknown default:
            return false
        }
    }

    var logName: String {
        switch self {
        case .none:
            return "none"
        case .allow:
            return "allow"
        case .junk:
            return "junk"
        case .filter:
            return "filter"
        case .promotion:
            return "promotion"
        case .transaction:
            return "transaction"
        @unknown default:
            return "unknown"
        }
    }
    
    #if DEBUG
    var debugName: String {
        switch self {
        case .none:
            return "None"
        case .allow:
            return "Allow"
        case .junk:
            return "Junk"
        case .filter:
            return "Filter"
        case .promotion:
            return "Promotion"
        case .transaction:
            return "Transaction"
        @unknown default:
            return "Unknown"
        }
    }
    #endif // DEBUG
}
#endif // os(iOS)

extension String {
    var containsLink: Bool {
        let detector: NSDataDetector
        do {
            detector = try NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        } catch {
            Log.fault("link detector unavailable → no link", error: error)
            return false
        }
        let matches = detector.matches(in: self, options: [], range: NSRange(location: 0, length: self.utf16.count))
        let filteredMatches = matches.filter({ $0.url?.isMailToScheme == false })
        
        return !filteredMatches.isEmpty
    }
    
    var containsEmail: Bool {
        return self.contains("@") && self.contains(".")
    }
    
    var containsEmoji: Bool { self.contains { $0.isEmoji } }
}

extension URL {
    var isMailToScheme: Bool {
        return self.scheme?.lowercased() == "mailto"
    }
}

extension Character {

    var isSimpleEmoji: Bool {
        guard let firstScalar = self.unicodeScalars.first else { return false }
        return firstScalar.properties.isEmoji && firstScalar.value > 0x238C
    }

    var isCombinedIntoEmoji: Bool {
        return self.unicodeScalars.count > 1 && self.unicodeScalars.first?.properties.isEmoji ?? false
    }

    var isEmoji: Bool { self.isSimpleEmoji || self.isCombinedIntoEmoji }
}

extension FilterType {
    var exportKey: String {
        switch self {
        case .deny:
            return "deny"
        case .allow:
            return "allow"
        case .denyLanguage:
            return "denyLanguage"
        }
    }

    init?(exportKey: String?) {
        switch exportKey {
        case "deny":
            self = .deny
        case "allow":
            self = .allow
        case "denyLanguage":
            self = .denyLanguage
        default:
            return nil
        }
    }
}

extension MessageFolder {
    var exportKey: String {
        switch self {
        case .junk:
            return "junk"
        case .transaction:
            return "transaction"
        case .promotion:
            return "promotion"
        }
    }

    init?(exportKey: String?) {
        switch exportKey {
        case "junk":
            self = .junk
        case "transaction":
            self = .transaction
        case "promotion":
            self = .promotion
        default:
            return nil
        }
    }

    func exportKey(for type: FilterType) -> String? {
        return type.supportsFolders ? self.exportKey : nil
    }

    init?(exportKey: String?, for type: FilterType) {
        guard type.supportsFolders else {
            self = .junk
            return
        }
        self.init(exportKey: exportKey)
    }
}

extension FilterTarget {
    var exportKey: String {
        switch self {
        case .all:
            return "all"
        case .sender:
            return "sender"
        case .body:
            return "body"
        }
    }

    init?(exportKey: String?) {
        switch exportKey {
        case "all":
            self = .all
        case "sender":
            self = .sender
        case "body":
            self = .body
        default:
            return nil
        }
    }
}

extension FilterMatching {
    var exportKey: String {
        switch self {
        case .contains:
            return "contains"
        case .exact:
            return "exact"
        case .regex:
            return "regex"
        }
    }

    init?(exportKey: String?) {
        switch exportKey {
        case "contains":
            self = .contains
        case "exact":
            self = .exact
        case "regex":
            self = .regex
        default:
            return nil
        }
    }
}

extension FilterCase {
    var exportKey: String {
        switch self {
        case .caseInsensitive:
            return "insensitive"
        case .caseSensitive:
            return "sensitive"
        }
    }

    init?(exportKey: String?) {
        switch exportKey {
        case "insensitive":
            self = .caseInsensitive
        case "sensitive":
            self = .caseSensitive
        default:
            return nil
        }
    }

    func exportKey(for matching: FilterMatching) -> String? {
        return matching.definesOwnCase ? nil : self.exportKey
    }

    init?(exportKey: String?, for matching: FilterMatching) {
        guard !matching.definesOwnCase else {
            self = .caseInsensitive
            return
        }
        self.init(exportKey: exportKey)
    }
}

postfix operator ~
postfix func ~ (string: String.LocalizationValue) -> String {
    return String(localized: string)
}
