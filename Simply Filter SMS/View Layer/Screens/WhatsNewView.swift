//
//  WhatsNewView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 16/02/2026.
//

import SwiftUI


//MARK: - View -
struct WhatsNewView: View {

    @Environment(\.dismiss)
    var dismiss

    @State private var model: ViewModel

    @AppDesign.Scaled(.iconColumn) private var iconSize: CGFloat
    @AppDesign.Scaled(.strongCapHeight) private var titleCapHeight: CGFloat
    @ScaledMetric(relativeTo: .largeTitle) private var heroCollapseDistance: CGFloat = 200

    @State private var hasAppeared = false
    @State private var heroCollapse: CGFloat = 0

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    WhatsNewOrbitView(entries: self.model.orbitEntries, hasAppeared: self.hasAppeared, collapse: self.heroCollapse, size: self.model.heroAnimationSize)
                        .padding(.top, AppDesign.Spacing.item)

                    if let currentSection = self.model.currentSection {
                        self.releaseSection(currentSection, startIndex: 0)
                    }

                    if !self.model.earlierSections.isEmpty {
                        Divider()
                            .padding(.top, AppDesign.Spacing.rowMargin)
                            .padding(.horizontal, AppDesign.Spacing.edge)
                            .rowEntrance(isShown: self.hasAppeared, index: self.currentEntryCount)

                        Text("whatsNew_earlierUpdates"~)
                            .font(.hero)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, AppDesign.Spacing.rowMargin)
                            .padding(.horizontal, AppDesign.Spacing.edge)
                            .accessibilityAddTraits(.isHeader)
                            .rowEntrance(isShown: self.hasAppeared, index: self.currentEntryCount)

                        ForEach(Array(self.model.earlierSections.enumerated()), id: \.element.id) { offset, section in
                            self.releaseSection(section, startIndex: self.currentEntryCount + 1 + offset)
                        }
                    }
                }
                .padding(.bottom, AppDesign.Spacing.edge)
            }
            .onScrollProgress(distance: self.heroCollapseDistance, progress: self.$heroCollapse)
            .modifier(BottomActionBar(bar: self.continueButton))
            .background(Color.surfaceScreen)
            .navigationTitle("whatsNew_title"~)
            .modifier(AppNameSubtitle())
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        self.model.markAsSeen()
                        self.dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(TestIdentifier.cancelButton.rawValue)
                }
            }
            .onAppear {
                self.hasAppeared = true
            }
        }
    }


    //MARK: - Private -
    private var currentEntryCount: Int {
        return self.model.currentSection?.entries.count ?? 0
    }

    private var continueButton: some View {
        Button {
            self.model.markAsSeen()
            self.dismiss()
        } label: {
            Text("whatsNew_continue"~)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(FilledButton())
        .accessibilityIdentifier(TestIdentifier.callToActionButton.rawValue)
        .padding(.horizontal, AppDesign.Spacing.edge)
        .padding(.vertical, AppDesign.Spacing.item)
    }

    private func releaseSection(_ section: ViewModel.ReleaseSection, startIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: AppDesign.Spacing.item) {
            Text(section.title)
                .font(.small.weight(.semibold))
                .foregroundStyle(Color.textSecondary)
                .textCase(.uppercase)
                .padding(.horizontal, AppDesign.Spacing.edge)
                .accessibilityAddTraits(.isHeader)
                .rowEntrance(isShown: self.hasAppeared, index: startIndex)

            self.entryList(section.entries, startIndex: startIndex)
        }
        .padding(.top, AppDesign.Spacing.rowMargin)
    }

    private func entryList(_ entries: [WhatsNewEntry], startIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: AppDesign.Spacing.rowMargin) {
            ForEach(Array(entries.enumerated()), id: \.element) { offset, entry in
                self.entryRow(entry, index: startIndex + offset)
            }
        }
        .padding(.horizontal, AppDesign.Spacing.edge)
    }

    private func entryRow(_ entry: WhatsNewEntry, index: Int) -> some View {
        let titleCapHeight = self.titleCapHeight
        return AdaptiveRow(compactAlignment: .firstTextBaseline, compactSpacing: AppDesign.Spacing.edge) {
            Image(systemName: entry.imageName)
                .resizable()
                .scaledToFit()
                .foregroundStyle(entry.color)
                .frame(maxWidth: self.iconSize * entry.iconScale, maxHeight: self.iconSize * entry.iconScale)
                .bounceOnAppear(isShown: self.hasAppeared, delay: RowMotion.delay(for: index) + RowMotion.iconBounceLag, bouncesOnTap: true)
                .accessibilityHidden(true)
                .frame(width: self.iconSize)
                .alignmentGuide(.firstTextBaseline) { dimensions in
                    dimensions[.top] + titleCapHeight
                }
        } content: {
            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
                    Text(entry.title)
                        .font(.strong)
                        .foregroundStyle(Color.text)

                    self.descriptionText(entry.description)
                        .font(.detail)
                        .foregroundStyle(Color.text)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)

                if let actionTitle = entry.actionTitle, self.model.onActionableEntryTapped != nil {
                    Button {
                        self.model.markAsSeen()
                        self.model.onActionableEntryTapped?(entry)
                        self.dismiss()
                    } label: {
                        Text(actionTitle)
                            .font(.detail.weight(.medium))
                            .multilineTextAlignment(.leading)
                    }
                    .buttonStyle(.borderless)
                    .padding(.top, AppDesign.Spacing.tight)
                }
            }
        }
        .rowEntrance(isShown: self.hasAppeared, index: index)
        .scrollFocus()
    }

    private func descriptionText(_ description: String) -> Text {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        let result: Text
        if let attributed = try? AttributedString(markdown: description, options: options) {
            result = Text(attributed)
        } else {
            result = Text(description)
        }
        return result
    }
}


