//
//  StayReachableManager.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 24/11/2026.
//

import Foundation

@MainActor
class StayReachableManager: StayReachableManagerProtocol {

    //MARK: - Initialization -
    init(persistenceManager: PersistenceManagerProtocol,
         defaultsManager: DefaultsManagerProtocol) {
        self.persistenceManager = persistenceManager
        self.defaultsManager = defaultsManager
    }


    //MARK: - Public API (StayReachableManagerProtocol) -
    func rememberedSections(in filters: [Filter]) -> [StayReachableSection] {
        var sections: [StayReachableSection] = []
        for storedSection in self.defaultsManager.stayReachableFilterIDs {
            guard let identifier = storedSection[Self.languageKey] else { continue }
            var section = StayReachableSection(language: Locale.LanguageCode(identifier))
            section.rememberedLanguage = section.language
            for field in StayReachableField.allCases {
                guard let filterID = storedSection[field.rawValue],
                      let filter = filters.first(where: { $0.uuid?.uuidString == filterID }) else { continue }
                section[keyPath: field.keyPath] = filter.text ?? ""
                section.restoredFilters[field] = filter
            }
            guard !section.isBlank else { continue }
            sections.append(section)
        }
        Log.debug("remembered sections loaded, stored: \(self.defaultsManager.stayReachableFilterIDs.count), restored: \(sections.map(\.language.identifier))")
        return sections
    }

    func isAlreadyAllowed(_ text: String, excluding ownFilter: Filter?, in filters: [Filter]) -> Bool {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedText.count >= kMinimumFilterLength else { return false }
        let signature = Self.allowSignature(for: trimmedText)
        let otherFilters = filters.filter { $0 != ownFilter }
        return otherFilters.contains { signature.isDuplicate(of: $0.signature) }
    }

    func save(_ sections: [StayReachableSection]) {
        let claimedSections = self.claimingFiltersByText(in: sections)
        self.deleteUnclaimedFilters(of: sections, claimedSections: claimedSections)
        for section in claimedSections {
            for field in StayReachableField.allCases {
                let trimmedText = section.trimmedText(field)
                guard trimmedText.count >= kMinimumFilterLength, !section.isUnchanged(field) else { continue }
                if let restoredFilter = section.restoredFilters[field] {
                    self.persistenceManager.updateFilter(restoredFilter, filterText: trimmedText)
                } else {
                    let signature = Self.allowSignature(for: trimmedText)
                    _ = self.persistenceManager.addFilter(text: signature.text,
                                                          type: .allow,
                                                          denyFolder: .junk,
                                                          filterTarget: signature.filterTarget,
                                                          filterMatching: signature.filterMatching,
                                                          filterCase: signature.filterCase)
                }
            }
        }
        self.rememberFilterIDs(for: claimedSections)
    }

    func delete(_ section: StayReachableSection, keepingFiltersOf otherSections: [StayReachableSection]) {
        let sharedFilters = Set(Self.restoredFilters(of: otherSections))
        let unsharedFilters = Set(Self.restoredFilters(of: [section])).subtracting(sharedFilters)
        let identifier = section.rememberedLanguage?.identifier
        Log.debug("language deleted, language: \(section.language.identifier), remembered: \(identifier), filters: \(unsharedFilters.count), kept for other languages: \(section.restoredFilters.count - unsharedFilters.count)")
        self.defaultsManager.stayReachableFilterIDs.removeAll { $0[Self.languageKey] == identifier }
        guard !unsharedFilters.isEmpty else { return }
        self.persistenceManager.deleteFilters(unsharedFilters)
    }


    //MARK: - Private -
    private let persistenceManager: PersistenceManagerProtocol
    private var defaultsManager: DefaultsManagerProtocol

    private static let languageKey = "language"

    private static func allowSignature(for text: String) -> FilterSignature {
        return FilterSignature(text: text,
                               filterTarget: .all,
                               filterMatching: .exact,
                               filterCase: .caseInsensitive)
    }

    private static func restoredFilters(of sections: [StayReachableSection]) -> [Filter] {
        return sections.flatMap { section in
            return StayReachableField.allCases.compactMap { section.restoredFilters[$0] }
        }
    }

    private func claimingFiltersByText(in sections: [StayReachableSection]) -> [StayReachableSection] {
        var unclaimedFilters = Self.restoredFilters(of: sections)
        var claimedSections = sections
        for index in claimedSections.indices {
            claimedSections[index].restoredFilters = [:]
        }

        func claimFilters(_ isClaimed: (Filter, StayReachableSection, StayReachableField) -> Bool) {
            for (index, section) in sections.enumerated() {
                for field in StayReachableField.allCases {
                    let needsFilter = !section.trimmedText(field).isEmpty && !claimedSections[index].hasRestoredFilter(field)
                    guard needsFilter,
                          let filter = unclaimedFilters.first(where: { isClaimed($0, section, field) }) else { continue }
                    claimedSections[index].restoredFilters[field] = filter
                    unclaimedFilters.removeAll { $0 == filter }
                }
            }
        }

        claimFilters { filter, section, field in
            return filter == section.restoredFilters[field] && section.isUnchanged(field)
        }
        claimFilters { filter, section, field in
            return Self.allowSignature(for: section.trimmedText(field)).isDuplicate(of: filter.signature)
        }
        claimFilters { filter, section, field in
            return filter == section.restoredFilters[field]
        }
        return claimedSections
    }

    private func deleteUnclaimedFilters(of sections: [StayReachableSection], claimedSections: [StayReachableSection]) {
        let claimedFilters = Set(Self.restoredFilters(of: claimedSections))
        let unclaimedFilters = Set(Self.restoredFilters(of: sections)).subtracting(claimedFilters)
        guard !unclaimedFilters.isEmpty else { return }
        Log.debug("restored texts no longer used, texts: \(unclaimedFilters.map { $0.text ?? "" }) → deleting their filters")
        self.persistenceManager.deleteFilters(unclaimedFilters)
    }

    private func rememberFilterIDs(for sections: [StayReachableSection]) {
        let allowFilters = self.persistenceManager.fetchFilterRecords(for: .allow)
        var storedSections: [[String: String]] = []
        for section in sections {
            var filterIDs: [String: String] = [:]
            for field in StayReachableField.allCases {
                let trimmedText = section.trimmedText(field)
                guard trimmedText.count >= kMinimumFilterLength else { continue }
                let signature = Self.allowSignature(for: trimmedText)
                let matchingFilter = allowFilters.first { signature.isDuplicate(of: $0.signature) }
                let filter = section.restoredFilters[field] ?? matchingFilter
                guard let filterID = filter?.uuid?.uuidString else { continue }
                filterIDs[field.rawValue] = filterID
            }
            guard !filterIDs.isEmpty else { continue }
            filterIDs[Self.languageKey] = section.language.identifier
            storedSections.append(filterIDs)
        }
        self.defaultsManager.stayReachableFilterIDs = storedSections
        Log.debug("filter IDs remembered, sections: \(storedSections.compactMap { $0[Self.languageKey] })")
    }
}
