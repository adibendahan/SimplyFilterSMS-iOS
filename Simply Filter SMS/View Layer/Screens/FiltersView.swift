//
//  FiltersView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 20/12/2021.
//

import SwiftUI


//MARK: - View -
struct FiltersView: View, ViewWithPersistentStoreReload {
    
    @Environment(\.presentationMode)
    var presentationMode: Binding<PresentationMode>
    
    @Environment(\.isDebug)
    var isDebug
    
    @Environment(\.colorScheme)
    var colorScheme: ColorScheme
    
    @StateObject var model: ViewModel
    @State private var dotFilterID: UUID? = nil
    @State private var emptyStatePresence = ListEmptyStateView.Presence()
    @FocusState private var focusedFilterID: UUID?

    init(model: ViewModel) {
        _model = StateObject(wrappedValue: model)
        _emptyStatePresence = State(initialValue: ListEmptyStateView.Presence(isShown: model.filters.isEmpty))
    }

    var body: some View {
        ScrollViewReader { proxy in
        List (selection: $model.selectedFilters) {
            if self.model.folderSections.isEmpty {
                Section {
                    if self.model.filterType == .denyLanguage {
                        self.languageRows(self.model.rowViewModels)
                    } else {
                        self.filterRows(self.model.rowViewModels)
                    }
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

            if !self.emptyStatePresence.isActive && self.model.canAddFilter {
                Section {
                    Button {
                        self.model.showAddFilter()
                    } label: {
                        Label {
                            Text(self.model.filterType.addFilterTitle)
                        } icon: {
                            Image(systemName: self.model.filterType.addFilterIconName)
                                .foregroundStyle(.tint)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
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
        .sheet(item: $model.sheetScreen) { } content: { sheetScreen in
            sheetScreen.build()
        }
        .navigationDestination(item: $model.filterEditorViewModel) { vm in
            FilterEditorView(model: vm)
        }
        .sheet(item: $model.addFilterViewModel) { vm in
            FilterEditorView(model: vm)
        }
        .sheet(item: $model.addLanguageViewModel) { vm in
            BlockLanguageView(model: vm)
        }
        .sheet(item: $model.folderPickerRowViewModel) { rowModel in
            FolderPickerSheet(rowModel: rowModel, onPick: { folder in
                self.model.moveFilter(rowModel, to: folder)
            })
        }
        .onReceive(self.model.$sheetScreen, perform: { sheetScreen in
            if sheetScreen == nil {
                self.model.refresh()
            }
        })
        .onReceive(self.model.$addFilterViewModel, perform: { vm in
            if vm == nil {
                self.model.refresh()
            }
        })
        .onReceive(self.model.$addLanguageViewModel, perform: { vm in
            if vm == nil {
                self.model.refresh()
            }
        })
        .environment(\.editMode, $model.editMode)
        .onTapGesture {
            focusedFilterID = nil
            hideKeyboard()
        }
        .onAppear {
            self.model.revealSearchFocus()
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                if dotFilterID == id { dotFilterID = nil }
            }
        }
        } // ScrollViewReader
        .modifier(persistentStoreReload)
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

    private func languageRows(_ rowModels: [FilterRowView.ViewModel]) -> some View {
        return ForEach(rowModels, id: \.id) { rowModel in
            self.filterRow(rowModel)
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) {
                        self.model.deleteFilters([rowModel.filter])
                    } label: {
                        Label("filterList_delete"~, systemImage: "trash")
                    }
                    .tint(Color.destructive)
                    Button {
                        self.model.showFolderPicker(for: rowModel)
                    } label: {
                        Label("filterList_folder"~, systemImage: "folder")
                    }
                }
        }
    }

    private func filterRow(_ rowModel: FilterRowView.ViewModel) -> some View {
        return FilterRowView(
            dotFilterID: dotFilterID,
            focusedFilterID: $focusedFilterID,
            model: rowModel,
            onOpenEditor: { self.model.showFilterEditor(for: rowModel) })
        .revealHighlight(isRevealed: self.model.revealedFilterID == rowModel.id)
        .environment(\.editMode, $model.editMode)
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
                    Text(String(format: "filterList_deleteFiltersCount"~, self.model.selectedFilters.count))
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
                Button(action: {
                    withAnimation {
                        self.model.editMode = .active
                    }
                }) {
                    Label("general_edit"~, systemImage: "pencil")
                }

                Button(action: {
                    self.model.showAddFilter()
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
        return ListEmptyStateView(kind: .filterList(self.model.filterType), action: self.emptyStateAction)
    }

    private var emptyStateAction: ListEmptyStateView.Action? {
        guard self.model.canAddFilter else { return nil }
        return ListEmptyStateView.Action(
            title: self.model.filterType.addFilterTitle,
            iconName: self.model.filterType.addFilterIconName,
            testIdentifier: .addFilterButton,
            perform: self.model.showAddFilter)
    }
}


//MARK: - Folder Picker -
private struct FolderPickerSheet: View {

    @Environment(\.dismiss)
    var dismiss

    @ObservedObject var rowModel: FilterRowView.ViewModel
    let onPick: (MessageFolder) -> Void
    @State private var contentHeight: CGFloat? = nil

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(MessageFolder.allCases) { folder in
                        Button {
                            self.onPick(folder)
                        } label: {
                            HStack(spacing: AppDesign.Spacing.item) {
                                Image(systemName: folder.iconName)
                                    .font(.plain)
                                    .foregroundStyle(self.rowModel.leadingIconColor)
                                    .adaptiveIconColumn()
                                Text(folder.name)
                                    .foregroundStyle(Color.text)
                                Spacer()
                                if folder == self.rowModel.messageFolder {
                                    Image(systemName: "checkmark")
                                        .font(.plain.weight(.semibold))
                                        .foregroundStyle(.tint)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(folder == self.rowModel.messageFolder ? .isSelected : [])
                    }
                } header: {
                    Text("filterList_folder"~)
                }
            }
            .listStyle(.insetGrouped)
            .modifier(ContentHeightReader(height: $contentHeight))
            .navigationTitle(self.rowModel.languageName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(.textSecondary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(TestIdentifier.closeButton.rawValue)
                }
            }
        }
        .presentationDetents(self.detents)
    }

    private var detents: Set<PresentationDetent> {
        let detents: Set<PresentationDetent>
        if let contentHeight {
            detents = [.height(contentHeight)]
        } else {
            detents = [.medium]
        }
        return detents
    }
}

private struct ContentHeightReader: ViewModifier {
    @Binding var height: CGFloat?

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    return geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom
                } action: { _, newHeight in
                    self.height = newHeight
                }
        } else {
            content
        }
    }
}


//MARK: - ViewModel -
extension FiltersView {
    
    class ViewModel: BaseViewModel, ObservableObject, PersistentStoreReloadRefreshing {
        @Published private(set) var filters: [Filter]
        @Published private(set) var rowViewModels: [FilterRowView.ViewModel] = []
        @Published private(set) var filterType: FilterType
        @Published private(set) var isAllUnknownFilteringOn: Bool
        @Published private(set) var canBlockAnotherLanguage: Bool
        @Published private(set) var footer: String
        @Published var selectedFilters: Set<Filter> = Set()
        @Published var editMode: EditMode = .inactive
        @Published var sheetScreen: Screen? = nil {
            didSet {
                guard oldValue != self.sheetScreen else { return }
                Log.debug("sheet changed, screen: \(oldValue) → \(self.sheetScreen)")
            }
        }
        @Published var addFilterViewModel: FilterEditorView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.addFilterViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("add filter sheet, shown: \(wasShown) → \(isShown)")
            }
        }
        @Published var filterEditorViewModel: FilterEditorView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.filterEditorViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("filter editor, shown: \(wasShown) → \(isShown)")
            }
        }
        @Published var addLanguageViewModel: BlockLanguageView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.addLanguageViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("add language sheet, shown: \(wasShown) → \(isShown)")
            }
        }
        @Published var folderPickerRowViewModel: FilterRowView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.folderPickerRowViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("folder picker, shown: \(wasShown) → \(isShown)")
            }
        }
        @Published private(set) var newlyAddedFilter: Filter? = nil
        @Published private(set) var revealedFilterID: UUID? = nil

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
            self.canBlockAnotherLanguage = !appManager.persistenceManager.blockableLanguages().isEmpty
            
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

        func refresh() {
            let fetchedFilters = self.appManager.persistenceManager.fetchFilterRecords(for: self.filterType)

            self.filters = fetchedFilters.filter({ $0.filterType == self.filterType })
            self.isAllUnknownFilteringOn = self.appManager.smartFilterManager.isSmartFilterActive(for: .allUnknown)
            self.canBlockAnotherLanguage = !self.appManager.persistenceManager.blockableLanguages().isEmpty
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
                        onUpdate: { [weak self] animated in
                            if animated {
                                withAnimation { self?.refresh() }
                            }
                            else {
                                self?.refresh()
                            }
                        },
                        appManager: self.appManager)
                    updatedViewModels.append(vm)
                }
            }

            self.rowViewModels = updatedViewModels
        }

        var canAddFilter: Bool {
            return self.filterType != .denyLanguage || self.canBlockAnotherLanguage
        }

        func showAddFilter() {
            if self.filterType == .denyLanguage {
                let vm = BlockLanguageView.ViewModel(onAdded: { [weak self] filter in
                    self?.filterWasAdded(filter)
                })
                self.addLanguageViewModel = vm
            } else {
                let vm = FilterEditorView.ViewModel(mode: .add(self.filterType), onSaved: { [weak self] filter in
                    self?.filterWasAdded(filter)
                })
                self.addFilterViewModel = vm
            }
        }

        func showFilterEditor(for rowModel: FilterRowView.ViewModel) {
            let vm = FilterEditorView.ViewModel(mode: .edit(rowModel.filter), onSaved: { [weak self] _ in
                self?.refresh()
            })
            self.filterEditorViewModel = vm
        }

        func showFolderPicker(for rowModel: FilterRowView.ViewModel) {
            self.folderPickerRowViewModel = rowModel
        }

        func moveFilter(_ rowModel: FilterRowView.ViewModel, to folder: MessageFolder) {
            self.folderPickerRowViewModel = nil
            guard folder != rowModel.messageFolder else {
                Log.debug("move filter, filter: \(rowModel.id), folder: \(folder) → unchanged")
                return
            }
            Log.debug("move filter, filter: \(rowModel.id), folder: \(rowModel.messageFolder) → \(folder)")
            rowModel.updateFilter(denyFolder: folder)
        }

        private func filterWasAdded(_ filter: Filter) {
            self.refresh()
            self.highlight(filter)
        }

        private func highlight(_ filter: Filter) {
            self.newlyAddedFilter = filter
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
                if self?.newlyAddedFilter == filter {
                    self?.newlyAddedFilter = nil
                }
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
            DispatchQueue.main.asyncAfter(deadline: .now() + kSearchRevealDuration) { [weak self] in
                if self?.revealedFilterID == uuid {
                    self?.revealedFilterID = nil
                }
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
struct FiltersView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            FiltersView(model: FiltersView.ViewModel(filterType: .allow, appManager: AppManager.previews))
        }
    }
}


struct FolderPickerSheet_Previews: PreviewProvider {
    static var previews: some View {
        let appManager = AppManager.previews
        let filter = appManager.persistenceManager.fetchFilterRecords(for: .denyLanguage).first
        if let filter {
            FolderPickerSheet(rowModel: FilterRowView.ViewModel(filter: filter, appManager: appManager), onPick: { _ in })
        }
    }
}
