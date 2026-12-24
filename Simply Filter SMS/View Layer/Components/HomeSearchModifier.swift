//
//  HomeSearchModifier.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 22/11/2026.
//

import SwiftUI


//MARK: - Modifier -
struct HomeSearchModifier: ViewModifier {

    @Environment(\.colorScheme)
    private var colorScheme

    @State private var model: ViewModel
    @State private var openResultsTop: CGFloat = 0
    let title: String
    let hasRoom: Bool
    let isCoveredByOpenedScreens: Bool

    init(model: ViewModel, title: String, hasRoom: Bool, isCoveredByOpenedScreens: Bool) {
        _model = State(initialValue: model)
        self.hasRoom = hasRoom
        self.title = title
        self.isCoveredByOpenedScreens = isCoveredByOpenedScreens
    }

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(self.model.isShowingOverlay)
            .overlay {
                ZStack {
                    if self.model.isOverlayMounted {
                        Color.listBackgroundColor(for: self.colorScheme)
                            .ignoresSafeArea()
                            .opacity(self.model.isShowingOverlay ? 1 : 0)
                            .transition(.identity)
                        SearchResultsView(model: self.model.results)
                            .opacity(self.model.isShowingOverlay ? 1 : 0)
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                return proxy.frame(in: .global).minY
                            } action: { top in
                                guard self.model.isShowingOverlay else { return }
                                self.openResultsTop = top
                            }
                            .visualEffect { [isClosing = !self.model.isShowingOverlay, openResultsTop = self.openResultsTop] content, proxy in
                                return content
                                    .offset(y: isClosing ? openResultsTop - proxy.frame(in: .global).minY : 0)
                            }
                            .transition(HomeSearchMotion.resultsTransition)
                    }
                }
                .motionOrFadeAnimation(HomeSearchMotion.reveal, value: self.model.isShowingOverlay)
            }
            .onDisappear {
                self.model.releaseHeldResults()
            }
            .onChange(of: self.isCoveredByOpenedScreens, initial: true) { _, isCoveredByOpenedScreens in
                self.model.isCoveredByOpenedScreens = isCoveredByOpenedScreens
            }
            .modifier(SearchField(query: self.$model.query, isPresented: self.$model.isPresented, isAttached: self.hasRoom))
            .onChange(of: self.hasRoom) { _, hasRoom in
                guard !hasRoom else { return }
                self.model.fieldRemoved()
            }
            .onSubmit(of: .search) {
                self.model.submit()
            }
            .modifier(SearchFieldRequestApplier(request: self.model.fieldRequest))
            .navigationTitle(self.navigationTitle)
    }


    //MARK: - Private -
    private var navigationTitle: String {
        let result: String
        if self.model.isShowingResults {
            result = "general_search"~
        } else {
            result = self.title
        }
        return result
    }
}

extension View {
    func homeSearch(model: HomeSearchModifier.ViewModel, title: String, hasRoom: Bool, isCoveredByOpenedScreens: Bool) -> some View {
        return self.modifier(HomeSearchModifier(model: model,
                                                title: title,
                                                hasRoom: hasRoom,
                                                isCoveredByOpenedScreens: isCoveredByOpenedScreens))
    }
}


//MARK: - Search Field -
private struct SearchField: ViewModifier {
    @Binding var query: String
    @Binding var isPresented: Bool
    let isAttached: Bool

    func body(content: Content) -> some View {
        if self.isAttached {
            content
                .searchable(text: self.$query, isPresented: self.$isPresented, prompt: "general_search"~)
        } else {
            content
        }
    }
}


//MARK: - Search Field Request -
struct SearchFieldRequest: Equatable {
    enum Action: Equatable {
        case selectAll
        case complete(typed: String, addition: String)
    }

    let id: Int
    let action: Action
}

private struct SearchFieldRequestApplier: ViewModifier {
    let request: SearchFieldRequest?

    func body(content: Content) -> some View {
        content
            .onChange(of: self.request) { _, request in
                guard let request else { return }
                DispatchQueue.main.async {
                    self.apply(request.action)
                }
            }
    }

    private func apply(_ action: SearchFieldRequest.Action) {
        switch action {
        case .selectAll:
            let didSelectAll = UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
            Log.debug("search selected the restored query, handled: \(didSelectAll)")
        case .complete(let typed, let addition):
            let completion = SearchFieldCompletion(typed: typed, addition: addition)
            let didReachField = completion.applyToFocusedField()
            Log.debug("search completion sent to the field, typed: \(typed), addition: \(addition), handled: \(didReachField)")
        }
    }
}


//MARK: - Motion -
@MainActor
private enum HomeSearchMotion {
    static let reveal = Animation.easeOut(duration: 0.22)
    static let closingTapHold: Duration = .milliseconds(500)
    static let typingDebounce: Duration = .milliseconds(250)
    static let resultsTransition = AnyTransition.asymmetric(insertion: .motion(.opacity.combined(with: .offset(y: 6))),
                                                            removal: .identity)
}


//MARK: - ViewModel -
extension HomeSearchModifier {

    @Observable
    class ViewModel: BaseViewModel {
        var query: String = "" {
            didSet {
                guard oldValue != self.query, !self.isHoldingResults else { return }
                self.queryChanged()
            }
        }
        var isPresented = false {
            didSet {
                guard oldValue != self.isPresented else { return }
                if self.isPresented {
                    self.searchDidOpen()
                } else {
                    self.holdClosingOverlayForTap()
                }
            }
        }
        private(set) var fieldRequest: SearchFieldRequest?
        private(set) var isHoldingResults = false
        private(set) var closingHold: UUID?
        @ObservationIgnored var isCoveredByOpenedScreens = false {
            didSet {
                guard !self.isCoveredByOpenedScreens else { return }
                self.releaseHeldResults()
            }
        }
        @ObservationIgnored private var typedQuery = ""
        @ObservationIgnored private var awaitedCompletion: String?
        @ObservationIgnored private var isSettingQuery = false
        @ObservationIgnored private var pendingResultsUpdate: Task<Void, Never>?
        private let onOpen: (SearchResult) -> Void
        @ObservationIgnored lazy var results = SearchResultsView.ViewModel(appManager: self.appManager,
                                                                           onSelect: { [weak self] result in
                                                                               self?.open(result)
                                                                           },
                                                                           onPickRecent: { [weak self] query in
                                                                               self?.setQuery(query)
                                                                           })

