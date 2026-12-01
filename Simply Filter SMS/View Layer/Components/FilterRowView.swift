//
//  FilterRowView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 07/02/2022.
//

import SwiftUI
import NaturalLanguage


//MARK: - View -
struct FilterRowView: View {

    var dotFilterID: UUID?
    var focusedFilterID: FocusState<UUID?>.Binding
    @ObservedObject var model: ViewModel
    var onOpenEditor: (() -> Void)? = nil
    @Environment(\.editMode) private var editMode
    @State private var isEditingText = false
    @State private var showDuplicateError = false
    @State private var showInvalidRegexError = false
    @State private var dotOpacity: Double = 0

    var body: some View {
        if self.model.filterType.supportsAdvancedOptions {
            self.editableRow
        } else {
            self.languageRow
        }
    }

    private var isListEditing: Bool {
        return self.editMode?.wrappedValue.isEditing ?? false
    }

    private var editableRow: some View {
        return HStack(alignment: .center, spacing: AppDesign.Spacing.item) {
            self.leadingIcon
                .accessibilityHidden(true)

            self.filterText
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: AppDesign.Spacing.item) {
                ForEach(self.model.optionIconNames, id: \.self) { iconName in
                    Image(systemName: iconName)
                        .font(.small)
                        .foregroundStyle(Color.textSecondary)
                }
                Image(systemName: "chevron.forward")
                    .font(.small.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .opacity(self.isListEditing ? 0 : 1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(self.model.optionsSummary)
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("a11y_filterRow_editHint"~)
            .accessibilityAction {
                self.openEditor()
            }
        }
        .overlay(alignment: .leading) {
            self.marginDot
        }
        .contentShape(Rectangle())
        .gesture(self.rowTapGesture, including: self.isListEditing ? .subviews : .all)
        .accessibilityElement(children: .contain)
    }

    private var languageRow: some View {
        return HStack(alignment: .center, spacing: AppDesign.Spacing.item) {
            self.leadingIcon
                .accessibilityLabel(String(format: "a11y_filterRow_folderLabel"~, self.model.messageFolder.name))

            Text(self.model.languageName)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilitySortPriority(1)
        }
        .overlay(alignment: .leading) {
            self.marginDot
        }
        .accessibilityElement(children: .combine)
    }

    private var leadingIcon: some View {
        return Image(systemName: self.model.leadingIconName)
            .font(.plain)
            .foregroundStyle(self.model.leadingIconColor)
            .adaptiveIconColumn()
    }

    private var rowTapGesture: some Gesture {
        return TapGesture()
            .onEnded { _ in
                self.rowTapped()
            }
    }

    private func rowTapped() {
        guard self.focusedFilterID.wrappedValue == nil else {
            Log.debug("filter row tapped while editing, filter: \(self.model.id) → editing ended")
            self.focusedFilterID.wrappedValue = nil
            return
        }
        self.openEditor()
    }

    private func openEditor() {
        Log.debug("filter row tapped, filter: \(self.model.id) → editor")
        self.onOpenEditor?()
    }

    private var marginDot: some View {
        return newItemDot
            .offset(x: -(AppDesign.Apple.pageDot + AppDesign.Spacing.tight))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var newItemDot: some View {
        return Image(systemName: "circle.fill")
            .resizable()
            .frame(width: AppDesign.Apple.pageDot, height: AppDesign.Apple.pageDot)
            .foregroundStyle(.tint)
            .opacity(dotOpacity)
            .onAppear {
                guard dotFilterID == model.id, dotOpacity == 0 else { return }
                dotOpacity = 1.0
                DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                    withAnimation(.easeOut(duration: 1.0)) {
                        dotOpacity = 0.0
                    }
                }
            }
            .onChange(of: dotFilterID) { _, newID in
                guard newID == model.id, dotOpacity == 0 else { return }
                dotOpacity = 1.0
                DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                    withAnimation(.easeOut(duration: 1.0)) {
                        dotOpacity = 0.0
                    }
                }
            }
    }

    private var filterText: some View {
        return HStack(alignment: .center) {
            Text(self.model.text)
                .lineLimit(1)
                .hidden()
                .frame(minWidth: AppDesign.Apple.minTapTarget,
                       maxWidth: self.isEditingText ? .infinity : nil,
                       alignment: .leading)
                .overlay(alignment: .leading) {
                    self.editableText
                }
                .font(self.model.filterMatching == .regex ? .plain.monospaced() : .plain)
                .layoutPriority(1)

            if self.isEditingText && self.showDuplicateError {
                FilterBadge(text: "addFilter_duplicate"~, color: Color.textError, systemImage: "xmark.circle.fill")
            } else if self.isEditingText && self.showInvalidRegexError {
                FilterBadge(text: "addFilter_invalidRegex"~, color: Color.textError, systemImage: "xmark.circle.fill")
            }
        }
    }

    private var editableText: some View {
        return EditableText(
            $model.text,
            focusID: model.id,
            focusedID: focusedFilterID,
            minimumCharacters: kMinimumFilterLength,
            attributedText: self.model.filterMatching == .regex ? { $0.highlightedAsRegex } : nil,
            onCommit: {
                self.model.updateFilter(filterText: self.model.text)
                self.showDuplicateError = false
                self.showInvalidRegexError = false
            },
            onEditingChanged: { isEditing in
                withAnimation {
                    self.isEditingText = isEditing
                    if !isEditing {
                        self.showDuplicateError = false
                        self.showInvalidRegexError = false
                    }
                }
            },
            onTextChange: { text in
                self.showDuplicateError = self.model.isLiveDuplicate(text: text)
                self.showInvalidRegexError = self.model.isLiveInvalidRegex(text: text)
            })
    }
}


//MARK: - View Model -
extension FilterRowView {
    
