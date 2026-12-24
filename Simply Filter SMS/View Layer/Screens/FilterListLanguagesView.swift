//
//  FilterListLanguagesView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 11/01/2022.
//

import SwiftUI
import NaturalLanguage


//MARK: - View -
struct FilterListLanguagesView: View {

    @State private var model: ViewModel

    @State private var headerCollapse: CGFloat = 0

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        List {
            Section {
                FeatureStatusHeader(feature: .aiFiltering,
                                    isOn: self.model.activeLanguagesCount > 0,
                                    badge: self.model.badge,
                                    collapseProgress: self.headerCollapse)
            }

            Section {
                let languages = self.model.languages
                let nativeNames = self.model.nativeNames
                let ruleCountTexts = self.model.ruleCountTexts
                let revealedLanguage = self.model.revealedLanguage
                ForEach (languages.indices, id: \.self) { [weak model = self.model] index in
                    let language = languages[index].item

                    if let localizedName = language.localizedName {
                        let nativeName = nativeNames[language]
                        let ruleCountText = ruleCountTexts[language]
                        let spokenParts = [localizedName, nativeName, ruleCountText].compactMap { $0 }

                        let isOn = Binding(get: { model?.languages[index].state ?? false },
                                           set: { model?.setLanguage(at: index, isOn: $0) })
                        AdaptiveToggle(isOn: isOn) {
                            Self.languageLabel(name: localizedName, nativeName: nativeName, ruleCountText: ruleCountText)
                                .accessibilityLabel(spokenParts.joined(separator: ", "))
                        }
                        .accessibilityIdentifier("\(TestIdentifier.filterListLanguageToggle.rawValue)-\(language.rawValue)")
                        .revealHighlight(isRevealed: revealedLanguage == language)
                    }
                }

                if self.model.languages.isEmpty {
                    if !self.model.isLoading {
                        if self.model.isOnline {
                            ContentUnavailableView("autoFilter_errorTitle"~,
                                                   systemImage: "wifi.exclamationmark",
                                                   description: Text("autoFilter_error"~))
                        } else {
                            ContentUnavailableView("autoFilter_offlineTitle"~,
                                                   systemImage: "wifi.slash",
                                                   description: Text("autoFilter_empty"~))
                        }
                    }
                    else {
                        ProgressView()
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding()
                    }
                }

            } footer: {
                Text(self.model.footer)
                    .multilineTextAlignment(.leading)
            } // Section

            Section {
                Button { [weak model = self.model] in
                    model?.sheetScreen = .enableReportingExtension
                } label: {
                    Label {
                        Text("autoFilter_improveAIFiltering"~)
                    } icon: {
                        Image(systemName: "wand.and.stars")
                            .foregroundStyle(.tint)
                    }
                    .background(ListCellHighlight())
                }
                .foregroundStyle(Color.text)
            } footer: {
                Text("autoFilter_improveFooter"~)
                    .multilineTextAlignment(.leading)
            } // Section
        } // List
        .modifier(FeatureStatusHeader.CollapseTracker(progress: self.$headerCollapse))
        .listStyle(.insetGrouped)
        .navigationTitle("autoFilter_title"~)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .pinnedTrailing) {
                Menu {
                    Button { [weak model = self.model] in
                        model?.sheetScreen = .enableReportingExtension
                    } label: {
                        Label("autoFilter_improveAIFiltering"~, systemImage: "wand.and.stars")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .tint(.primary)
                .accessibilityLabel("a11y_home_menuButton"~)
            }
        }
        .sheet(item: $model.sheetScreen) { $0.build() }
        .refreshable { [weak model = self.model] in
            await model?.updateFilters()
        }
        .onAppear {
            self.model.startIfNeeded()
            self.model.revealSearchFocus()
        }
        .persistentStoreReload(self.model)
    }


    //MARK: - Private -
    static func languageLabel(name: String, nativeName: String?, ruleCountText: String? = nil) -> Text {
        var label = Text(name)
        if let nativeName {
            let separator = Text(UntranslatedText.languageSeparator)
                .font(.small)
                .foregroundStyle(Color.text)
            let nativeNameText = Text(nativeName)
                .font(.small)
                .foregroundStyle(Color.text)
            label = label + separator + nativeNameText
        }
        if let ruleCountText {
            let countText = Text(verbatim: " (\(ruleCountText))")
                .font(.small)
                .foregroundStyle(Color.textSecondary)
            label = label + countText
        }
        return label
    }
}


