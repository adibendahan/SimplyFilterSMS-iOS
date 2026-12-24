//
//  BlockedLanguagesView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 24/12/2026.
//

import SwiftUI
import NaturalLanguage


//MARK: - View -
struct BlockedLanguagesView: View {

    @State private var model: ViewModel
    @State private var headerCollapse: CGFloat = 0

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            Section {
                FeatureStatusHeader(feature: .blockedLanguages,
                                    isOn: self.model.blockedLanguagesCount > 0,
                                    badge: self.model.badge,
                                    collapseProgress: self.headerCollapse)
            }

            if !self.model.blockedRows.isEmpty {
                Section {
                    ForEach(self.model.blockedRows) { [weak model = self.model] row in
                        Self.rowView(row, in: model)
                    }
                } header: {
                    Text("filterList_deniedLanguage"~)
                        .accessibilityAddTraits(.isHeader)
                }
            }

            if !self.model.unblockedRows.isEmpty {
                Section {
                    ForEach(self.model.unblockedRows) { [weak model = self.model] row in
                        Self.rowView(row, in: model)
                    }
                }
            }
        } // List
        .modifier(FeatureStatusHeader.CollapseTracker(progress: self.$headerCollapse))
        .listStyle(.insetGrouped)
        .navigationTitle(FilterType.denyLanguage.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $model.weak(\.folderPickerRow)) { [weak model = self.model] row in
            FolderPickerSheet(title: row.name,
                              selectedFolder: row.folder ?? .junk,
                              iconColor: FilterType.denyLanguage.iconColor,
                              onPick: { folder in
                model?.move(row, to: folder)
            })
        }
        .onAppear {
            self.model.startIfNeeded()
            self.model.revealSearchFocus()
        }
        .onChange(of: self.model.revealedLanguage) { _, revealedLanguage in
            guard let revealedLanguage else { return }
            withAnimation {
                proxy.scrollTo(revealedLanguage.rawValue, anchor: .center)
            }
        }
        } // ScrollViewReader
        .persistentStoreReload(self.model)
    }


    //MARK: - Private -
    @ViewBuilder
    private static func rowView(_ row: Row, in model: ViewModel?) -> some View {
        let isRevealed = model?.revealedLanguage == row.language
        let isOn = Binding(get: { [weak model] in model?.isBlocked(row.language) ?? row.isBlocked },
                           set: { [weak model] in model?.setBlocked(row.language, isOn: $0) })
        if let folder = row.folder {
            Self.blockedRow(row, folder: folder, isOn: isOn) { [weak model] in
                model?.showFolderPicker(for: row)
            }
            .revealHighlight(isRevealed: isRevealed)
        } else {
            AdaptiveToggle(isOn: isOn) {
                Self.label(row)
            }
            .accessibilityIdentifier(Self.identifier(.blockedLanguageToggle, of: row))
            .revealHighlight(isRevealed: isRevealed)
        }
    }

    private static func blockedRow(_ row: Row, folder: MessageFolder, isOn: Binding<Bool>, onTap: @escaping () -> Void) -> some View {
        return AdaptiveRow {
            EmptyView()
        } content: {
            Button(action: onTap) {
                HStack(spacing: AppDesign.Spacing.item) {
                    Image(systemName: folder.iconName)
                        .font(.plain)
                        .foregroundStyle(FilterType.denyLanguage.iconColor)
                        .adaptiveIconColumn()
                        .accessibilityHidden(true)
                    Self.label(row)
                }
            }
            .accessibilityHint("a11y_blockedLanguages_folderHint"~)
            .accessibilityIdentifier(Self.identifier(.blockedLanguageFolderButton, of: row))
        } trailing: {
            Toggle(row.name, isOn: isOn)
                .labelsHidden()
                .accessibilityIdentifier(Self.identifier(.blockedLanguageToggle, of: row))
        }
        .background(ListCellHighlight())
    }

    private static func label(_ row: Row) -> some View {
        let spokenFolder = row.folder.map { String.localizedStringWithFormat("a11y_blockedLanguages_folderLabel"~, $0.name) }
        let spokenParts = [row.name, row.nativeName, spokenFolder].compactMap { $0 }
        return FilterListLanguagesView.languageLabel(name: row.name, nativeName: row.nativeName)
            .foregroundStyle(Color.text)
            .accessibilityLabel(spokenParts.joined(separator: ", "))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static func identifier(_ identifier: TestIdentifier, of row: Row) -> String {
        return "\(identifier.rawValue)-\(row.language.rawValue)"
    }
}


