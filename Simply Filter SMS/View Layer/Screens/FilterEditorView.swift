//
//  FilterEditorView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 26/12/2021.
//

import SwiftUI
import AppIntents


//MARK: - View -
struct FilterEditorView: View {
    
    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @ObservedObject var model: ViewModel
    @FocusState private var focusedField: Field?
    @State private var casePickerVisible = true
    @State private var regexTestVisible = false
    private let layoutAnimationDelay: TimeInterval = 0.35

    init(model: ViewModel) {
        _model = ObservedObject(wrappedValue: model)
        _casePickerVisible = State(initialValue: model.selectedFilterMatching != .regex)
        _regexTestVisible = State(initialValue: model.isExpanded && model.selectedFilterMatching == .regex)
    }
    
    var body: some View {
        Group {
            if self.model.isEditing {
                self.editor
                    .background(Color.surfaceScreen.ignoresSafeArea())
                    .navigationBarTitleDisplayMode(.inline)
            } else {
                NavigationView {
                    self.editor

                    Spacer()
                        .padding()
                } // NavigationView
            }
        }
        .onAppear {
            guard !self.model.isEditing else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                focusedField = .text
            }
        }
        .onChange(of: model.isExpanded) { _, expanded in
            if expanded {
                if model.selectedFilterMatching == .regex {
                    casePickerVisible = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + layoutAnimationDelay) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            regexTestVisible = true
                        }
                    }
                }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    regexTestVisible = false
                    casePickerVisible = model.selectedFilterMatching != .regex
                }
            }
        }
        .onChange(of: model.selectedFilterMatching) { _, matching in
            DispatchQueue.main.asyncAfter(deadline: .now() + layoutAnimationDelay) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    regexTestVisible = matching == .regex
                    casePickerVisible = matching != .regex
                }
            }
        }
    }

    private var editor: some View {
        return ScrollView {
            VStack(alignment: .leading, spacing: AppDesign.Spacing.item) {

                Spacer()

                HStack (alignment: .center) {
                    AdaptiveRow {
                        EmptyView()
                    } content: {
                        ZStack(alignment: .leading) {
                            if self.model.selectedFilterMatching == .regex {
                                if self.model.filterText.isEmpty {
                                    Text("[A-Za-z0-9]+".highlightedAsRegex)
                                        .font(.plain.monospaced())
                                        .opacity(AppDesign.Opacity.dim)
                                        .allowsHitTesting(false)
                                        .transition(.opacity)
                                } else {
                                    Text(self.model.filterText.highlightedAsRegex)
                                        .font(.plain.monospaced())
                                        .allowsHitTesting(false)
                                }
                            } else if self.model.filterText.isEmpty {
                                Text("addFilter_text"~)
                                    .foregroundColor(Color(.placeholderText))
                                    .allowsHitTesting(false)
                                    .transition(.opacity)
                            }
                            TextField(text: $model.filterText) { EmptyView() }
                                .focused($focusedField, equals: .text)
                                .accessibilityIdentifier(TestIdentifier.filterText.rawValue)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(self.model.selectedFilterMatching == .regex ? .plain.monospaced() : .plain)
                                .foregroundColor(self.model.selectedFilterMatching == .regex ? .clear : .text)
                        }
                        .animation(.easeInOut(duration: 0.25), value: self.model.selectedFilterMatching)
                    } trailing: {
                        if self.model.isDuplicateFilter {
                            FilterBadge(text: "addFilter_duplicate"~, color: Color.textError, systemImage: "xmark.circle.fill")
                        } else if self.model.isInvalidRegex {
                            FilterBadge(text: "addFilter_invalidRegex"~, color: Color.textError, systemImage: "xmark.circle.fill")
                        }
                    }
                }

                if self.model.isExpanded {
                    Group {
                        if self.model.showsMatchingPicker {
                            Spacer()

                            Text(FilterMatching.title)
                                .font(.small)
                                .foregroundColor(.textSecondary)
                                .bold()

                            GlassPicker(selection: $model.selectedFilterMatching, options: self.model.matchingOptions) { matching in
                                Label(matching.name, systemImage: matching.icon)
                            }
                        }

                        if self.model.filterType == FilterType.deny {

                            Spacer()

                            Text(MessageFolder.title)
                                .font(.small)
                                .foregroundColor(.textSecondary)
                                .bold()

                            GlassPicker(selection: $model.selectedMessageFolder) { folder in
                                Label(folder.name, systemImage: folder.iconName)
                            }
                        }

                        Spacer()

                        Text(FilterTarget.title)
                            .font(.small)
                            .foregroundColor(.textSecondary)
                            .bold()

                        GlassPicker(selection: $model.selectedFilterTarget) { target in
                            Label(target.name, systemImage: target.icon)
                        }

                        if casePickerVisible {
                            Group {
                                Spacer()

                                Text(FilterCase.title)
                                    .font(.small)
                                    .foregroundColor(.textSecondary)
                                    .bold()

                                GlassPicker(selection: $model.selectedFilterCase) { filterCase in
                                    Label(filterCase.name, systemImage: filterCase.icon)
                                        .environment(\.locale, Locale(identifier: "en"))
                                }
                            }
                            .transition(reduceMotion ? .identity : .opacity)
                        }

                        if regexTestVisible {
                            Group {
                                Spacer()

                                Text("addFilter_regexTestCaption"~)
                                    .font(.small)
                                    .foregroundColor(.textSecondary)
                                    .bold()

                                AdaptiveRow {
                                    EmptyView()
                                } content: {
                                    TextField("addFilter_regexTestPlaceholder"~, text: $model.regexTestText)
                                        .focused($focusedField, equals: .regexTest)
                                        .onSubmit {
                                            switch model.regexTestResult {
                                            case .match:
                                                UIAccessibility.post(notification: .announcement, argument: "addFilter_regexMatch"~)
                                            case .noMatch:
                                                UIAccessibility.post(notification: .announcement, argument: "addFilter_regexNoMatch"~)
                                            case .invalidPattern, .empty:
                                                break
                                            }
                                        }
                                } trailing: {
                                    switch self.model.regexTestResult {
                                    case .match:
                                        FilterBadge(text: "addFilter_regexMatch"~, color: .green, systemImage: "checkmark.circle.fill")
                                    case .noMatch:
                                        FilterBadge(text: "addFilter_regexNoMatch"~, color: .red, systemImage: "xmark.circle.fill")
                                    case .invalidPattern, .empty:
                                        EmptyView()
                                    }
                                }
                            }
                            .transition(reduceMotion ? .identity : .opacity)
                        }
                    }
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                }

                if !self.model.isEditing {
                    Button {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            self.model.isExpanded.toggle()
                        }
                    } label: {
                        HStack (alignment: .center, spacing: AppDesign.Spacing.item) {
                            Spacer()

                            Text(self.model.isExpanded ? "addFilter_less"~ : "addFilter_more"~)
                                .font(.small)
                                .bold()
                                .foregroundColor(.text)

                            Image(systemName: "arrowtriangle.down.circle")
                                .font(.tiny)
                                .rotationEffect(.degrees(reduceMotion ? 0 : (self.model.isExpanded ? 180 : 0)))
                                .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: self.model.isExpanded)
                            
                            Spacer()
                        }
                    }
                    .padding(.vertical, AppDesign.Spacing.tight)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(TestIdentifier.expandButton.rawValue)
                    .accessibilityLabel(self.model.isExpanded ? "addFilter_less"~ : "addFilter_more"~)
                    .accessibilityHint("a11y_addFilter_expandHint"~)
                } else {
                    Spacer()
                }
                
                Button {
                    withAnimation {
                        if self.model.confirm() {
                            dismiss()
                        }
                    }
                } label: {
                    Text(self.model.confirmTitle)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(FilledButton())
                .accessibilityIdentifier(TestIdentifier.addFilterConfirmButton.rawValue)
                .disabled(!self.model.canConfirm)
                .contentShape(Rectangle())

                if let siriTipIntent = self.model.siriTipIntent {
                    SiriTipView(intent: siriTipIntent, isVisible: $model.showsSiriTip)
                        .padding(.top, AppDesign.Spacing.edge)
                }
            } // VStack
            .padding(.horizontal, AppDesign.Spacing.edge)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: self.model.selectedFilterMatching)
            .navigationTitle(self.model.title)
            .toolbar {
                if !self.model.isEditing {
                    ToolbarItem {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .foregroundColor(.textSecondary)
                        }
                        .tint(.primary)
                        .accessibilityLabel("general_close"~)
                        .accessibilityIdentifier(TestIdentifier.closeButton.rawValue)
                        .contentShape(Rectangle())
                    }
                }
            }
        } // ScrollView
    }
}


