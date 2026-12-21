//
//  CommunityListsView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 12/11/2026.
//

import SwiftUI


//MARK: - View -
struct CommunityListsView: View {

    @AppDesign.Scaled(.chevronColumn) private var detailsIndent: CGFloat
    @State private var model: ViewModel
    @State private var emptyStatePresence = ListEmptyStateView.Presence()
    @State private var headerCollapse: CGFloat = 0

    private let subscribeIconName = "link.badge.plus"

    init(model: ViewModel) {
        _model = State(initialValue: model)
        _emptyStatePresence = State(initialValue: ListEmptyStateView.Presence(isShown: model.userRowViewModels.isEmpty))
    }

    var body: some View {
        List {
            Section {
                FeatureStatusHeader(feature: .communityLists,
                                    isOn: self.model.activeListsCount > 0,
                                    badge: self.model.badge,
                                    collapseProgress: self.headerCollapse)
            }
            .listSectionSpacing(.compact)

            if !self.model.curatedRowViewModels.isEmpty {
                Section {
                    let rowState = self.rowState
                    ForEach(self.model.curatedRowViewModels, id: \.id) { [weak model = self.model] rowModel in
                        Self.rows(for: rowModel, in: model, state: rowState)
                    }
                } header: {
                    Text("communityLists_featured"~)
                } footer: {
                    if self.isLastUpdatedUnderFeatured, let lastUpdatedFooter = self.model.lastUpdatedFooter {
                        self.footer(AttributedString(lastUpdatedFooter))
                    }
                } // Section
                .motionTransaction()
            }

            Section {
                let rowState = self.rowState
                ForEach(self.model.userRowViewModels, id: \.id) { [weak model = self.model] rowModel in
                    Self.rows(for: rowModel, in: model, state: rowState)
                }
                .onDelete { [weak model = self.model] offsets in
                    model?.removeCommunityLists(at: offsets)
                }

                if self.emptyStatePresence.isShown {
                    ListEmptyStateView(kind: .communityLists, action: self.emptyStateAction)
                        .id(self.emptyStatePresence.appearance)
                }
            } header: {
                Text("communityLists_addedByYou"~)
            } footer: {
                if !self.emptyStatePresence.isActive {
                    self.footer(self.model.addedByYouFooter())
                } else if !self.isLastUpdatedUnderFeatured, let lastUpdatedFooter = self.model.lastUpdatedFooter {
                    self.footer(AttributedString(lastUpdatedFooter))
                }
            } // Section
            .motionTransaction()

            if !self.emptyStatePresence.isActive {
                Section {
                    Button { [weak model = self.model] in
                        model?.presentAddCommunityList()
                    } label: {
                        AddRowLabel(title: "communityLists_subscribeFromURL"~,
                                    systemImage: self.subscribeIconName)
                    }
                    .foregroundStyle(Color.text)
                    .accessibilityIdentifier(TestIdentifier.addCommunityListButton.rawValue)
                } // Section
            }
        } // List
        .modifier(ListEmptyStateView.PresenceTracker(isEmpty: self.model.userRowViewModels.isEmpty, presence: $emptyStatePresence))
        .modifier(FeatureStatusHeader.CollapseTracker(progress: self.$headerCollapse))
        .listStyle(.insetGrouped)
        .navigationTitle("communityLists_title"~)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .pinnedTrailing) {
                communityListsTrailingMenu
            }
        }
        .refreshable { [weak model = self.model] in
            await model?.refreshCommunityLists()
        }
        .environment(\.editMode, $model.weak(\.editMode))
        .sheet(item: $model.addCommunityListViewModel) { vm in
            AddCommunityListView(model: vm)
                .inAppBrowser()
        }
        .onAppear {
            self.model.startIfNeeded()
            self.model.revealSearchFocus()
        }
        .persistentStoreReload(self.model)
    }

    private var isLastUpdatedUnderFeatured: Bool {
        return self.emptyStatePresence.isActive && !self.model.curatedRowViewModels.isEmpty
    }

    private func footer(_ text: AttributedString) -> some View {
        return Text(text)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private struct RowState {
        let revealedID: String?
        let expandedID: String?
        let detailsIndent: CGFloat
    }

    private var rowState: RowState {
        return RowState(revealedID: self.model.revealedCommunityListID,
                        expandedID: self.model.expandedCommunityListID,
                        detailsIndent: self.detailsIndent)
    }

    @ViewBuilder
    private static func rows(for rowModel: CommunityListRowView.ViewModel, in model: ViewModel?, state: RowState) -> some View {
        CommunityListRowView(model: rowModel, isExpanded: Self.expansion(rowModel, in: model))
            .revealHighlight(isRevealed: state.revealedID == rowModel.id)

        if state.expandedID == rowModel.id {
            CommunityListDetails(communityList: rowModel.communityList)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(TestIdentifier.communityListDetails.rawValue)
                .padding(.leading, state.detailsIndent)
                .listRowInsets(EdgeInsets(top: 0, leading: AppDesign.Spacing.rowMargin, bottom: AppDesign.Spacing.edge, trailing: AppDesign.Spacing.rowMargin))
                .listRowSeparator(.hidden)
                .deleteDisabled(true)
        }
    }

    private static func expansion(_ rowModel: CommunityListRowView.ViewModel, in model: ViewModel?) -> Binding<Bool> {
        Binding(
            get: { [weak model] in
                return model?.expandedCommunityListID == rowModel.id
            },
            set: { [weak model] open in
                withMotionAnimation(.easeInOut) {
                    if open {
                        model?.expandedCommunityListID = rowModel.id
                    } else if model?.expandedCommunityListID == rowModel.id {
                        model?.expandedCommunityListID = nil
                    }
                }
            }
        )
    }

    @ViewBuilder
    private var communityListsTrailingMenu: some View {
        if self.model.editMode.isEditing {
            EditButton()
        } else {
            Menu {
                if self.model.hasUserLists {
                    Button(action: { [weak model = self.model] in
                        withAnimation {
                            model?.editMode = .active
                        }
                    }) {
                        Label("general_edit"~, systemImage: "pencil")
                    }
                }

                Link(destination: .communityListGuideURL) {
                    Label("communityLists_createList"~, systemImage: "hammer")
                }
                Link(destination: .communityListProposalURL) {
                    Label("communityLists_submitList"~, systemImage: "text.bubble")
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .tint(.primary)
            .accessibilityLabel("a11y_home_menuButton"~)
        }
    }

    private var emptyStateAction: ListEmptyStateView.Action {
        return ListEmptyStateView.Action(
            title: "communityLists_subscribeFromURL"~,
            iconName: self.subscribeIconName,
            testIdentifier: .addCommunityListButton,
            perform: self.model.presentAddCommunityList)
    }
}


//MARK: - ViewModel -
extension CommunityListsView {

    @Observable
    final class ViewModel: BaseViewModel, PersistentStoreReloadRefreshing {
        private(set) var rowViewModels: [CommunityListRowView.ViewModel] = []
        var editMode: EditMode = .inactive
        var expandedCommunityListID: String?
        private(set) var revealedCommunityListID: String?
        var addCommunityListViewModel: AddCommunityListView.ViewModel? = nil {
            didSet {
                let wasShown = oldValue != nil
                let isShown = self.addCommunityListViewModel != nil
                guard wasShown != isShown else { return }
                Log.debug("add community list sheet, shown: \(wasShown) → \(isShown)")
                if !isShown {
                    self.refresh()
                }
            }
        }
        @ObservationIgnored private var filterListsObserver: NSObjectProtocol?

        override init(appManager: AppManagerProtocol = AppManager.shared) {
            super.init(appManager: appManager)
            self.updateRowViewModels()
        }

        isolated deinit {
            if let filterListsObserver = self.filterListsObserver {
                NotificationCenter.default.removeObserver(filterListsObserver)
            }
        }

        override func start() {
            self.filterListsObserver = NotificationCenter.default.addObserver(forName: .filterListsUpdated, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    withAnimation {
                        self?.refresh()
                    }
                }
            }
        }

        func refresh() {
            self.updateRowViewModels()
        }

        var activeListsCount: Int {
            return self.rowViewModels.filter(\.isActive).count
        }

        var headline: String {
            return String.localizedStringWithFormat("communityLists_active_count"~, self.activeListsCount)
        }

        var badgeTitle: StatusBadge.Title {
            return StatusBadge.Title(text: self.headline, count: self.activeListsCount)
        }

        var badgeOnWidthSamples: [String] {
            let sampleCounts = [1, max(self.rowViewModels.count, 1)]
            let samples = sampleCounts.map { String.localizedStringWithFormat("communityLists_active_count"~, $0) }
            return samples.uniqued()
        }

        var badgeOffTitle: String {
            return String.localizedStringWithFormat("communityLists_active_count"~, 0)
        }

        var badge: FeatureStatusHeader.Badge {
            return FeatureStatusHeader.Badge(title: self.badgeTitle,
                                             onWidthSamples: self.badgeOnWidthSamples,
                                             offTitle: self.badgeOffTitle)
        }

        var lastUpdatedFooter: String? {
            guard let lastUpdated = self.appManager.filterListManager.filterListsLastUpdated else { return nil }
            return lastUpdated.lastUpdatedText + "."
        }

        func addedByYouFooter() -> AttributedString {
            var guideLink = AttributedString("communityLists_createList"~)
            guideLink.link = .communityListGuideURL

            var proposalLink = AttributedString("communityLists_submitList"~)
            proposalLink.link = .communityListProposalURL

            var footer = AttributedString()
            if let lastUpdatedFooter = self.lastUpdatedFooter {
                footer = AttributedString(lastUpdatedFooter + " ")
            }
            footer.append(guideLink)
            footer.append(AttributedString(" \(UntranslatedText.separator) "))
            footer.append(proposalLink)
            return footer
        }

        var curatedRowViewModels: [CommunityListRowView.ViewModel] {
            return self.rowViewModels.filter { $0.communityList.isCurated }
        }

        var userRowViewModels: [CommunityListRowView.ViewModel] {
            return self.rowViewModels.filter { !$0.communityList.isCurated }
        }

        var hasUserLists: Bool {
            return !self.userRowViewModels.isEmpty
        }

        func presentAddCommunityList() {
            self.addCommunityListViewModel = AddCommunityListView.ViewModel(appManager: self.appManager)
        }

        func removeCommunityLists(at offsets: IndexSet) {
            let userRowViewModels = self.userRowViewModels
            for index in offsets {
                let communityList = userRowViewModels[index].communityList
                self.appManager.filterListManager.removeCommunityList(communityList)
            }
            self.refresh()
            if !self.hasUserLists, self.editMode.isEditing {
                Log.debug("last user list removed → editing ended")
                self.editMode = .inactive
            }
        }

        func refreshCommunityLists() async {
            Log.debug("pull to refresh")
            await self.appManager.filterListManager.refreshFilterLists()
            self.refresh()
        }

        func revealSearchFocus() {
            guard let id = self.appManager.searchManager.takeFocus(\.communityListID) else { return }
            guard self.rowViewModels.contains(where: { $0.id == id }) else {
                Log.debug("search focus not found, list: \(id) → skipped")
                return
            }
            Log.debug("search focus revealed, list: \(id)")
            self.expandedCommunityListID = id
            self.revealedCommunityListID = id
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(kSearchRevealDuration))
                guard let self, self.revealedCommunityListID == id else { return }
                self.revealedCommunityListID = nil
            }
        }

        private func updateRowViewModels() {
            let existingViewModels = Dictionary(uniqueKeysWithValues: self.rowViewModels.map({ ($0.id, $0) }))
            var updatedViewModels: [CommunityListRowView.ViewModel] = []

            for communityList in self.appManager.filterListManager.communityLists {
                if let existing = existingViewModels[communityList.id] {
                    existing.updateCommunityList(communityList)
                    updatedViewModels.append(existing)
                }
                else {
                    let vm = CommunityListRowView.ViewModel(
                        communityList: communityList,
                        onUpdate: { [weak self] in
                            self?.refresh()
                        },
                        appManager: self.appManager)
                    updatedViewModels.append(vm)
                }
            }

            self.rowViewModels = updatedViewModels
        }
    }
}


//MARK: - Preview -
#Preview {
    NavigationStack {
        CommunityListsView(model: CommunityListsView.ViewModel(appManager: AppManager.previews))
    }
}