//MARK: - ViewModel -
extension FilterListLanguagesView {

    @Observable
    class ViewModel: BaseViewModel, PersistentStoreReloadRefreshing {
        private(set) var lastUpdated: String
        private var ruleCounts: [NLLanguage: Int]
        private(set) var nativeNames: [NLLanguage: String] = [:]
        private(set) var ruleCountTexts: [NLLanguage: String] = [:]
        private(set) var isLoading: Bool
        private(set) var isOnline: Bool
        var languages: [StatefulItem<NLLanguage>] = []
        private(set) var revealedLanguage: NLLanguage?
        var sheetScreen: Screen? = nil {
            didSet {
                guard oldValue != self.sheetScreen else { return }
                Log.debug("sheet changed, screen: \(oldValue) → \(self.sheetScreen)")
            }
        }
        private let refreshDelay: Duration = .seconds(1)
        @ObservationIgnored private var networkStatusObserver: NSObjectProtocol?
        @ObservationIgnored private var filterListsObserver: NSObjectProtocol?

        override init(appManager: AppManagerProtocol = AppManager.shared) {
            let lastUpdated = appManager.filterListManager.filterListsLastUpdated
            let networkStatus = appManager.networkSyncManager.networkStatus

            self.lastUpdated = lastUpdated?.lastUpdatedText ?? ""
            self.ruleCounts = appManager.filterListManager.filterListRuleCounts
            self.isLoading = networkStatus == .unknown
            self.isOnline = networkStatus == .online

            super.init(appManager: appManager)
            self.languages = self.makeLanguages()
            self.nativeNames = self.makeNativeNames()
            self.ruleCountTexts = self.makeRuleCountTexts()
        }

        isolated deinit {
            if let networkStatusObserver = self.networkStatusObserver {
                NotificationCenter.default.removeObserver(networkStatusObserver)
            }
            if let filterListsObserver = self.filterListsObserver {
                NotificationCenter.default.removeObserver(filterListsObserver)
            }
        }

        var activeLanguagesCount: Int {
            return self.languages.filter(\.state).count
        }

        var headline: String {
            return String.localizedStringWithFormat("autoFilter_languagesOn"~, self.activeLanguagesCount)
        }

        var badgeTitle: StatusBadge.Title {
            return StatusBadge.Title(text: self.headline, count: self.activeLanguagesCount)
        }

        var badgeOnWidthSamples: [String] {
            let sampleCounts = [1, max(self.languages.count, 1)]
            let samples = sampleCounts.map { String.localizedStringWithFormat("autoFilter_languagesOn"~, $0) }
            return samples.uniqued()
        }

        var badgeOffTitle: String {
            return String.localizedStringWithFormat("autoFilter_languagesOn"~, 0)
        }

        var badge: FeatureStatusHeader.Badge {
            return FeatureStatusHeader.Badge(title: self.badgeTitle,
                                             onWidthSamples: self.badgeOnWidthSamples,
                                             offTitle: self.badgeOffTitle)
        }

        var footer: String {
            let activeLanguagesCount = self.activeLanguagesCount
            var activeRuleCount = 0
            for statefulLanguage in self.languages where statefulLanguage.state {
                activeRuleCount += self.ruleCounts[statefulLanguage.item] ?? 0
            }

            let summary: String
            if activeLanguagesCount == 0 {
                summary = "autoFilter_turnOnHint"~
            }
            else if activeRuleCount > 0 {
                summary = String.localizedStringWithFormat("autoFilter_rulesFromLanguages"~, activeRuleCount, activeLanguagesCount)
            }
            else {
                summary = ""
            }

            let parts = [summary, self.lastUpdated].filter { !$0.isEmpty }
            return parts.joined(separator: ". ")
        }

