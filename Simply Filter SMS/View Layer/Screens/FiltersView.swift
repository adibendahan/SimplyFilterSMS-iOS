//
//  FiltersView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 20/12/2021.
//

import SwiftUI


//MARK: - View -
struct FiltersView: View {
    
    @State private var model: ViewModel
    @State private var dotFilterID: UUID? = nil
    @State private var emptyStatePresence = ListEmptyStateView.Presence()
    @FocusState private var focusedFilterID: UUID?

    private let dotDuration: Duration = .seconds(7)

    init(model: ViewModel) {
        _model = State(initialValue: model)
        _emptyStatePresence = State(initialValue: ListEmptyStateView.Presence(isShown: model.filters.isEmpty))
    }

    var body: some View {
        ScrollViewReader { proxy in
        List (selection: $model.selectedFilters) {
            if self.model.folderSections.isEmpty {
                Section {
                    self.filterRows(self.model.rowViewModels)
                } footer: {
                    if !self.emptyStatePresence.isActive {
                        listFooter
                    }
                }
            } else {
                ForEach(self.model.folderSections) { folder in
                    Section {
                        self.filterRows(self.model.rowViewModels(in: folder))
                    } header: {
                        Text(folder.name)
                    } footer: {
                        if folder == self.model.folderSections.last {
                            listFooter
                        }
                    }
                }
            }

            if self.emptyStatePresence.isShown {
                Section {
                    self.emptyState
                        .id(self.emptyStatePresence.appearance)
                }
            }

            if !self.emptyStatePresence.isActive {
                Section {
                    Button {
                        self.model.showAddFilter()
                    } label: {
                        AddRowLabel(title: self.model.filterType.addFilterTitle,
                                    systemImage: self.model.filterType.addFilterIconName)
                    }
                    .foregroundStyle(Color.text)
                    .highPriorityGesture(
                        TapGesture()
                            .onEnded { _ in
                                self.model.showAddFilter()
                            }
                    )
                    .accessibilityIdentifier(TestIdentifier.addFilterButton.rawValue)
                } // Section
            }
        } // List
        .modifier(ListEmptyStateView.PresenceTracker(isEmpty: self.model.filters.isEmpty, presence: $emptyStatePresence))
        .listStyle(InsetGroupedListStyle())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationBarTrailingItem()
            }
            ToolbarItem(placement: .pinnedTrailing) {
                filterListTrailingMenu
            }
        }
        .navigationTitle(self.model.filterType.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $model.sheetScreen, onDismiss: {
            self.model.refresh()
        }) { sheetScreen in
            sheetScreen.build()
        }
        .navigationDestination(item: $model.filterEditorViewModel) { vm in
            FilterEditorView(model: vm)
        }
        .sheet(item: $model.weak(\.addFilterViewModel), onDismiss: {
            self.model.refresh()
        }) { vm in
            FilterEditorView(model: vm)
        }
        .environment(\.editMode, $model.weak(\.editMode))
        .onTapGesture {
            focusedFilterID = nil
            hideKeyboard()
        }
        .onAppear {
            self.model.startIfNeeded()
            self.model.revealSearchFocus()
        }
        .onChange(of: self.model.selectedFilters) {
            guard let rowModel = self.model.takeHeldRow() else { return }
            guard self.focusedFilterID == nil else {
                self.focusedFilterID = nil
                return
            }
            self.model.showFilterEditor(for: rowModel)
        }
        .onChange(of: model.revealedFilterID) { _, revealedID in
            guard let revealedID else { return }
            withAnimation {
                proxy.scrollTo(revealedID, anchor: .center)
            }
        }
        .onChange(of: model.newlyAddedFilter) { _, newFilter in
            guard let filter = newFilter, let id = filter.uuid else { return }
            dotFilterID = id
            withAnimation {
                proxy.scrollTo(id, anchor: .center)
            }
            Task {
                try? await Task.sleep(for: self.dotDuration)
                if self.dotFilterID == id {
                    self.dotFilterID = nil
                }
            }
        }
        } // ScrollViewReader
        .persistentStoreReload(self.model)
    }

    private func filterRows(_ rowModels: [FilterRowView.ViewModel]) -> some View {
        return ForEach(rowModels, id: \.id) { rowModel in
            self.filterRow(rowModel)
        }
        .onDelete {
            self.model.deleteFilters(withOffsets: $0, rowViewModels: rowModels)
        }
        .deleteDisabled(self.model.editMode.isEditing)
    }

    private func filterRow(_ rowModel: FilterRowView.ViewModel) -> some View {
        return FilterRowView(
            dotFilterID: dotFilterID,
            focusedFilterID: $focusedFilterID,
            model: rowModel,
            onOpenEditor: { self.model.showFilterEditor(for: rowModel) })
        .background(ListCellHighlight())
        .revealHighlight(isRevealed: self.model.revealedFilterID == rowModel.id)
        .environment(\.editMode, $model.weak(\.editMode))
        .id(rowModel.id)
        .tag(rowModel.filter)
    }

    private var listFooter: some View {
        return Text(.init(self.model.footer))
    }
    
    @ViewBuilder
    private func NavigationBarTrailingItem() -> some View {
        if self.model.editMode.isEditing && self.model.selectedFilters.count > 0 {
            Button(
                action: {
                    withAnimation {
                        self.model.deleteFilters(self.model.selectedFilters)
                        self.model.selectedFilters = Set()
                        self.model.refresh()
                    }
                },
                label: {
                    Text(String.localizedStringWithFormat("filterList_deleteFiltersCount"~, self.model.selectedFilters.count))
                })
            .buttonStyle(.borderedProminent)
            .tint(Color.destructive)
        }
    }

    @ViewBuilder
    private var filterListTrailingMenu: some View {
        if self.model.editMode.isEditing {
            EditButton()
        } else {
            Menu {
                Button(action: { [weak model = self.model] in
                    withAnimation {
                        model?.editMode = .active
                    }
                }) {
                    Label("general_edit"~, systemImage: "pencil")
                }

                Button(action: { [weak model = self.model] in
                    model?.showAddFilter()
                }) {
                    Label(self.model.filterType.addFilterTitle, systemImage: self.model.filterType.addFilterIconName)
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .tint(.primary)
            .accessibilityLabel("a11y_home_menuButton"~)
        }
    }
    
    private var emptyState: some View {
        let kind: ListEmptyStateView.Kind = self.model.filterType == .allow ? .allowedTexts : .blockedTexts
        return ListEmptyStateView(kind: kind, action: self.emptyStateAction)
    }

    private var emptyStateAction: ListEmptyStateView.Action {
        return ListEmptyStateView.Action(
            title: self.model.filterType.addFilterTitle,
            iconName: self.model.filterType.addFilterIconName,
            testIdentifier: .addFilterButton,
            perform: self.model.showAddFilter)
    }
}


//MARK: - ViewModel -
extension FiltersView {
    
    @Observable
    class ViewModel: BaseViewModel, PersistentStoreReloadRefreshing {
        private(set) var filters: [Filter]
        private(set) var rowViewModels: [FilterRowView.ViewModel] = []
        let filterType: FilterType
        private(set) var isAllUnknownFilteringOn: Bool
        let footer: String
        var selectedFilters: Set<Filter> = Set()
        var editMode: EditMode = .inactive
        var sheetScreen: Screen? = nil {
            didSet {
                guard oldValue != self.sheetScreen else { return }
                Log.debug("sheet changed, screen: \(oldValue) → \(self.sheetScreen)")
            }
        }
        var addFilterViewModel: FilterEditorView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.addFilterViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("add filter sheet, shown: \(wasShown) → \(isShown)")
            }
        }
        var filterEditorViewModel: FilterEditorView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.filterEditorViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("filter editor, shown: \(wasShown) → \(isShown)")
            }
        }
        private(set) var newlyAddedFilter: Filter? = nil
        private(set) var revealedFilterID: UUID? = nil
        private let newFilterDuration: Duration = .seconds(3)
        @ObservationIgnored private var filtersObserver: NSObjectProtocol?

        var folderSections: [MessageFolder] {
            guard self.filterType == .deny else { return [] }
            let rows = self.rowViewModels
            return MessageFolder.allCases.filter { folder in
                rows.contains { $0.messageFolder == folder }
            }
        }

        func rowViewModels(in folder: MessageFolder) -> [FilterRowView.ViewModel] {
            return self.rowViewModels.filter { $0.messageFolder == folder }
        }
        
        init(filterType: FilterType,
             appManager: AppManagerProtocol = AppManager.shared) {
            
            self.filterType = filterType
            
            self.isAllUnknownFilteringOn = appManager.smartFilterManager.isSmartFilterActive(for: .allUnknown)
            
            switch filterType {
            case .deny:
                self.footer = "help_deny"~
            case .allow:
                self.footer = "help_allow"~
            case .denyLanguage:
                self.footer = "lang_how"~
            }
            
            let fetchedFilters = appManager.persistenceManager.fetchFilterRecords(for: filterType)
            self.filters = fetchedFilters.filter({ $0.filterType == filterType })
            
            super.init(appManager: appManager)
            self.updateRowViewModels()
        }

        isolated deinit {
            if let filtersObserver = self.filtersObserver {
                NotificationCenter.default.removeObserver(filtersObserver)
            }
        }

        override var sidebarScreen: Screen? {
            return self.filterType.screen
        }

        override func start() {
            self.filtersObserver = NotificationCenter.default.addObserver(forName: .filtersStateChanged, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.refresh()
                }
            }
        }

        func refresh() {
            let fetchedFilters = self.appManager.persistenceManager.fetchFilterRecords(for: self.filterType)

            self.filters = fetchedFilters.filter({ $0.filterType == self.filterType })
            self.isAllUnknownFilteringOn = self.appManager.smartFilterManager.isSmartFilterActive(for: .allUnknown)
            self.updateRowViewModels()
        }

        private func updateRowViewModels() {
            let existingViewModels = Dictionary(uniqueKeysWithValues: self.rowViewModels.map({ ($0.id, $0) }))
            var updatedViewModels: [FilterRowView.ViewModel] = []

            for filter in self.filters {
                if let uuid = filter.uuid, let existing = existingViewModels[uuid] {
                    existing.updateFilter(filter)
                    updatedViewModels.append(existing)
                }
                else {
                    let vm = FilterRowView.ViewModel(
                        filter: filter,
                        onUpdate: { [weak self] in
                            self?.refresh()
                        },
                        appManager: self.appManager)
                    updatedViewModels.append(vm)
                }
            }

            self.rowViewModels = updatedViewModels
        }

        func showAddFilter() {
            let vm = FilterEditorView.ViewModel(mode: .add(self.filterType), onSaved: { [weak self] filter in
                self?.filterWasAdded(filter)
            }, appManager: self.appManager)
            self.addFilterViewModel = vm
        }

        func showFilterEditor(for rowModel: FilterRowView.ViewModel) {
            let vm = FilterEditorView.ViewModel(mode: .edit(rowModel.filter), onSaved: { [weak self] _ in
                self?.refresh()
            }, appManager: self.appManager)
            self.filterEditorViewModel = vm
        }

        func takeHeldRow() -> FilterRowView.ViewModel? {
            guard !self.editMode.isEditing, let filter = self.selectedFilters.first else { return nil }
            self.selectedFilters = Set()
            let heldRow = self.rowViewModels.first { $0.filter == filter }
            Log.debug("held row released, filter: \(heldRow?.id) → deselected")
            return heldRow
        }

        private func filterWasAdded(_ filter: Filter) {
            self.refresh()
            self.highlight(filter)
        }

        private func highlight(_ filter: Filter) {
            self.newlyAddedFilter = filter
            let newFilterDuration = self.newFilterDuration
            Task { [weak self] in
                try? await Task.sleep(for: newFilterDuration)
                guard let self, self.newlyAddedFilter == filter else { return }
                self.newlyAddedFilter = nil
            }
        }
        
        func revealSearchFocus() {
            guard let uuid = self.appManager.searchManager.takeFocus(\.filterID) else { return }
            guard self.rowViewModels.contains(where: { $0.filter.uuid == uuid }) else {
                Log.debug("search focus not found, uuid: \(uuid) → skipped")
                return
            }
            Log.debug("search focus revealed, filter: \(uuid)")
            self.revealedFilterID = uuid
            Task { [weak self] in
                try? await Task.sleep(for: kSearchRevealDuration)
                guard let self, self.revealedFilterID == uuid else { return }
                self.revealedFilterID = nil
            }
        }

        func deleteFilters(withOffsets offsets: IndexSet, rowViewModels: [FilterRowView.ViewModel]) {
            let toDelete = Set(offsets.map { rowViewModels[$0].filter })
            self.deleteFilters(toDelete)
        }
        
        func deleteFilters(_ filters: Set<Filter>) {
            guard !filters.isEmpty else { return }
            self.appManager.persistenceManager.deleteFilters(filters)
            withAnimation {
                self.filters.removeAll { filters.contains($0) }
                self.selectedFilters.subtract(filters)
                self.updateRowViewModels()
            }
        }
    }
}


//MARK: - Preview -
#Preview {
    NavigationStack {
        FiltersView(model: FiltersView.ViewModel(filterType: .allow, appManager: AppManager.previews))
    }
}
