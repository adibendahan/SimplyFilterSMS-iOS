//
//  BlockLanguageView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 07/11/2026.
//

import SwiftUI
import NaturalLanguage


//MARK: - View -
struct BlockLanguageView: View {

    @Environment(\.dismiss)
    var dismiss

    @State private var model: ViewModel

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(self.model.languages) { language in
                        if let localizedName = language.localizedName {
                            Button {
                                self.model.addFilter(language: language)
                                dismiss()
                            } label: {
                                Text(localizedName)
                                    .foregroundStyle(Color.text)
                            }
                        }
                    }
                } header: {
                    if !self.model.languages.isEmpty {
                        Text("lang_supported"~)
                    }
                } // Section
            } // List
            .listStyle(.insetGrouped)
            .navigationTitle("filterList_menu_filterLanguage"~)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundStyle(Color.textSecondary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(TestIdentifier.closeButton.rawValue)
                }
            }
            .persistentStoreReload(self.model)
        } // NavigationStack
    }
}


//MARK: - ViewModel -
extension BlockLanguageView {

    @Observable
    final class ViewModel: BaseViewModel, Identifiable, PersistentStoreReloadRefreshing {
        let id = UUID()
        private(set) var languages: [NLLanguage]
        private let onAdded: ((Filter) -> Void)?

        init(onAdded: ((Filter) -> Void)? = nil,
             appManager: AppManagerProtocol = AppManager.shared) {
            self.onAdded = onAdded
            self.languages = appManager.persistenceManager.blockableLanguages()

            super.init(appManager: appManager)
        }

        func refresh() {
            self.languages = self.appManager.persistenceManager.blockableLanguages()
        }

        func addFilter(language: NLLanguage) {
            let filter = self.appManager.persistenceManager.addFilter(text: language.filterText,
                                                                      type: .denyLanguage,
                                                                      denyFolder: .junk,
                                                                      filterTarget: .body,
                                                                      filterMatching: .contains,
                                                                      filterCase: .caseInsensitive)
            if let filter {
                self.onAdded?(filter)
                self.appManager.flowManager.offerStayReachable()
            }
        }
    }
}


//MARK: - Preview -
#Preview {
    BlockLanguageView(model: BlockLanguageView.ViewModel(appManager: AppManager.previews))
}
