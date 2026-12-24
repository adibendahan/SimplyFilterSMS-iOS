//
//  CountryListView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 13/03/2026.
//

import SwiftUI


//MARK: - View -
struct CountryListView: View {

    @State private var model: ViewModel

    @Environment(\.dismiss)
    var dismiss

    init(model: ViewModel = ViewModel()) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
        List {
            Section {
                Text(.init("autoFilter_countryAllowlist_explanation"~))
                    .font(.small)
                    .foregroundStyle(Color.textSecondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: AppDesign.Spacing.edge, leading: 0, bottom: AppDesign.Spacing.edge, trailing: 0))
            }

            let selected = model.selectedEntries
            let unselected = model.unselectedEntries

            if !selected.isEmpty {
                Section(header: Text(String.localizedStringWithFormat("autoFilter_countryAllowlist_section_allowed"~, selected.count))
                    .accessibilityAddTraits(.isHeader)) {
                    ForEach(selected, id: \.callingCode) { [weak model = self.model] entry in
                        Self.rowView(entry, in: model)
                    }
                }
            }

            if !unselected.isEmpty {
                Section(header: Text(String.localizedStringWithFormat("autoFilter_countryAllowlist_section_blocked"~, unselected.count))
                    .accessibilityAddTraits(.isHeader)) {
                    ForEach(unselected, id: \.callingCode) { [weak model = self.model] entry in
                        Self.rowView(entry, in: model)
                    }
                }
            }

            if unselected.isEmpty && selected.isEmpty {
                Section {
                    Text("general_noResults"~)
                        .foregroundStyle(Color.textSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("autoFilter_countryAllowlist"~)
        .navigationBarTitleDisplayMode(.large)
        .searchable(text: $model.weak(\.searchQuery), prompt: "general_search"~)
        .animation(.default, value: model.selectedEntries.map(\.callingCode))
        .animation(.default, value: model.unselectedEntries.map(\.callingCode))
        .toolbar {
            ToolbarItem {
                Button { [dismiss] in
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .foregroundStyle(Color.textSecondary)
                }
                .tint(.primary)
                .accessibilityLabel("general_close"~)
                .accessibilityIdentifier(TestIdentifier.closeButton.rawValue)
                .contentShape(Rectangle())
            }
        }
        } // NavigationStack
    }

    @ViewBuilder
    private static func rowView(_ entry: CallingCodeEntry, in model: ViewModel?) -> some View {
        let isSelected = model?.isSelected(entry) ?? false
        Button { [weak model] in
            model?.toggleSelection(entry)
        } label: {
            AdaptiveRow(stackedTrailingAlignment: .trailing) {
                Text(entry.flagEmoji)
                    .font(.hero)
                    .accessibilityHidden(true)
                    .adaptiveIconColumn()
            } content: {
                VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                    Text(entry.displayName)
                        .foregroundStyle(Color.text)
                    Text(entry.callingCode)
                        .font(.tiny)
                        .foregroundStyle(Color.textSecondary)
                }
            } trailing: {
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                        .font(.plain.bold())
                }
            }
            .background(ListCellHighlight())
        }
        .accessibilityIdentifier(TestIdentifier.countryRow.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}


//MARK: - ViewModel -
extension CountryListView {

    @Observable
    class ViewModel: BaseViewModel {
        var searchQuery: String = "" {
            didSet { updateFilteredEntries() }
        }
        private(set) var selectedEntries: [CallingCodeEntry] = []
        private(set) var unselectedEntries: [CallingCodeEntry] = []

        private let rule: SmartFilterType
        private var selectedCodes: Set<String> = []
        @ObservationIgnored private var allEntries: [CallingCodeEntry] = []
        @ObservationIgnored private var localizedNames: [String: [String]] = [:]
        @ObservationIgnored private var localeLanguageRegions: Set<String> = []

        init(rule: SmartFilterType = .countryAllowlist,
             appManager: AppManagerProtocol = AppManager.shared) {
            self.rule = rule
            super.init(appManager: appManager)

            let languageCode = Locale.current.language.languageCode?.identifier ?? ""
            self.localeLanguageRegions = Self.primaryRegions(for: languageCode)

            self.allEntries = CallingCodeEntry.allCases
                .sorted { self.sortKey($0) < self.sortKey($1) }

            for entry in self.allEntries {
                let names = entry.isoCountryCodes.compactMap {
                    Locale.current.localizedString(forRegionCode: $0)
                }
                localizedNames[entry.callingCode] = names
            }

            let stored = appManager.smartFilterManager.selectedCountries(for: rule)
            self.selectedCodes = Set(stored)

            updateFilteredEntries()
        }

        func isSelected(_ entry: CallingCodeEntry) -> Bool {
            selectedCodes.contains(entry.callingCode)
        }

        func toggleSelection(_ entry: CallingCodeEntry) {
            if selectedCodes.contains(entry.callingCode) {
                selectedCodes.remove(entry.callingCode)
            } else {
                selectedCodes.insert(entry.callingCode)
            }
            appManager.smartFilterManager.setSelectedCountries(Array(selectedCodes), for: rule)
            withAnimation {
                updateFilteredEntries()
            }
        }

        // MARK: - Private

        private static func primaryRegions(for languageCode: String) -> Set<String> {
            guard !languageCode.isEmpty else { return [] }
            return Set(Locale.Region.isoRegions.compactMap { region -> String? in
                let regionCode = region.identifier
                let maximal = Locale.Language(identifier: "und-\(regionCode)").maximalIdentifier
                guard let primary = maximal.split(separator: "-").first,
                      String(primary) == languageCode else { return nil }
                return regionCode
            })
        }

        private func sortKey(_ entry: CallingCodeEntry) -> (Int, Int) {
            let numeric = Int(entry.callingCode.dropFirst()) ?? Int.max
            switch entry.callingCode {
            case "+972":
                return (0, numeric)
            default:
                if entry.isoCountryCodes.contains(where: { localeLanguageRegions.contains($0) }) {
                    return (1, numeric)
                }
                return (2, numeric)
            }
        }

        private func updateFilteredEntries() {
            let query = searchQuery.trimmingCharacters(in: .whitespaces)
            let matches: [CallingCodeEntry]
            if query.isEmpty {
                matches = allEntries
            } else {
                matches = allEntries.filter { entry in
                    entry.displayName.localizedCaseInsensitiveContains(query) ||
                    entry.callingCode.contains(query) ||
                    entry.isoCountryCodes.contains { $0.caseInsensitiveCompare(query) == .orderedSame } ||
                    (localizedNames[entry.callingCode] ?? []).contains { $0.localizedCaseInsensitiveContains(query) }
                }
            }
            selectedEntries = matches.filter { selectedCodes.contains($0.callingCode) }
            unselectedEntries = matches.filter { !selectedCodes.contains($0.callingCode) }
        }
    }
}


//MARK: - Preview -
#Preview {
    CountryListView(model: CountryListView.ViewModel(appManager: AppManager.previews))
}