//MARK: - ViewModel -
extension FilterEditorView {

    enum Field: Int, Hashable {
        case text, regexTest
    }

    enum RegexTestResult {
        case match, noMatch, invalidPattern, empty
    }
    
    enum Mode {
        case add(FilterType)
        case edit(Filter)
    }

    class ViewModel: BaseViewModel, ObservableObject, Identifiable, Hashable {
        let id = UUID()
        let mode: Mode
        @Published private(set) var title: String
        @Published private(set) var filterType: FilterType
        @Published var filterText: String
        @Published var selectedMessageFolder: MessageFolder
        @Published var selectedFilterTarget: FilterTarget
        @Published var selectedFilterMatching: FilterMatching
        @Published var selectedFilterCase: FilterCase
        @Published var regexTestText = ""
        @Published var isExpanded: Bool {
            didSet {
                Log.debug("filter editor options, expanded: \(oldValue) → \(self.isExpanded)")
                self.appManager.defaultsManager.isAddFilterExpanded = self.isExpanded
            }
        }
        
        @Published var showsSiriTip: Bool {
            didSet {
                guard !self.showsSiriTip else { return }
                Log.debug("filter editor siri tip, dismissed")
                self.appManager.defaultsManager.didDismissAddFilterSiriTip = true
            }
        }