//MARK: - Rows -
extension BlockedLanguagesView {

    struct Row: Identifiable, Equatable {
        let language: NLLanguage
        let name: String
        let nativeName: String?
        var folder: MessageFolder? = nil

        var id: String { return self.language.rawValue }

        var isBlocked: Bool { return self.folder != nil }

        init(language: NLLanguage) {
            let name = language.localizedName ?? language.rawValue
            let nativeName = language.nativeName
            let isSameName = nativeName?.localizedCaseInsensitiveCompare(name) == .orderedSame
            self.language = language
            self.name = name
            self.nativeName = isSameName ? nil : nativeName
        }
    }
}


//MARK: - ViewModel -
extension BlockedLanguagesView {

    @Observable
    class ViewModel: BaseViewModel, PersistentStoreReloadRefreshing {
        var folderPickerRow: Row? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.folderPickerRow != nil
                guard wasShown != isShown else { return }
                Log.debug("folder picker, shown: \(wasShown) → \(isShown)")
            }
        }
        private(set) var blockedRows: [Row] = []
        private(set) var unblockedRows: [Row] = []
        private(set) var revealedLanguage: NLLanguage? = nil
        private var folders: [NLLanguage: MessageFolder] = [:]
        private let allRows: [Row]
        private let moveDelay: Duration = .milliseconds(450)
        @ObservationIgnored private var pendingMove: Task<Void, Never>?
        @ObservationIgnored private var filtersObserver: NSObjectProtocol?

        override init(appManager: AppManagerProtocol = AppManager.shared) {
            self.allRows = NLLanguage.allSupportedCases
                .map { Row(language: $0) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            super.init(appManager: appManager)
            self.refresh()
        }

        isolated deinit {
            if let filtersObserver = self.filtersObserver {
                NotificationCenter.default.removeObserver(filtersObserver)
            }
        }

        override var sidebarScreen: Screen? {
            return .denyLanguageFilters
        }

        override func start() {
            self.filtersObserver = NotificationCenter.default.addObserver(forName: .filtersStateChanged, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.refresh()
                }
            }
        }

        var blockedLanguagesCount: Int {
            return self.folders.count
        }

        var badge: FeatureStatusHeader.Badge {
            let count = self.blockedLanguagesCount
            let offTitle = "autoFilter_OFF"~
            let onTitle = String.localizedStringWithFormat("autoFilter_languagesOn"~, count)
            let title = count == 0 ? offTitle : onTitle
            let sampleCounts = [1, NLLanguage.allSupportedCases.count]
            let samples = sampleCounts.map { String.localizedStringWithFormat("autoFilter_languagesOn"~, $0) }
            return FeatureStatusHeader.Badge(title: StatusBadge.Title(text: title, count: count),
                                             onWidthSamples: samples.uniqued(),
                                             offTitle: offTitle)
        }

        func refresh() {
            let filters = self.appManager.persistenceManager.fetchFilterRecords(for: .denyLanguage)
                .sorted { $0.messageFolder.rawValue < $1.messageFolder.rawValue }
            var folders: [NLLanguage: MessageFolder] = [:]
            for filter in filters {
                guard let language = filter.blockedLanguage, folders[language] == nil else { continue }
                folders[language] = filter.messageFolder
            }
            self.folders = folders
            guard self.pendingMove == nil else { return }
            self.updateRows()
        }

        func isBlocked(_ language: NLLanguage) -> Bool {
            return self.folders[language] != nil
        }

        func setBlocked(_ language: NLLanguage, isOn: Bool) {
            Log.debug("language toggled, language: \(language.rawValue), blocked: \(self.isBlocked(language)) → \(isOn)")
            self.scheduleMove()
            withAnimation {
                if isOn {
                    self.block(language)
                } else {
                    let filters = self.filters(of: language)
                    self.appManager.persistenceManager.deleteFilters(Set(filters))
                }
                self.refresh()
            }
        }

        func showFolderPicker(for row: Row) {
            self.folderPickerRow = row
        }

        func move(_ row: Row, to folder: MessageFolder) {
            self.folderPickerRow = nil
            guard folder != row.folder else {
                Log.debug("move language, language: \(row.language.rawValue), folder: \(folder) → unchanged")
                return
            }
            let filters = self.filters(of: row.language)
            guard let filter = filters.first else {
                Log.debug("move language, language: \(row.language.rawValue) → no longer blocked")
                return
            }
            let duplicates = filters.dropFirst()
            if !duplicates.isEmpty {
                self.appManager.persistenceManager.deleteFilters(Set(duplicates))
            }
            let isSaved = self.appManager.persistenceManager.updateFilter(filter,
                                                                          text: row.language.filterText,
                                                                          denyFolder: folder,
                                                                          filterTarget: filter.filterTarget,
                                                                          filterMatching: filter.filterMatching,
                                                                          filterCase: filter.filterCase)
            Log.debug("move language, language: \(row.language.rawValue), folder: \(row.folder) → \(folder), saved: \(isSaved)")
            withAnimation {
                self.refresh()
            }
        }

        func revealSearchFocus() {
            guard let uuid = self.appManager.searchManager.takeFocus(\.filterID) else { return }
            let filters = self.appManager.persistenceManager.fetchFilterRecords(for: .denyLanguage)
            guard let language = filters.first(where: { $0.uuid == uuid })?.blockedLanguage else {
                Log.debug("search focus not found, uuid: \(uuid) → skipped")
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


        //MARK: - Private -
        private func scheduleMove() {
            self.pendingMove?.cancel()
            let moveDelay = self.moveDelay
            self.pendingMove = Task { [weak self] in
                try? await Task.sleep(for: moveDelay)
                guard let self, !Task.isCancelled else { return }
                self.pendingMove = nil
                withAnimation {
                    self.updateRows()
                }
            }
        }

        private func block(_ language: NLLanguage) {
            let filter = self.appManager.persistenceManager.addFilter(text: language.filterText,
                                                                      type: .denyLanguage,
                                                                      denyFolder: .junk,
                                                                      filterTarget: .body,
                                                                      filterMatching: .contains,
                                                                      filterCase: .caseInsensitive)
            guard filter != nil else {
                Log.debug("block language, language: \(language.rawValue) → not saved")
                return
            }
            self.appManager.flowManager.offerStayReachable()
        }

        private func filters(of language: NLLanguage) -> [Filter] {
            let filters = self.appManager.persistenceManager.fetchFilterRecords(for: .denyLanguage)
            return filters.filter { $0.blockedLanguage == language }
        }

        private func updateRows() {
            var blockedRows: [Row] = []
            var unblockedRows: [Row] = []
            for var row in self.allRows {
                row.folder = self.folders[row.language]
                if row.isBlocked {
                    blockedRows.append(row)
                } else {
                    unblockedRows.append(row)
                }
            }
            self.blockedRows = blockedRows
            self.unblockedRows = unblockedRows
        }
    }
}


//MARK: - Preview -
#Preview {
    NavigationStack {
        BlockedLanguagesView(model: BlockedLanguagesView.ViewModel(appManager: AppManager.previews))
    }
}