    class ViewModel: BaseViewModel, ObservableObject, Identifiable {
        let id: UUID
        @Published private(set) var filter: Filter
        @Published private(set) var onUpdate: ((Bool) -> ())?
        @Published var text: String
        @Published private(set) var committedText: String
        @Published private(set) var filterType: FilterType
        @Published private(set) var filterTarget: FilterTarget
        @Published private(set) var filterMatching: FilterMatching
        @Published private(set) var filterCase: FilterCase
        @Published private(set) var messageFolder: MessageFolder

        init(filter: Filter,
             onUpdate: ((Bool) -> ())? = nil,
             appManager: AppManagerProtocol = AppManager.shared) {

            if let uuid = filter.uuid {
                self.id = uuid
            }
            else {
                let uuid = UUID()
                filter.uuid = uuid
                self.id = uuid
            }
            self.filter = filter
            self.onUpdate = onUpdate
            self.text = filter.text ?? "general_null"~
            self.committedText = filter.text ?? ""
            self.filterType = filter.filterType
            self.filterTarget = filter.filterTarget
            self.filterMatching = filter.filterMatching
            self.filterCase = filter.filterCase
            self.messageFolder = filter.messageFolder
            super.init(appManager: appManager)
        }

        func updateFilter(_ filter: Filter) {
            let previousText = self.committedText
            self.filter = filter
            self.committedText = filter.text ?? ""
            if self.text == previousText {
                self.text = filter.text ?? "general_null"~
            }
            self.cacheOptions()
        }
        
        var optionsSummary: String {
            return FilterRowView.optionsSummary(target: self.filterTarget,
                                                matching: self.filterMatching,
                                                filterCase: self.filterCase)
        }

        var optionIconNames: [String] {
            return FilterRowView.optionIconNames(matching: self.filterMatching, filterCase: self.filterCase)
        }

        var leadingIconName: String {
            return FilterRowView.leadingIconName(type: self.filterType,
                                                 target: self.filterTarget,
                                                 folder: self.messageFolder)
        }

        var leadingIconColor: Color {
            return self.filterType.iconColor
        }

        var languageName: String {
            let language = NLLanguage(filterText: self.committedText)
            guard language != .undetermined, let localizedName = language.localizedName else { return self.committedText }
            return localizedName
        }

