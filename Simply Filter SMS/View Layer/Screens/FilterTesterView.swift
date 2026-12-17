//
//  FilterTesterView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 01/02/2022.
//

import SwiftUI
import UIKit
import Combine


//MARK: - View -
struct FilterTesterView: View {
    
    @Environment(\.dismiss)
    var dismiss

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    
    @FocusState private var focusedField: Field?
    @StateObject private var model: ViewModel

    private let messageMinHeight: CGFloat = 80

    init(model: ViewModel = ViewModel()) {
        _model = StateObject(wrappedValue: model)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ZStack(alignment: .top) {
                            Text("testFilters_senderTitle"~)
                                .font(.tiny)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .foregroundStyle(Color.textSecondary)
                                .accessibilityHidden(true)

                            TextField(text: $model.sender) { EmptyView() }
                                .focused($focusedField, equals: .sender)
                                .autocorrectionDisabled()
                                .padding(.top, AppDesign.Spacing.edge)
                                .accessibilityLabel("testFilters_senderTitle"~)
                                .accessibilityIdentifier(TestIdentifier.testSenderInput.rawValue)
                        }
                        .padding(.horizontal, AppDesign.Spacing.rowMargin)
                        .padding(.top, AppDesign.Spacing.rowMargin)
                        .padding(.bottom, AppDesign.Spacing.edge)

                        Divider()
                            .padding(.leading, AppDesign.Spacing.rowMargin)

                        ZStack(alignment: .top) {
                            Text("testFilters_messageTitle"~)
                                .font(.tiny)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .foregroundStyle(Color.textSecondary)
                                .accessibilityHidden(true)

                            TextEditor(text: $model.text)
                                .scrollContentBackground(.hidden)
                                .autocorrectionDisabled()
                                .frame(minHeight: self.messageMinHeight, idealHeight: self.messageMinHeight, alignment: .top)
                                .focused($focusedField, equals: .text)
                                .multilineTextAlignment(.leading)
                                .padding(.top, AppDesign.Spacing.edge)
                                .accessibilityLabel("testFilters_messageTitle"~)
                                .accessibilityIdentifier(TestIdentifier.testBodyInput.rawValue)
                        }
                        .padding(.horizontal, AppDesign.Spacing.rowMargin)
                        .padding(.top, AppDesign.Spacing.edge)

                        ZStack(alignment: .topLeading) {
                            if let result = self.model.result {
                                FilterTesterResultRow(result: result)
                                    .padding(.horizontal, AppDesign.Spacing.rowMargin)
                                    .padding(.top, AppDesign.Spacing.edge)
                                    .id(result.action.rawValue)
                                    .transition(.opacity)
                            }
                        }
                    }
                    .padding(.bottom, AppDesign.Spacing.edge)
                    .background(Color.surfaceRow)
                    .clipShape(RoundedRectangle(cornerRadius: AppDesign.Radius.large, style: .continuous))
                    .padding(.horizontal, AppDesign.Spacing.edge)
                    .padding(.top, AppDesign.Spacing.rowMargin)

                    Text("testFilters_footer"~)
                        .font(.small)
                        .foregroundStyle(Color.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, AppDesign.Spacing.edge + AppDesign.Spacing.rowMargin)
                        .padding(.top, AppDesign.Spacing.item)
                        .padding(.bottom, AppDesign.Spacing.rowMargin)
                }
                .animation(self.reduceMotion ? nil : .easeInOut(duration: 0.28), value: self.model.result?.action.rawValue)
            }
            .background(Color.surfaceScreen.ignoresSafeArea())
            .onChange(of: self.model.result) { _, result in
                guard UIAccessibility.isVoiceOverRunning, let result else { return }
                UIAccessibility.post(notification: .announcement, argument: FilterTesterResultRow.accessibilityText(for: result))
            }
            .onAppear {
                guard self.model.result == nil else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    focusedField = .text
                }
            }
            .navigationTitle("testFilters_title"~)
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
                    .accessibilityIdentifier(TestIdentifier.closeButton.rawValue)
                    .contentShape(Rectangle())
                }
            }
        }
    }
}


//MARK: - ViewModel -
extension FilterTesterView {
    
    enum Field: Int, Hashable, Equatable {
        case text, sender
    }
    
    class ViewModel: BaseViewModel, ObservableObject {
        @Published var text: String = ""
        @Published var sender: String = ""
        @Published var result: MessageEvaluationResult?

        override init(appManager: AppManagerProtocol = AppManager.shared) {
            super.init(appManager: appManager)
            let input = Publishers.CombineLatest(self.$text, self.$sender)

            input
                .filter { text, sender in text.isEmpty && sender.isEmpty }
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _, _ in self?.clearResult() }
                .store(in: &self.disposables)

            input
                .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
                .filter { text, sender in !text.isEmpty || !sender.isEmpty }
                .sink { [weak self] text, sender in self?.updateResult(text: text, sender: sender) }
                .store(in: &self.disposables)
        }
        
        private var disposables = Set<AnyCancellable>()

        private func clearResult() {
            guard self.result != nil else { return }
            self.result = nil
        }

        private func updateResult(text: String, sender: String) {
            let evaluator = self.appManager.messageEvaluationManager
            let next: MessageEvaluationResult
            if sender.isEmpty {
                next = evaluator.evaluateMessage(body: text)
            }
            else {
                next = evaluator.evaluateMessage(body: text, sender: sender)
            }
            guard next != self.result else { return }
            self.result = next
        }
    }
}


//MARK: - Preview -
#Preview("Empty") {
    FilterTesterView(model: FilterTesterView.ViewModel(appManager: AppManager.previews))
}

#Preview("Junk result") {
    let model = FilterTesterView.ViewModel(appManager: AppManager.previews)
    model.sender = "Amazon"
    model.text = "Your package has shipped. Track it here: https://amzn.to/xyz"
    model.result = MessageEvaluationResult(action: .junk, match: .userFilter("amazon"))
    return FilterTesterView(model: model)
}

#Preview("Allowed result") {
    let model = FilterTesterView.ViewModel(appManager: AppManager.previews)
    model.sender = "Mom"
    model.text = "Running late, be home soon"
    model.result = MessageEvaluationResult(action: .allow, match: .noMatch)
    return FilterTesterView(model: model)
}
