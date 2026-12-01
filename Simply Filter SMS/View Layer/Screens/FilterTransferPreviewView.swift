//
//  FilterTransferPreviewView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 15/08/2026.
//

import SwiftUI


//MARK: - View -
struct FilterTransferPreviewView: View {

    @Environment(\.dismiss)
    var dismiss

    @StateObject var model: ViewModel

    init(model: ViewModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationView {
            List {
                Section {
                    ForEach(FilterType.allCases
                        .sorted(by: { $0.sortIndex < $1.sortIndex })
                        .filter({ self.model.candidates(for: $0).isEmpty == false || self.model.willForceClear($0) }), id: \.self) { filterType in
                        NavigationLink {
                            FilterTransferCandidateListView(filterType: filterType,
                                                            candidates: self.model.candidates(for: filterType),
                                                            selection: self.model)
                        } label: {
                            FilterTransferTypeRow(filterType: filterType,
                                                  count: self.model.selectedCount(for: filterType),
                                                  willClear: self.model.willForceClear(filterType))
                        }
                        .accentColor(Color(.tertiaryLabel))
                        .disabled(self.model.candidates(for: filterType).isEmpty)
                    }
                } header: {
                    Text(self.model.sectionTitle)
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                        Text(self.model.subtitle)

                        if self.model.kind == .importFilters, self.model.preview.duplicateCount > 0 {
                            Text("importFilters_duplicates"~ + ": \(self.model.preview.duplicateCount)")
                        }

                        if self.model.kind == .importFilters, self.model.preview.invalidCount > 0 {
                            Text("importFilters_invalid"~ + ": \(self.model.preview.invalidCount)")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(self.model.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        self.dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(.textSecondary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(self.model.confirmTitle) {
                        if self.model.confirm() {
                            self.dismiss()
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(self.model.selectedCount == 0 || self.model.exportFile != nil)
                    .accessibilityIdentifier(TestIdentifier.transferConfirmButton.rawValue)
                }
            }
        }
        .sheet(item: self.$model.exportFile) {
            self.dismiss()
        } content: { file in
            ShareSheet(items: [file.url])
        }
    }
}


//MARK: - Filter Type Row -
struct FilterTransferTypeRow: View {

    let filterType: FilterType
    let count: Int
    var willClear: Bool = false

    var body: some View {
        let activeCount = String.localizedStringWithFormat("general_active_count"~, self.count)

        AdaptiveRow {
            Image(systemName: filterType.iconName)
                .foregroundColor(filterType.iconColor)
                .adaptiveIconColumn()
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                Text(filterType.name)
                    .padding(.leading, AppDesign.Spacing.item)
                    .fixedSize(horizontal: false, vertical: true)

                if self.willClear {
                    Text("\(Image(systemName: "exclamationmark.triangle.fill")) \("importFilters_willClear"~)")
                        .font(.tiny)
                        .foregroundColor(.textError)
                        .padding(.leading, AppDesign.Spacing.item)
                }
            }
        } trailing: {
            Text(activeCount)
                .contentTransition(.numericText(value: Double(self.count)))
                .textCase(.uppercase)
                .foregroundColor(.textSecondary)
                .font(.tiny)
                .limitedDynamicTypeSize()
        }
    }
}


//MARK: - Candidate List -
struct FilterTransferCandidateListView: View {

    let filterType: FilterType
    let candidates: [FilterTransferCandidate]
    var selection: FilterTransferPreviewView.ViewModel? = nil

    private var folderSections: [MessageFolder] {
        guard self.filterType == .deny else { return [] }
        return MessageFolder.allCases.filter { folder in
            self.candidates.contains { $0.denyFolder == folder }
        }
    }

    private func candidates(in folder: MessageFolder) -> [FilterTransferCandidate] {
        return self.candidates.filter { $0.denyFolder == folder }
    }

    var body: some View {
        if let selection = self.selection {
            SelectableList(listView: self, model: selection)
        } else {
            self.list(selectedIDs: nil)
        }
    }

    private struct SelectableList: View {
        let listView: FilterTransferCandidateListView
        @ObservedObject var model: FilterTransferPreviewView.ViewModel

        var body: some View {
            self.listView.list(selectedIDs: self.$model.selectedIDs)
        }
    }

    private func list(selectedIDs: Binding<Set<UUID>>?) -> some View {
        List(selection: selectedIDs) {
            if self.folderSections.isEmpty {
                Section {
                    self.candidateRows(self.candidates)
                } header: {
                    if self.selection != nil {
                        self.sectionHeader(self.candidates, title: nil)
                    }
                }
            } else {
                ForEach(self.folderSections) { folder in
                    Section {
                        self.candidateRows(self.candidates(in: folder))
                    } header: {
                        self.sectionHeader(self.candidates(in: folder), title: folder.name)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(selectedIDs == nil ? .inactive : .active))
        .navigationTitle(self.filterType.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func candidateRows(_ candidates: [FilterTransferCandidate]) -> some View {
        return ForEach(candidates) { candidate in
            self.candidateRow(candidate)
        }
    }

    private func sectionHeader(_ candidates: [FilterTransferCandidate], title: String?) -> some View {
        return HStack(spacing: AppDesign.Spacing.item) {
            if let selection = self.selection {
                let state = selection.selectionState(for: candidates)
                Button {
                    selection.toggleSelection(for: candidates)
                } label: {
                    Image(systemName: self.selectionIconName(state))
                        .foregroundStyle(.tint)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(self.selectionTitle(state))

                if title == nil {
                    Text(self.selectionTitle(state))
                        .accessibilityHidden(true)
                }
            }
            if let title {
                Text(title)
            }
        }
    }

    private func selectionIconName(_ state: FilterTransferPreviewView.SectionSelection) -> String {
        let iconName: String
        switch state {
        case .all:
            iconName = "checkmark.circle.fill"
        case .some:
            iconName = "minus.circle.fill"
        case .none:
            iconName = "circle"
        }
        return iconName
    }

    private func selectionTitle(_ state: FilterTransferPreviewView.SectionSelection) -> String {
        return state == .all ? "importFilters_selectNone"~ : "importFilters_selectAll"~
    }

    private func candidateRow(_ candidate: FilterTransferCandidate) -> some View {
        let iconName = FilterRowView.leadingIconName(type: candidate.type,
                                                     target: candidate.filterTarget,
                                                     folder: candidate.denyFolder)
        let optionIconNames = FilterRowView.optionIconNames(matching: candidate.filterMatching,
                                                            filterCase: candidate.filterCase)
        return HStack(alignment: .center, spacing: AppDesign.Spacing.item) {
            Image(systemName: iconName)
                .font(.plain)
                .foregroundStyle(candidate.type.iconColor)
                .adaptiveIconColumn()

            self.candidateText(candidate)
                .marquee()
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(optionIconNames, id: \.self) { optionIconName in
                Image(systemName: optionIconName)
                    .font(.small)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .tag(candidate.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(self.candidateAccessibilityLabel(candidate))
    }

    @ViewBuilder
    private func candidateText(_ candidate: FilterTransferCandidate) -> some View {
        if candidate.type == .denyLanguage {
            Text(FilterRowView.languageName(filterText: candidate.text))
                .font(.plain)
        } else if candidate.filterMatching == .regex {
            Text(candidate.text.highlightedAsRegex)
                .font(.plain.monospaced())
        } else {
            Text(candidate.text)
                .font(.plain)
        }
    }

    private func candidateAccessibilityLabel(_ candidate: FilterTransferCandidate) -> String {
        let parts: [String]
        if candidate.type == .denyLanguage {
            let languageName = FilterRowView.languageName(filterText: candidate.text)
            let folder = String(format: "a11y_filterRow_folderLabel"~, candidate.denyFolder.name)
            parts = [languageName, folder]
        } else {
            let summary = FilterRowView.optionsSummary(target: candidate.filterTarget,
                                                       matching: candidate.filterMatching,
                                                       filterCase: candidate.filterCase)
            parts = [candidate.text, summary]
        }
        return parts.joined(separator: ", ")
    }
}


//MARK: - ViewModel -
extension FilterTransferPreviewView {

    enum SectionSelection {
        case none, some, all
    }

    class ViewModel: BaseViewModel, ObservableObject {
        let preview: FilterTransferPreview
        let kind: FilterTransferKind
        @Published var selectedIDs: Set<UUID>
        @Published var exportFile: ExportFile?

        override init(appManager: AppManagerProtocol = AppManager.shared) {
            self.preview = appManager.filterTransferManager.pendingPreview
            self.kind = appManager.filterTransferManager.pendingKind
            self.selectedIDs = Set(self.preview.candidates.map({ $0.id }))
            super.init(appManager: appManager)
        }

        var title: String {
            return self.kind == .exportFilters ? "exportFilters_title"~ : "importFilters_title"~
        }

        var sectionTitle: String {
            return self.kind == .exportFilters ? "exportFilters_sectionTitle"~ : "importFilters_sectionTitle"~
        }

        var subtitle: String {
            return self.kind == .exportFilters ? "exportFilters_subtitle"~ : "importFilters_subtitle"~
        }

        var confirmTitle: String {
            return self.kind == .exportFilters ? "exportFilters_confirm"~ : "importFilters_confirm"~
        }

        var selectedCount: Int {
            return self.selectedIDs.count
        }

        func willForceClear(_ type: FilterType) -> Bool {
            return self.kind == .importFilters && self.preview.forceClearTypes.contains(type)
        }

        func candidates(for type: FilterType) -> [FilterTransferCandidate] {
            return self.preview.candidates.filter({ $0.type == type })
        }

        func selectedCount(for type: FilterType) -> Int {
            return self.candidates(for: type).filter({ self.selectedIDs.contains($0.id) }).count
        }

        func selectionState(for candidates: [FilterTransferCandidate]) -> SectionSelection {
            let selected = candidates.filter({ self.selectedIDs.contains($0.id) }).count
            if selected == 0 { return .none }
            if selected == candidates.count { return .all }
            return .some
        }

        func toggleSelection(for candidates: [FilterTransferCandidate]) {
            let ids = Set(candidates.map({ $0.id }))
            if self.selectionState(for: candidates) == .all {
                self.selectedIDs.subtract(ids)
            }
            else {
                self.selectedIDs.formUnion(ids)
            }
        }

        func confirm() -> Bool {
            let selected = self.preview.candidates.filter({ self.selectedIDs.contains($0.id) })
            guard selected.isEmpty == false else { return false }

            switch self.kind {
            case .importFilters:
                _ = self.appManager.filterTransferManager.importFilters(selected)
                return true
            case .exportFilters:
                do {
                    let url = try self.appManager.filterTransferManager.writeExportFile(candidates: selected)
                    self.exportFile = ExportFile(url: url)
                    return false
                } catch {
                    Log.error("export failed, filters: \(selected.count)", error: error)
                    return false
                }
            }
        }
    }
}


//MARK: - Preview -
struct FilterTransferPreviewView_Previews: PreviewProvider {
    static var previews: some View {
        FilterTransferPreviewView(model: self.previewModel())
    }

    private static func previewModel() -> FilterTransferPreviewView.ViewModel {
        let appManager = AppManager.previews
        let payload = FilterExportPayload(
            format: FilterExportPayload.formatIdentifier,
            version: FilterExportPayload.currentVersion,
            exportedAt: Date(),
            appVersion: appVersion,
            name: nil,
            description: nil,
            author: nil,
            homepage: nil,
            locale: nil,
            filters: [
                FilterExportRecord(text: "promo",
                                   type: FilterType.deny.exportKey,
                                   folder: MessageFolder.junk.exportKey,
                                   target: FilterTarget.body.exportKey,
                                   matching: FilterMatching.contains.exportKey,
                                   caseSensitivity: FilterCase.caseInsensitive.exportKey)
            ],
            forceClearBeforeImport: nil
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(payload) {
            _ = try? appManager.filterTransferManager.queueImport(data: data)
        }
        return FilterTransferPreviewView.ViewModel(appManager: appManager)
    }
}