        init(appManager: AppManagerProtocol = AppManager.shared,
             onOpen: @escaping (SearchResult) -> Void) {
            self.onOpen = onOpen
            super.init(appManager: appManager)
        }

        var isShowingResults: Bool {
            let isSearching = !self.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            return isSearching || self.isHoldingResults
        }

        var isShowingOverlay: Bool {
            let isShowingEmptyState = self.isPresented && self.query.isEmpty
            return self.isShowingResults || isShowingEmptyState
        }

        var isOverlayMounted: Bool {
            return self.isShowingOverlay || self.closingHold != nil
        }

        func releaseHeldResults() {
            guard self.isHoldingResults else { return }
            Log.debug("search results released after drill-down, query: \(self.results.query)")
            self.isHoldingResults = false
            self.results.update(query: "")
        }

        func submit() {
            Log.debug("search submitted, query: \(self.query), results: \(self.results.sections.count)")
            self.appManager.searchManager.recordSearch(self.query)
        }

        func fieldRemoved() {
            guard self.isPresented || !self.query.isEmpty else { return }
            Log.debug("search closed, no room for the field, query: \(self.query)")
            self.close()
        }


        //MARK: - Private -
        private func open(_ result: SearchResult) {
            self.pendingResultsUpdate?.cancel()
            self.appManager.searchManager.recordSearch(self.query)
            self.onOpen(result)
            self.isHoldingResults = result.opensFromHomeList && self.isCoveredByOpenedScreens
            self.close()
        }

        private func searchDidOpen() {
            self.closingHold = nil
            self.isHoldingResults = false
            self.results.reloadEmptyState()
            guard let lastQuery = self.appManager.searchManager.lastQuery else {
                self.results.update(query: self.query)
                return
            }
            self.results.update(query: lastQuery)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isPresented, self.query.isEmpty else { return }
                Log.debug("search reopened, restored: \(lastQuery)")
                self.setQuery(lastQuery)
                self.pendingResultsUpdate?.cancel()
                self.requestFieldAction(.selectAll)
            }
        }

        private func queryChanged() {
            let typed = self.query
            let isCompletionLanding = typed == self.awaitedCompletion
            self.awaitedCompletion = nil
            if !self.isSettingQuery && !isCompletionLanding {
                self.requestCompletion(for: typed)
            }
            if typed.isEmpty {
                self.queryCleared(byUser: !self.isSettingQuery)
            } else {
                self.scheduleResultsUpdate(for: typed)
            }
        }

        private func queryCleared(byUser isClearedByUser: Bool) {
            self.pendingResultsUpdate?.cancel()
            guard self.isPresented else {
                self.holdClosingOverlayForTap()
                return
            }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isPresented, self.query.isEmpty else { return }
                self.results.update(query: "")
                if isClearedByUser {
                    self.appManager.searchManager.forgetLastQuery()
                }
            }
        }

        private func requestCompletion(for typed: String) {
            guard let completion = self.completionForTyping(typed) else { return }
            Log.debug("search completed from history, typed: \(typed), completion: \(completion)")
            self.awaitedCompletion = completion
            let addition = String(completion.dropFirst(typed.count))
            self.requestFieldAction(.complete(typed: typed, addition: addition))
        }

        private func scheduleResultsUpdate(for query: String) {
            self.pendingResultsUpdate?.cancel()
            self.pendingResultsUpdate = Task { [weak self] in
                try? await Task.sleep(for: HomeSearchMotion.typingDebounce)
                guard !Task.isCancelled else { return }
                self?.results.update(query: query)
            }
        }

        private func completionForTyping(_ typed: String) -> String? {
            let isTypingForward = typed.count > self.typedQuery.count
            self.typedQuery = typed
            guard isTypingForward else { return nil }
            return self.historyCompletion(for: typed)
        }

        private func historyCompletion(for typed: String) -> String? {
            guard !typed.isEmpty else { return nil }
            let recentQueries = self.appManager.searchManager.recentQueries
            guard let match = recentQueries.first(where: { $0.count > typed.count && $0.lowercased().hasPrefix(typed.lowercased()) }) else { return nil }
            return typed + match.dropFirst(typed.count)
        }

        private func setQuery(_ query: String) {
            self.isSettingQuery = true
            self.query = query
            self.isSettingQuery = false
            self.typedQuery = query
        }

        private func requestFieldAction(_ action: SearchFieldRequest.Action) {
            let previousID = self.fieldRequest?.id ?? 0
            self.fieldRequest = SearchFieldRequest(id: previousID + 1, action: action)
        }

        private func close() {
            self.setQuery("")
            self.isPresented = false
        }

        private func holdClosingOverlayForTap() {
            guard self.query.isEmpty, !self.isHoldingResults else { return }
            let hold = UUID()
            self.closingHold = hold
            Task { [weak self] in
                try? await Task.sleep(for: HomeSearchMotion.closingTapHold)
                guard let self, self.closingHold == hold else { return }
                Log.debug("search results released after closing")
                self.closingHold = nil
                self.results.update(query: "")
            }
        }
    }
}