        let siriTipIntent: AddFilterIntent?

        private var didSave = false
        private var onSaved: ((Filter) -> Void)?

        init(mode: Mode,
             onSaved: ((Filter) -> Void)? = nil,
             appManager: AppManagerProtocol = AppManager.shared) {
            self.mode = mode
            self.onSaved = onSaved

            switch mode {
            case .add(let filterType):
                self.filterType = filterType
                self.filterText = ""
                self.selectedMessageFolder = .junk
                self.selectedFilterTarget = .all
                self.selectedFilterMatching = .contains
                self.selectedFilterCase = .caseInsensitive
                self.isExpanded = appManager.defaultsManager.isAddFilterExpanded
                self.siriTipIntent = FilterListChoice(filterType: filterType).map { AddFilterIntent(list: $0) }
                switch filterType {
                case .deny, .denyLanguage:
                    self.title = "addFilter_addFilter_deny"~
                case .allow:
                    self.title = "addFilter_addFilter_allow"~
                }
            case .edit(let filter):
                self.filterType = filter.filterType
                self.filterText = filter.text ?? ""
                self.selectedMessageFolder = filter.messageFolder
                self.selectedFilterTarget = filter.filterTarget
                self.selectedFilterMatching = filter.filterMatching
                self.selectedFilterCase = filter.filterCase
                self.isExpanded = true
                self.siriTipIntent = nil
                switch filter.filterType {
                case .deny, .denyLanguage:
                    self.title = "addFilter_editFilter_deny"~
                case .allow:
                    self.title = "addFilter_editFilter_allow"~
                }
            }

            self.showsSiriTip = !appManager.defaultsManager.didDismissAddFilterSiriTip
            
            super.init(appManager: appManager)
        }

        static func == (lhs: ViewModel, rhs: ViewModel) -> Bool {
            return lhs.id == rhs.id
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(self.id)
        }

        var isEditing: Bool {
            switch self.mode {
            case .add:
                return false
            case .edit:
                return true
            }
        }

        var confirmTitle: String {
            switch self.mode {
            case .add:
                return "addFilter_add"~
            case .edit:
                return "addFilter_save"~
            }
        }

        var showsMatchingPicker: Bool {
            switch self.mode {
            case .add:
                return true
            case .edit(let filter):
                return filter.filterMatching != .regex
            }
        }

