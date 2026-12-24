//
//  HelpView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 14/01/2022.
//

import SwiftUI
import AppIntents
import NaturalLanguage
import MessageUI
import UniformTypeIdentifiers


//MARK: - View -
struct HelpView: View {

    @Environment(\.dismiss)
    var dismiss

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.colorScheme)
    private var colorScheme

    @State private var model: ViewModel

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack(path: self.$model.path) {
            List {
                Section {
                    Button {
                        model.onRequestScreen?(.enableExtension)
                        dismiss()
                    } label: {
                        AdaptiveRow {
                            Image(systemName: "switch.2")
                                .foregroundStyle(.tint)
                                .font(.plain)
                                .adaptiveIconColumn()
                                .accessibilityHidden(true)
                        } content: {
                            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                                Text("help_enableFiltering_title"~)
                                    .font(.plain)
                                    .foregroundStyle(Color.text)
                                Text("help_enableFiltering_caption"~)
                                    .font(.tiny)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        .background(ListCellHighlight())
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("a11y_help_enableFilteringHint"~)

                    Button {
                        model.onRequestScreen?(.enableReportingExtension)
                        dismiss()
                    } label: {
                        AdaptiveRow {
                            Image(systemName: "wand.and.stars")
                                .foregroundStyle(.tint)
                                .font(.plain)
                                .adaptiveIconColumn()
                                .accessibilityHidden(true)
                        } content: {
                            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                                Text("help_enableReporting_title"~)
                                    .font(.plain)
                                    .foregroundStyle(Color.text)
                                Text("help_enableReporting_caption"~)
                                    .font(.tiny)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        .background(ListCellHighlight())
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("a11y_help_enableReportingHint"~)
                } header: {
                    Text("help_getStarted"~)
                        .accessibilityAddTraits(.isHeader)
                }

                Section {
                    if model.showsSiriTips {
                        VStack(spacing: AppDesign.Spacing.item) {
                            ScrollView(.horizontal) {
                                HStack(spacing: AppDesign.Spacing.item) {
                                    ForEach(model.siriTipSlots, id: \.self) { slot in
                                        siriTipView(model.siriTip(at: slot))
                                            .containerRelativeFrame(.horizontal)
                                            .id(slot)
                                    }
                                }
                                .scrollTargetLayout()
                            }
                            .scrollIndicators(.hidden)
                            .scrollTargetBehavior(.viewAligned)
                            .scrollPosition(id: $model.siriTipSlot)
                            .onScrollSettled(of: model.siriTipSlot) {
                                var transaction = Transaction()
                                transaction.disablesAnimations = true
                                withTransaction(transaction) {
                                    model.recenterSiriTips()
                                }
                            }

                            HStack(spacing: AppDesign.Spacing.item) {
                                ForEach(HelpSiriTip.allCases, id: \.self) { tip in
                                    Circle()
                                        .fill(tip == model.currentSiriTip ? Color.text : Color(.tertiaryLabel))
                                        .frame(width: AppDesign.Apple.pageDot, height: AppDesign.Apple.pageDot)
                                }
                            }
                            .accessibilityHidden(true)
                        }
                    }

                    VStack(spacing: AppDesign.Spacing.item) {
                        Text("help_shortcuts_caption"~)
                            .font(.tiny)
                            .foregroundStyle(Color.textSecondary)
                            .multilineTextAlignment(.center)

                        ShortcutsLink()
                            .shortcutsLinkStyle(colorScheme == .dark ? .darkOutline : .lightOutline)
                    }
                    .frame(maxWidth: .infinity)
                } header: {
                    Text("help_siriShortcuts"~)
                        .accessibilityAddTraits(.isHeader)
                }

                Section {
                    NavigationLink(value: Route.faq) {
                        AdaptiveRow {
                            Image(systemName: "questionmark.bubble")
                                .foregroundStyle(.tint)
                                .font(.plain)
                                .adaptiveIconColumn()
                                .accessibilityHidden(true)
                        } content: {
                            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                                Text("help_faq_title"~)
                                    .font(.plain)
                                    .foregroundStyle(Color.text)
                                Text("help_faq_caption"~)
                                    .font(.tiny)
                                    .foregroundStyle(Color.textSecondary)
                            }
                        }
                        .background(ListCellHighlight())
                    }
                    .accessibilityElement(children: .combine)
                } header: {
                    Text("faq_section"~)
                        .accessibilityAddTraits(.isHeader)
                }

                Section {
                    Button {
                        if MFMailComposeViewController.canSendMail() {
                            model.composeMailScreen = true
                        } else {
                            model.setClipboard(content: kSupportEmail, displayName: "aboutView_sendMail"~)
                        }
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                                Text("aboutView_sendMail"~)
                                    .foregroundStyle(Color.text)
                                Text(kSupportEmail)
                                    .foregroundStyle(Color.textSecondary)
                                    .font(.tiny)
                            }
                        } icon: {
                            Image(systemName: "envelope.fill")
                                .foregroundStyle(.tint)
                                .accessibilityHidden(true)
                        }
                        .background(ListCellHighlight())
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("a11y_help_emailHint"~)

                    Link(destination: .appGithubURL) {
                        Label {
                            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                                Text("aboutView_github"~)
                                    .foregroundStyle(Color.text)
                                Text(URL.appGithubURL.lastPathComponent)
                                    .foregroundStyle(Color.textSecondary)
                                    .font(.tiny)
                            }
                        } icon: {
                            Image("logo.github")
                                .foregroundStyle(Color.text)
                                .accessibilityHidden(true)
                        }
                        .background(ListCellHighlight())
                    }
                    .accessibilityElement(children: .combine)
                } header: {
                    Text("aboutView_contactSection"~)
                        .accessibilityAddTraits(.isHeader)
                }
            }
            .listStyle(.insetGrouped)
            .navigationDestination(for: Route.self) { _ in
                FAQView(model: self.model.faqViewModel) {
                    self.dismiss()
                }
            }
            .navigationTitle("menu_help"~)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                }
            }
            .sheet(isPresented: $model.composeMailScreen) { } content: {
                MailView(isShowing: $model.composeMailScreen, result: $model.result)
                    .ignoresSafeArea(.container, edges: .bottom)
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    @ViewBuilder
    private func siriTipView(_ tip: HelpSiriTip) -> some View {
        switch tip {
        case .addFilter:
            SiriTipView(intent: AddFilterIntent(list: .block), isVisible: $model.showsSiriTips)
        case .checkMessage:
            SiriTipView(intent: CheckMessageIntent(), isVisible: $model.showsSiriTips)
        case .removeFilter:
            SiriTipView(intent: RemoveFilterIntent(), isVisible: $model.showsSiriTips)
        case .blockLanguage:
            SiriTipView(intent: BlockLanguageIntent(language: model.siriTipLanguage), isVisible: $model.showsSiriTips)
        case .updateLists:
            SiriTipView(intent: UpdateFilterListsIntent(), isVisible: $model.showsSiriTips)
        }
    }
}