        func updateFilter(denyFolder: MessageFolder) {
            let saved = self.appManager.persistenceManager.updateFilter(self.filter,
                                                                        text: self.committedText,
                                                                        denyFolder: denyFolder,
                                                                        filterTarget: self.filterTarget,
                                                                        filterMatching: self.filterMatching,
                                                                        filterCase: self.filterCase)
            guard saved else {
                Log.debug("folder not saved, filter: \(self.id), folder: \(denyFolder) → skipped")
                return
            }
            self.onUpdate?(true)
        }
        
        func isLiveDuplicate(text: String) -> Bool {
            return self.appManager.persistenceManager.isDuplicateFilter(
                text: text,
                filterTarget: self.filterTarget,
                filterMatching: self.filterMatching,
                filterCase: self.filterCase,
                excluding: self.filter)
        }

        func isLiveInvalidRegex(text: String) -> Bool {
            guard self.filterMatching == .regex, !text.isEmpty else { return false }
            return (try? Regex(text)) == nil
        }

        func updateFilter(filterText: String) {
            let current = self.committedText

            guard filterText != current else {
                Log.debug("text unchanged, text: \(current) → skipped")
                return
            }

            guard !self.isLiveInvalidRegex(text: filterText) else {
                Log.debug("invalid regex, text: \(filterText), current: \(current) → reverted")
                self.text = current
                return
            }

            guard !self.isLiveDuplicate(text: filterText) else {
                Log.debug("duplicate, text: \(filterText), current: \(current) → reverted")
                self.text = current
                return
            }

            self.appManager.persistenceManager.updateFilter(self.filter, filterText: filterText)

            guard self.filter.text == filterText else {
                Log.debug("save failed, text: \(filterText), current: \(current) → reverted")
                self.text = current
                return
            }

            self.committedText = filterText
            self.onUpdate?(false)
        }

        private func cacheOptions() {
            self.filterType = self.filter.filterType
            self.filterTarget = self.filter.filterTarget
            self.filterMatching = self.filter.filterMatching
            self.filterCase = self.filter.filterCase
            self.messageFolder = self.filter.messageFolder
        }
    }
}


//MARK: - Row Content -
extension FilterRowView {

    static func leadingIconName(type: FilterType, target: FilterTarget, folder: MessageFolder) -> String {
        let iconName: String
        if type == .denyLanguage {
            iconName = folder.iconName
        } else {
            iconName = target.icon
        }
        return iconName
    }

    static func optionIconNames(matching: FilterMatching, filterCase: FilterCase) -> [String] {
        var names: [String] = []
        if matching == .exact {
            names.append(FilterMatching.exact.icon)
        }
        if Self.isCaseSensitive(matching: matching, filterCase: filterCase) {
            names.append(FilterCase.caseSensitive.icon)
        }
        return names
    }

    static func optionsSummary(target: FilterTarget, matching: FilterMatching, filterCase: FilterCase) -> String {
        let sentence: String
        switch (target, matching) {
        case (.all, .contains):
            sentence = "filterSummary_all_contains"~
        case (.all, .exact):
            sentence = "filterSummary_all_exact"~
        case (.all, .regex):
            sentence = "filterSummary_all_regex"~
        case (.sender, .contains):
            sentence = "filterSummary_sender_contains"~
        case (.sender, .exact):
            sentence = "filterSummary_sender_exact"~
        case (.sender, .regex):
            sentence = "filterSummary_sender_regex"~
        case (.body, .contains):
            sentence = "filterSummary_body_contains"~
        case (.body, .exact):
            sentence = "filterSummary_body_exact"~
        case (.body, .regex):
            sentence = "filterSummary_body_regex"~
        }
        let isCaseSensitive = Self.isCaseSensitive(matching: matching, filterCase: filterCase)
        let withCase = isCaseSensitive ? String(format: "filterSummary_caseSensitive"~, sentence) : sentence
        return withCase.capitalizingFirstLetter
    }

    private static func isCaseSensitive(matching: FilterMatching, filterCase: FilterCase) -> Bool {
        return matching != .regex && filterCase == .caseSensitive
    }
}


//MARK: - Preview -
struct FilterRowView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            FiltersView(model: FiltersView.ViewModel(filterType: .deny, appManager: AppManager.previews))
        }
    }
}
