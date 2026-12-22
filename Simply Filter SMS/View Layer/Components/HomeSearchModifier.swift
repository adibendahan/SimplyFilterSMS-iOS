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
    let title: String

    init(model: ViewModel, title: String) {
        _model = State(initialValue: model)
        self.title = title
    }

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(self.model.isShowingOverlay)
            .overlay {
                ZStack {
                    if self.model.isShowingOverlay {
                        Color.listBackgroundColor(for: self.colorScheme)
                            .ignoresSafeArea()
                            .transition(.identity)
                        SearchResultsView(model: self.model.results)
                            .transition(HomeSearchMotion.resultsTransition)
                    }
                }
                .motionOrFadeAnimation(HomeSearchMotion.reveal, value: self.model.isShowingOverlay)
            }
            .searchable(text: self.$model.query, isPresented: self.$model.isPresented, prompt: "general_search"~)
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
    func homeSearch(model: HomeSearchModifier.ViewModel, title: String) -> some View {
        return self.modifier(HomeSearchModifier(model: model, title: title))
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
    static let resultsHoldAfterDrillDown: Duration = .milliseconds(500)
    static let suggestionsTapHold: Duration = .milliseconds(500)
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
                    self.holdSuggestionsForTap()
                }
            }
        }
        private(set) var fieldRequest: SearchFieldRequest?
        private(set) var isHoldingResults = false
        private(set) var suggestionsHold: UUID?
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
            let isEmptyStateUp = self.isPresented || self.suggestionsHold != nil
            let isShowingEmptyState = isEmptyStateUp && self.query.isEmpty
            return self.isShowingResults || isShowingEmptyState
        }

        func submit() {
            Log.debug("search submitted, query: \(self.query), results: \(self.results.sections.count)")
            self.appManager.searchManager.recordSearch(self.query)
        }


        //MARK: - Private -
        private func open(_ result: SearchResult) {
            self.pendingResultsUpdate?.cancel()
            self.appManager.searchManager.recordSearch(self.query)
            self.onOpen(result)
            if result.opensScreen {
                self.closeAfterDrillDown()
            } else {
                self.close()
            }
        }

        private func searchDidOpen() {
            self.results.reloadEmptyState()
            guard let lastQuery = self.appManager.searchManager.lastQuery else { return }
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
            self.scheduleResultsUpdate(for: typed)

            let isClearedByUser = typed.isEmpty && !self.isSettingQuery
            if isClearedByUser {
                self.forgetLastQueryIfStillCleared()
            }
        }

        private func requestCompletion(for typed: String) {
            guard let completion = self.completionForTyping(typed) else { return }
            Log.debug("search completed from history, typed: \(typed), completion: \(completion)")
            self.awaitedCompletion = completion
            let addition = String(completion.dropFirst(typed.count))
            self.requestFieldAction(.complete(typed: typed, addition: addition))
        }

        private func forgetLastQueryIfStillCleared() {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isPresented, self.query.isEmpty else { return }
                self.appManager.searchManager.forgetLastQuery()
            }
        }

        private func scheduleResultsUpdate(for query: String) {
            self.pendingResultsUpdate?.cancel()
            guard !query.isEmpty else {
                self.results.update(query: query)
                return
            }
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
            self.suggestionsHold = nil
        }

        private func holdSuggestionsForTap() {
            guard self.query.isEmpty else { return }
            let hold = UUID()
            self.suggestionsHold = hold
            Task { [weak self] in
                try? await Task.sleep(for: HomeSearchMotion.suggestionsTapHold)
                guard let self, self.suggestionsHold == hold else { return }
                Log.debug("search suggestions released after losing focus")
                self.suggestionsHold = nil
            }
        }

        private func closeAfterDrillDown() {
            self.isHoldingResults = true
            self.close()
            Task { [weak self] in
                try? await Task.sleep(for: HomeSearchMotion.resultsHoldAfterDrillDown)
                guard let self, self.isHoldingResults else { return }
                Log.debug("search results released behind drill-down, query: \(self.results.query)")
                self.isHoldingResults = false
                self.results.update(query: "")
            }
        }
    }
}