private extension View {
    @ViewBuilder
    func onScrollSettled<Value: Equatable>(of value: Value, perform action: @escaping () -> Void) -> some View {
        if #available(iOS 18.0, *) {
            self.onScrollPhaseChange { _, phase in
                if phase == .idle {
                    action()
                }
            }
        } else {
            self.onChange(of: value) { _, _ in
                let settleDelay: Duration = .milliseconds(400)
                Task {
                    try? await Task.sleep(for: settleDelay)
                    action()
                }
            }
        }
    }
}


enum HelpSiriTip: CaseIterable, Hashable {
    case addFilter, checkMessage, removeFilter, blockLanguage, updateLists
}


//MARK: - ViewModel -
extension HelpView {

    enum Route: Hashable {
        case faq
    }

    @Observable
    class ViewModel: BaseViewModel {
        var siriTipSlot: Int?
        let siriTipLanguage: LanguageEntity?
        var showsSiriTips: Bool {
            didSet {
                guard !self.showsSiriTips else { return }
                Log.debug("help siri tips, dismissed")
                self.defaultsManager.didDismissHelpSiriTips = true
            }
        }
        var composeMailScreen: Bool = false {
            didSet {
                guard oldValue != self.composeMailScreen else { return }
                Log.debug("mail compose, shown: \(oldValue) → \(self.composeMailScreen)")
            }
        }
        var result: Result<MFMailComposeResult, Error>?
        var path: [Route] = []
        let onRequestScreen: ((Screen) -> Void)?
        let faqViewModel: FAQView.ViewModel

        init(appManager: AppManagerProtocol = AppManager.shared,
             onRequestScreen: ((Screen) -> Void)? = nil) {
            self.onRequestScreen = onRequestScreen
            self.showsSiriTips = !appManager.defaultsManager.didDismissHelpSiriTips
            self.siriTipSlot = HelpSiriTip.allCases.count + Int.random(in: 0..<HelpSiriTip.allCases.count)
            self.siriTipLanguage = Self.makeSiriTipLanguage()
            self.faqViewModel = FAQView.ViewModel(appManager: appManager)
            super.init(appManager: appManager)
            self.revealSearchFocus()
        }

        var siriTipSlots: [Int] {
            return Array(0..<(HelpSiriTip.allCases.count * Self.siriTipCopies))
        }

        var currentSiriTip: HelpSiriTip? {
            return self.siriTipSlot.map { self.siriTip(at: $0) }
        }

        func siriTip(at slot: Int) -> HelpSiriTip {
            return HelpSiriTip.allCases[slot % HelpSiriTip.allCases.count]
        }

        func recenterSiriTips() {
            guard let slot = self.siriTipSlot else { return }
            let tipCount = HelpSiriTip.allCases.count
            let middleSlot = tipCount + slot % tipCount
            guard middleSlot != slot else { return }
            self.siriTipSlot = middleSlot
        }

        func setClipboard(content: String, displayName: String) {
            UIPasteboard.general.setValue(content, forPasteboardType: UTType.plainText.identifier)
            Log.debug("copied to clipboard, item: \(displayName), content: \(content)")
            self.appManager.flowManager.requestToast(.onClipboardSet(displayName))
        }


        //MARK: - Private -
        private func revealSearchFocus() {
            guard let faq = self.appManager.searchManager.takeFocus(\.faq) else { return }
            self.faqViewModel.reveal(faq)
            self.path = [.faq]
        }

        private static let siriTipCopies = 3

        private static func makeSiriTipLanguage() -> LanguageEntity? {
            let deviceLanguage = Locale.preferredLanguages.first ?? ""
            let candidates = NLLanguage.allSupportedCases.filter { !deviceLanguage.hasPrefix($0.rawValue) }
            let language = candidates.randomElement()
            return language.map { LanguageEntity(id: $0.rawValue) }
        }
    }
}


//MARK: - Preview -
#Preview {
    HelpView(model: HelpView.ViewModel(appManager: AppManager.previews))
}