        override var sidebarScreen: Screen? {
            return .filterLists
        }

        override func start() {
            if !self.isOnline && self.languages.isEmpty {
                Log.debug("offline with no languages → refresh when back online")
                self.networkStatusObserver = NotificationCenter.default.addObserver(forName: .networkStatusChange, object: nil, queue: .main) { [weak self] notification in
                    guard let networkStatus = notification.object as? NetworkStatus else { return }

                    let isOnline = networkStatus == .online
                    MainActor.assumeIsolated {
                        self?.isOnline = isOnline
                        self?.isLoading = isOnline
                        if isOnline {
                            Log.debug("back online → refreshing")
                            Task {
                                await self?.appManager.filterListManager.refreshFilterLists()
                                self?.refresh()
                                self?.isLoading = false
                            }
                        }
                    }
                }
            }

            self.filterListsObserver = NotificationCenter.default.addObserver(forName: .filterListsUpdated, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    withAnimation {
                        guard let self else { return }
                        self.refresh()
                        self.isLoading = false
                    }
                }
            }
        }

        func setLanguage(at index: Int, isOn: Bool) {
            var language = self.languages[index]
            language.state = isOn
            self.languages[index] = language
        }

        func refresh() {
            let lastUpdated = self.appManager.filterListManager.filterListsLastUpdated

            self.lastUpdated = lastUpdated?.lastUpdatedText ?? ""
            self.ruleCounts = self.appManager.filterListManager.filterListRuleCounts
            self.languages = self.makeLanguages()
            self.nativeNames = self.makeNativeNames()
            self.ruleCountTexts = self.makeRuleCountTexts()
        }

        func updateFilters() async {
            Log.debug("pull to refresh")
            try? await Task.sleep(for: self.refreshDelay)
            await self.appManager.filterListManager.refreshFilterLists()
            self.refresh()
        }

        func revealSearchFocus() {
            guard let language = self.appManager.searchManager.takeFocus(\.language) else { return }
            guard self.languages.contains(where: { $0.item == language }) else {
                Log.debug("search focus not found, language: \(language.rawValue) → skipped")
                return
            }
            Log.debug("search focus revealed, language: \(language.rawValue)")
            self.revealedLanguage = language
            Task { [weak self] in
                try? await Task.sleep(for: kSearchRevealDuration)
                guard let self, self.revealedLanguage == language else { return }
                self.revealedLanguage = nil
            }
        }

        private func makeLanguages() -> [StatefulItem<NLLanguage>] {
            let filterListManager = self.appManager.filterListManager
            let setter: (NLLanguage, Bool) -> Void = { [weak self] language, value in
                self?.setFilterListActive(for: language, value: value)
            }
            return filterListManager.filterListLanguages.map { language in
                return StatefulItem<NLLanguage>(item: language,
                                                getter: filterListManager.isFilterListActive,
                                                setter: setter)
            }
        }

        private func makeNativeNames() -> [NLLanguage: String] {
            var nativeNames: [NLLanguage: String] = [:]

            for statefulLanguage in self.languages {
                let language = statefulLanguage.item
                guard let nativeName = language.nativeName, nativeName != language.localizedName else { continue }
                nativeNames[language] = nativeName
            }

            return nativeNames
        }

        private func makeRuleCountTexts() -> [NLLanguage: String] {
            var ruleCountTexts: [NLLanguage: String] = [:]

            for statefulLanguage in self.languages {
                let language = statefulLanguage.item
                guard let ruleCount = self.ruleCounts[language], ruleCount > 0 else { continue }
                ruleCountTexts[language] = String.localizedStringWithFormat("autoFilter_ruleCount"~, ruleCount)
            }

            return ruleCountTexts
        }

        private func setFilterListActive(for language: NLLanguage, value: Bool) {
            self.appManager.filterListManager.setFilterListActive(for: language, value: value)
            if value {
                self.appManager.flowManager.offerStayReachable()
            }
        }
    }
}


//MARK: - Preview -
#Preview {
    NavigationStack {
        FilterListLanguagesView(model: FilterListLanguagesView.ViewModel(appManager: AppManager.previews))
    }
}