        var matchingOptions: [FilterMatching] {
            switch self.mode {
            case .add:
                return FilterMatching.allCases
            case .edit:
                return FilterMatching.allCases.filter { $0 != .regex }
            }
        }

        var hasChanges: Bool {
            switch self.mode {
            case .add:
                return true
            case .edit(let filter):
                return self.differs(from: filter)
            }
        }

        var canConfirm: Bool {
            let isLongEnough = self.filterText.count >= kMinimumFilterLength
            return isLongEnough && !self.isDuplicateFilter && !self.isInvalidRegex && self.hasChanges
        }
        
        var isDuplicateFilter: Bool {
            guard !self.didSave else { return false }
            return self.appManager.persistenceManager.isDuplicateFilter(text: self.filterText,
                                                                        filterTarget: self.selectedFilterTarget,
                                                                        filterMatching: self.selectedFilterMatching,
                                                                        filterCase: self.selectedFilterCase,
                                                                        excluding: self.editedFilter)
        }

        var isInvalidRegex: Bool {
            guard selectedFilterMatching == .regex, !filterText.isEmpty else { return false }
            return (try? Regex(filterText)) == nil
        }

        var regexTestResult: RegexTestResult {
            guard selectedFilterMatching == .regex else { return .empty }
            guard !regexTestText.isEmpty else { return .empty }
            guard let regex = try? Regex(filterText) else { return .invalidPattern }
            return regexTestText.contains(regex) ? .match : .noMatch
        }

        func confirm() -> Bool {
            let shouldClose: Bool
            switch self.mode {
            case .add:
                self.addFilter()
                shouldClose = true
            case .edit(let filter):
                shouldClose = self.saveChanges(to: filter)
            }
            return shouldClose
        }


        //MARK: - Private -
        private var editedFilter: Filter? {
            switch self.mode {
            case .add:
                return nil
            case .edit(let filter):
                return filter
            }
        }

        private func differs(from filter: Filter) -> Bool {
            let textChanged = self.filterText != filter.text
            let folderChanged = self.selectedMessageFolder != filter.messageFolder
            let targetChanged = self.selectedFilterTarget != filter.filterTarget
            let matchingChanged = self.selectedFilterMatching != filter.filterMatching
            let caseChanged = self.selectedFilterCase != filter.filterCase
            return textChanged || folderChanged || targetChanged || matchingChanged || caseChanged
        }

        private func addFilter() {
            self.didSave = true
            let filter = self.appManager.persistenceManager.addFilter(text: self.filterText,
                                                                      type: self.filterType,
                                                                      denyFolder: self.selectedMessageFolder,
                                                                      filterTarget: self.selectedFilterTarget,
                                                                      filterMatching: self.selectedFilterMatching,
                                                                      filterCase: self.selectedFilterCase)
            if let filter {
                self.onSaved?(filter)
                self.appManager.flowManager.offerStayReachable()
            }
        }

        private func saveChanges(to filter: Filter) -> Bool {
            let saved = self.appManager.persistenceManager.updateFilter(filter,
                                                                        text: self.filterText,
                                                                        denyFolder: self.selectedMessageFolder,
                                                                        filterTarget: self.selectedFilterTarget,
                                                                        filterMatching: self.selectedFilterMatching,
                                                                        filterCase: self.selectedFilterCase)
            guard saved else {
                Log.debug("filter editor save, filter: \(filter.uuid) → not saved, stays open")
                return false
            }
            self.didSave = true
            self.onSaved?(filter)
            return true
        }
    }
}


//MARK: - Preview -
struct FilterEditorView_Previews: PreviewProvider {
    static var previews: some View {
        ZStack {
            FilterEditorView(model: FilterEditorView.ViewModel(mode: .add(.deny), appManager: AppManager.previews))
        }
    }
}

struct FilterEditorView_EditPreviews: PreviewProvider {
    static var previews: some View {
        let appManager = AppManager.previews
        let filters = appManager.persistenceManager.fetchFilterRecords(for: .allow)
        let filter = filters.first { $0.filterMatching != .regex }
        NavigationStack {
            if let filter {
                FilterEditorView(model: FilterEditorView.ViewModel(mode: .edit(filter), appManager: appManager))
            }
        }
    }
}
