//
//  AboutView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 30/12/2021.
//

import SwiftUI
import MessageUI
import UniformTypeIdentifiers


//MARK: - View -
struct AboutView: View {

    @Environment(\.dismiss)
    var dismiss

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @AppDesign.Scaled(.headerIcon) private var cardLogoSizeRegular: CGFloat
    @AppDesign.Scaled(.headerIconLandscape) private var cardLogoSizeCompact: CGFloat
    @State private var notesExpanded = false

    @StateObject var model: ViewModel

    private let collapsedPeek: CGFloat = -20

    init(model: ViewModel) {
        _model = StateObject(wrappedValue: model)
    }

    var body: some View {
        NavigationView {
            List {
                Section {
                    AdaptiveRow(compactSpacing: AppDesign.Spacing.edge) {
                        Image("logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: cardLogoSize, height: cardLogoSize)
                            .clipShape(RoundedRectangle(cornerRadius: AppDesign.Radius.appIcon(side: cardLogoSize), style: .continuous))
                            .accessibilityHidden(true)
                    } content: {
                        VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                            Text(UntranslatedText.appName)
                                .font(.hero)
                                .foregroundStyle(Color.text)
                                .fixedSize(horizontal: false, vertical: true)

                            Button {
                                model.setClipboard(content: "v\(appVersion) (\(appBuild))", displayName: "a11y_about_versionCopied"~)
                            } label: {
                                Text(verbatim: "v\(appVersion) (\(appBuild))")
                                    .font(.small)
                                    .foregroundStyle(Color.textSecondary)
                                    .padding(.horizontal, AppDesign.Spacing.item)
                                    .padding(.vertical, AppDesign.Spacing.tight)
                                    .background(.secondary.opacity(AppDesign.Opacity.highlight))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: "Version \(appVersion)"))
                            .accessibilityHint("a11y_about_versionHint"~)
                        }
                    }
                    .padding(.vertical, AppDesign.Spacing.item)
                }

                Section {
                    DisclosureGroup(isExpanded: $notesExpanded) {
                        Group {
                            if let attributed = try? AttributedString(markdown: "aboutView_aboutText"~, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                                Text(attributed)
                            } else {
                                Text("aboutView_aboutText"~)
                            }
                        }
                        .font(.plain)
                        .foregroundStyle(Color.text)
                        .padding(.bottom, AppDesign.Spacing.tight)
                        .padding(.leading, AppDesign.LayoutOffset.disclosureFlush)
                    } label: {
                        Label {
                            Text("aboutView_aboutSection"~)
                        } icon: {
                            Image(systemName: "quote.bubble")
                                .foregroundStyle(Color.textSecondary)
                        }
                    }

                    if !notesExpanded {
                        Group {
                            if let attributed = try? AttributedString(markdown: "aboutView_aboutText"~, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
                                Text(attributed)
                            } else {
                                Text("aboutView_aboutText"~)
                            }
                        }
                        .font(.plain)
                        .foregroundStyle(Color.text)
                        .lineLimit(2)
                        .padding(.bottom, self.collapsedPeek)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }

                Section("aboutView_contactSection"~) {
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
                        }
                    }
                }

                Section("aboutView_connectSection"~) {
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
                        }
                    }

                    Link(destination: .appTwitterURL) {
                        Label {
                            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                                Text(UntranslatedText.xName)
                                    .foregroundStyle(Color.text)
                                Text("aboutView_twitter"~)
                                    .foregroundStyle(Color.textSecondary)
                                    .font(.tiny)
                            }
                        } icon: {
                            Image("logo.x")
                                .foregroundStyle(Color.text)
                        }
                    }
                }

                Section("aboutView_supportSection"~) {
                    Button {
                        model.showTipJar = true
                    } label: {
                        Label {
                            Text("tipJar_aboutRow"~)
                                .foregroundStyle(Color.text)
                        } icon: {
                            Image(systemName: "heart.fill")
                                .foregroundStyle(Color.pink)
                        }
                    }

                    Link(destination: .appReviewURL) {
                        Label {
                            Text("aboutView_review"~)
                                .foregroundStyle(Color.text)
                        } icon: {
                            Image(systemName: "star.fill")
                                .foregroundStyle(Color.yellow)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("general_about"~)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("AboutView.closeButton")
                }
            }
            .sheet(isPresented: $model.composeMailScreen) { } content: {
                MailView(isShowing: $model.composeMailScreen, result: $model.result)
                    .ignoresSafeArea(.container, edges: .bottom)
            }
            .sheet(isPresented: $model.showTipJar) {
                TipJarView(model: TipJarView.ViewModel())
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }


    //MARK: - Private -
    private var cardLogoSize: CGFloat {
        let result: CGFloat
        if self.verticalSizeClass == .compact {
            result = self.cardLogoSizeCompact
        } else {
            result = self.cardLogoSizeRegular
        }
        return result
    }
}



//MARK: - ViewModel -
extension AboutView {

    class ViewModel: BaseViewModel, ObservableObject {
        @Published var composeMailScreen: Bool = false {
            didSet {
                guard oldValue != self.composeMailScreen else { return }
                Log.debug("mail compose, shown: \(oldValue) → \(self.composeMailScreen)")
            }
        }
        @Published var showTipJar: Bool = false {
            didSet {
                guard oldValue != self.showTipJar else { return }
                Log.debug("tip jar sheet, shown: \(oldValue) → \(self.showTipJar)")
            }
        }
        @Published var result: Result<MFMailComposeResult, Error>?

        func setClipboard(content: String, displayName: String) {
            UIPasteboard.general.setValue(content, forPasteboardType: UTType.plainText.identifier)
            Log.debug("copied to clipboard, item: \(displayName), content: \(content)")
            self.appManager.flowManager.requestToast(.onClipboardSet(displayName))
        }
    }
}

//MARK: - Preview -
#Preview {
    AboutView(model: AboutView.ViewModel(appManager: AppManager.previews))
}