//MARK: - Motion -
private enum RowMotion {
    static let rise: CGFloat = 28
    static let blur: CGFloat = 6
    static let animation = Animation.spring(response: 0.6, dampingFraction: 0.82)
    static let iconBounceLag: Double = 0.2

    static func delay(for index: Int) -> Double {
        return Stagger.delay(for: index, step: 0.08, base: 0.35, limit: 6)
    }
}

private extension View {
    func rowEntrance(isShown: Bool, index: Int) -> some View {
        return self.entrance(isShown: isShown, delay: RowMotion.delay(for: index), rise: RowMotion.rise, blur: RowMotion.blur, animation: RowMotion.animation)
    }
}


//MARK: - Layout -
private struct AppNameSubtitle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .navigationSubtitle(Text(UntranslatedText.appName))
        } else {
            content
        }
    }
}

private struct BottomActionBar<Bar: View>: ViewModifier {
    let bar: Bar

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .safeAreaBar(edge: .bottom) {
                    self.bar
                }
        } else {
            content
                .safeAreaInset(edge: .bottom) {
                    self.bar
                        .background(Color.surfaceScreen.ignoresSafeArea())
                }
        }
    }
}


//MARK: - ViewModel -
extension WhatsNewView {

    @Observable
    final class ViewModel: BaseViewModel {
        struct ReleaseSection: Identifiable {
            let release: String
            let title: String
            let entries: [WhatsNewEntry]

            var id: String {
                return self.release
            }
        }

        let orbitEntries: [WhatsNewEntry]
        let currentSection: ReleaseSection?
        let earlierSections: [ReleaseSection]
        let heroAnimationSize: UserInterfaceSizeClass
        let onActionableEntryTapped: ((WhatsNewEntry) -> Void)?

        init(appManager: AppManagerProtocol = AppManager.shared, heroAnimationSize: UserInterfaceSizeClass = .regular, onActionableEntryTapped: ((WhatsNewEntry) -> Void)? = nil) {
            let entries = WhatsNewEntry.allCases.sorted { $0.order < $1.order }
            let sections = ViewModel.releaseSections(for: entries)
            self.orbitEntries = ViewModel.orbitEntries(from: entries)
            self.currentSection = sections.first
            self.earlierSections = Array(sections.dropFirst())
            self.heroAnimationSize = heroAnimationSize
            self.onActionableEntryTapped = onActionableEntryTapped
            super.init(appManager: appManager)
        }

        func markAsSeen() {
            var defaultsManager = self.appManager.defaultsManager
            let lastSeenVersion = defaultsManager.lastSeenWhatsNewVersion
            guard lastSeenVersion < currentWhatsNewVersion else { return }
            defaultsManager.lastSeenWhatsNewVersion = currentWhatsNewVersion
            Log.debug("What's New seen, version: \(lastSeenVersion) → \(currentWhatsNewVersion)")
        }


        //MARK: - Private -
        private static func orbitEntries(from entries: [WhatsNewEntry]) -> [WhatsNewEntry] {
            let orbitEntries = entries.filter(\.isInOrbit)
            let currentEntries = orbitEntries.filter(\.isCurrent).shuffled()
            let earlierEntries = orbitEntries.filter { !$0.isCurrent }.shuffled()
            let startsWithCurrent = Bool.random()
            var leading = startsWithCurrent ? currentEntries : earlierEntries
            var trailing = startsWithCurrent ? earlierEntries : currentEntries
            var result: [WhatsNewEntry] = []
            while !leading.isEmpty || !trailing.isEmpty {
                if !leading.isEmpty {
                    result.append(leading.removeFirst())
                }
                if !trailing.isEmpty {
                    result.append(trailing.removeFirst())
                }
            }
            return result
        }

        private static func releaseSections(for entries: [WhatsNewEntry]) -> [ReleaseSection] {
            var releases: [String] = []
            for entry in entries where !releases.contains(entry.release) {
                releases.append(entry.release)
            }

            var sections: [ReleaseSection] = []
            for release in releases {
                let title = String.localizedStringWithFormat("whatsNew_version"~, release)
                let releaseEntries = entries.filter { $0.release == release }
                sections.append(ReleaseSection(release: release, title: title, entries: releaseEntries))
            }
            return sections
        }
    }
}


//MARK: - Preview -
#Preview {
    WhatsNewView(model: WhatsNewView.ViewModel(appManager: AppManager.previews, onActionableEntryTapped: { _ in }))
}
