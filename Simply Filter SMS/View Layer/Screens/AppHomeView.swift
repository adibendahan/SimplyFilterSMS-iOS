//
//  AppHomeView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 31/01/2022.
//

import SwiftUI
import StoreKit
import UniformTypeIdentifiers
import CoreSpotlight

//MARK: - View -
struct AppHomeView: View {
    
    @Environment(\.isPreview)
    var isPreview
    
    @Environment(\.colorScheme)
    var colorScheme: ColorScheme
    
    @Environment(\.horizontalSizeClass)
    private var horizontalSizeClass

    @Environment(\.verticalSizeClass)
    private var verticalSizeClass

    @Environment(\.requestReview)
    private var requestReview

    @State private var model: ViewModel

    @AppDesign.Scaled(.featureMark) private var shieldIconSize: CGFloat
    @AppDesign.Scaled(.statusLineGap) private var statusLineGap: CGFloat
    @AppDesign.Scaled(.secondLineSqueeze) private var secondLineSqueeze: CGFloat
    private let shieldRowLeadingInset: CGFloat = 12
    private let shieldRowVerticalPadding: CGFloat = 12

    @State private var dynamicEmojis: [String: String] = [:]
    @State private var selectedScreen: Screen? = nil
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var userColumnVisibility: NavigationSplitViewVisibility = .all

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: self.$columnVisibility) {
            List(selection: $selectedScreen) {
                
                //MARK: Automatic Filtering
                Section {
                    let screen: Screen = .filterLists
                    
                    AdaptiveRow {
                        AIFilteringShieldIcon(isGlinting: self.model.hasActiveFilterLists && !self.model.isAllUnknownFilteringOn)
                        .font(.system(size: shieldIconSize))
                        .frame(width: shieldIconSize + AppDesign.Spacing.tight, alignment: .center)
                        .accessibilityHidden(true)
                    } content: {
                        filterListsTextColumn
                    }
                    .padding(.vertical, self.shieldRowVerticalPadding)
                    .modifier(self.listLink(to: screen))
                        .listRowInsets(EdgeInsets(top: 0, leading: self.shieldRowLeadingInset, bottom: 0, trailing: AppDesign.Spacing.rowMargin))
                        .accessibility(identifier: TestIdentifier.filterListsLink.rawValue)
                        .tint(Color(.tertiaryLabel))
                } header: {
                    Spacer()
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                } // Section
                .disabled(self.model.isAllUnknownFilteringOn)
                
                
                //MARK: Smart Filters
                Section {
                    ForEach(self.model.rules.indices, id: \.self) { index in
                        let rule = model.rules[index].item
                        let isDisabled = self.model.isAllUnknownFilteringOn && rule != .allUnknown

                        smartFilterToggle(index: index, rule: rule, isDisabled: isDisabled)
                        .if(rule.isDestructive) { $0.tint(Color.destructive) }
                        .disabled(isDisabled)
                        .padding(.vertical, -self.secondLineTrim(index: index, rule: rule))
                        .listRowBackground(Color.surfaceRow)
                        .revealHighlight(isRevealed: self.model.revealedSmartFilter == rule)
                        .if(rule.subtitle != nil) {
                            $0.accessibilityHint(String.localizedStringWithFormat("a11y_home_shortSenderHint"~, self.model.shortSenderChoice))
                                .accessibilityAction(named: "a11y_home_shortSenderAction"~) {
                                    let next = self.model.shortSenderChoice >= 6 ? 3 : self.model.shortSenderChoice + 1
                                    self.model.setSelectedChoice(for: rule, choice: next)
                                }
                        }
                    } // ForEach

                } header: {
                    Text("autoFilter_smartFilters"~)
                        .accessibilityAddTraits(.isHeader)
                } // Section
                
                
                //MARK: User Filters
                Section {
                    communityListsRow
                        .modifier(self.listLink(to: .communityLists))
                        .disabled(self.model.isAllUnknownFilteringOn)
                        .accessibilityIdentifier(TestIdentifier.communityListsLink.rawValue)
                        .tint(Color(.tertiaryLabel))

                    ForEach(FilterType.allCases.sorted(by: { $0.sortIndex < $1.sortIndex }), id: \.self) { filterType in
                        userFilterRow(filterType: filterType)
                        .modifier(self.listLink(to: filterType.screen))
                        .disabled(self.model.isAllUnknownFilteringOn && filterType != .allow)
                        .accessibilityIdentifier(filterType.testIdentifier.rawValue)
                        .tint(Color(.tertiaryLabel))
                    }
                } header: {
                    Text("autoFilter_yourFilters"~)
                        .accessibilityAddTraits(.isHeader)
                }
            } // List
            .listSectionSpacing(.compact)
            .background(horizontalSizeClass == .regular ? InstantTouchDisabler(delaysContentTouches: true) : nil)
            .homeSearch(model: self.model.search,
                        title: self.model.title,
                        hasRoom: self.hasRoomForSearch,
                        isCoveredByOpenedScreens: horizontalSizeClass == .compact)
            .listStyle(.insetGrouped)
            .scrollContentBackground(self.isSidebar ? .hidden : .automatic)
            .background {
                if self.isSidebar {
                    SidebarBackground()
                }
            }
            .toolbar {
                if #available(iOS 26.0, *), horizontalSizeClass == .compact {
                    if self.hasRoomForSearch {
                        DefaultToolbarItem(kind: .search, placement: .bottomBar)
                    }
                    ToolbarSpacer(placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        self.addFilterMenu
                    }
                } else {
                    ToolbarItem(placement: .topBarTrailing) {
                        self.addFilterMenu
                    }
                }
                ToolbarItem(placement: .pinnedTrailing) {
                    self.appMenu
                }
            }
            .navigationSplitViewColumnWidth(min: 340, ideal: 380)
            .onChange(of: selectedScreen) { _, newScreen in
                if let screen = newScreen {
                    model.navigationScreen = screen
                } else if horizontalSizeClass == .compact {
                    model.navigationScreen = nil
                }
            }
            .onChange(of: self.model.searchPushRequest) {
                guard let screen = self.model.takeSearchPushRequest() else { return }
                selectedScreen = screen
            }
            .onChange(of: self.model.navigationScreen) { _, navigationScreen in
                if navigationScreen == nil {
                    withAnimation {
                        self.model.refresh()

                        if !isPreview {
                            self.model.presentNextScreen()
                        }
                    }
                }
            }
        } detail: {
            if let screen = selectedScreen ?? model.navigationScreen {
                NavigationStack {
                    screen.build()
                        .navigationBarBackButtonHidden(self.model.search.isHoldingResults)
                }
                .id(self.model.searchDetailID)
            } else {
                Color.listBackgroundColor(for: colorScheme)
                    .ignoresSafeArea()
            }
        } // NavigationSplitView
        .modifier(OverlayWindowModifier(model: self.model.overlayWindow))
        .onChange(of: self.model.didRequestReview) {
            self.requestReview()
        }
        .persistentStoreReload(self.model)
        .sheet(item: $model.sheetScreen) {
            self.model.refresh()
            let pending = self.model.pendingScreenAfterDismiss
            let isPushPending = pending?.opensFromHomeList == true
            if isPushPending {
                Log.debug("push pending → next screen deferred, screen: \(pending)")
            }
            if !self.model.completeInterruptedSheet(), !isPreview, !isPushPending {
                self.model.presentNextScreen()
            }
            if let pending {
                Task {
                    try? await Task.sleep(for: kNextScreenDelay)
                    guard self.model.pendingScreenAfterDismiss == pending else { return }
                    self.model.pendingScreenAfterDismiss = nil
                    if pending.opensFromHomeList {
                        selectedScreen = pending
                    } else {
                        self.model.requestSheet(pending)
                    }
                }
            }
        } content: { sheetScreen in
            if sheetScreen == .whatsNew {
                WhatsNewView(model: WhatsNewView.ViewModel(heroAnimationSize: self.whatsNewHeroAnimationSize, onActionableEntryTapped: { entry in
                    switch entry {
                    case .tipJar:
                        self.model.pendingScreenAfterDismiss = .tipJar
                    case .communityLists:
                        self.model.pendingScreenAfterDismiss = .communityLists
                    case .blockedLanguages:
                        self.model.pendingScreenAfterDismiss = FilterType.denyLanguage.screen
                    default:
                        break
                    }
                }))
            } else if sheetScreen == .help {
                HelpView(model: HelpView.ViewModel(onRequestScreen: { screen in
                    self.model.pendingScreenAfterDismiss = screen
                }))
            } else if sheetScreen == .chooseAccentColor {
                ChooseAccentColorView(model: ChooseAccentColorView.ViewModel(onAccentChanged: { color in
                    self.model.customAccent = color
                }))
            } else {
                sheetScreen.build()
            }
        }
        .alert("importFilters_title"~, isPresented: self.$model.showNothingToImportAlert) {
            Button("general_close"~, role: .cancel) { }
        } message: {
            Text("importFilters_nothingToAdd"~)
        }
        .alert("inactivityNotification_title"~, isPresented: self.$model.showInactivityNotificationAlert) {
            Button("inactivityNotification_continue"~) {
                self.model.allowInactivityNotification()
            }
            Button(self.model.inactivityNotificationDismissTitle, role: .cancel) {
                self.model.declineInactivityNotification()
            }
        } message: {
            Text("inactivityNotification_message"~)
        }
        .background {
            Color.clear
                .frame(width: 0, height: 0)
                .fileImporter(isPresented: self.$model.isImportingFile,
                              allowedContentTypes: [.sfsFilters],
                              allowsMultipleSelection: false) { result in
                    self.model.handlePickedFiles(result)
                }
                .id(self.model.fileImporterID)
        }
        .onOpenURL { url in
            self.model.handleDeepLink(url: url)
        }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String
            self.model.openSpotlightItem(identifier)
        }
        .optionalTint(model.customAccent)
        .onAppear {
            self.model.startIfNeeded()
            self.prepareSidebarLayout()
        }
        .onChange(of: self.horizontalSizeClass) {
            self.prepareSidebarLayout()
        }
        .onChange(of: self.columnVisibility) {
            self.rememberUserColumnVisibility()
        }
    }

    private func prepareSidebarLayout() {
        guard self.horizontalSizeClass == .regular else { return }
        self.model.restoreSidebarScreen()
        Task {
            self.columnVisibility = self.userColumnVisibility
        }
    }

    private func rememberUserColumnVisibility() {
        guard self.horizontalSizeClass == .regular else { return }
        Log.debug("sidebar changed, open: \(self.columnVisibility != .detailOnly)")
        self.userColumnVisibility = self.columnVisibility
    }

    private var filterListsTextColumn: some View {
        VStack(alignment: .leading, spacing: self.statusLineGap) {
            Text("autoFilter_title"~)
                .font(.hero)
                .fontDesign(.rounded)
                .fixedSize(horizontal: false, vertical: true)

            StatusLine(isOn: self.model.hasActiveFilterLists, text: self.model.subtitle)
        }
    }

    
    @ViewBuilder
    private func smartFilterToggle(index: Int, rule: SmartFilterType, isDisabled: Bool) -> some View {
        let isOn = Binding(get: { self.model.rules[index].state },
                           set: { self.model.setRule(at: index, isOn: $0) })
        AdaptiveToggle(isOn: isOn) {
            smartFilterLabel(index: index, rule: rule, isDisabled: isDisabled)
        }
        .accessibilityIdentifier(rule.testIdentifier.rawValue)
    }

    @ViewBuilder
    private func smartFilterLabel(index: Int, rule: SmartFilterType, isDisabled: Bool) -> some View {
        HStack(alignment: .center, spacing: AppDesign.Spacing.item) {
            smartFilterIcon(index: index, rule: rule, isDisabled: isDisabled)

            smartFilterTextColumn(index: index, rule: rule, isDisabled: isDisabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func smartFilterIcon(index: Int, rule: SmartFilterType, isDisabled: Bool) -> some View {
        if rule.isTextIcon {
            let ruleKey: String = rule.title
            let baseEmoji = rule.icon
            let currentEmoji = dynamicEmojis[ruleKey] ?? baseEmoji
            Button {
                dynamicEmojis[ruleKey] = EmojiGenerator.randomEmoji()
            } label: {
                Text(currentEmoji)
                    .opacity(isDisabled ? AppDesign.Opacity.dim : 1)
                    .font(.plain)
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .adaptiveIconColumn()
        } else {
            Image(systemName: rule.icon)
                .foregroundStyle(rule.iconColor.opacity(isDisabled ? AppDesign.Opacity.dim : 1))
                .font(.plain.weight(rule.iconWeight))
                .bounceOnAppear(isShown: self.model.revealedSmartFilter == rule, delay: SearchMotion.revealBounceDelay, bouncesOnTap: true)
                .adaptiveIconColumn()
        }
    }

    @ViewBuilder
    private func smartFilterTextColumn(index: Int, rule: SmartFilterType, isDisabled: Bool) -> some View {
        VStack(alignment: .leading, spacing: AppDesign.Spacing.tight) {
            let color = rule.isDestructive && model.rules[index].state ? Color.textError : .text
            Text(rule.title)
                .foregroundStyle(color.opacity(isDisabled ? AppDesign.Opacity.dim : 1))
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle = rule.subtitle,
               let action = rule.action,
               let actionTitle = rule.actionTitle {
                smartFilterShortSenderControls(
                    subtitle: String.localizedStringWithFormat(subtitle, self.model.shortSenderChoice),
                    action: action,
                    actionTitle: actionTitle,
                    rule: rule)
            } else if rule == .countryAllowlist && model.rules[index].state {
                countryAllowlistControls
            }
        }
    }

    private func hasSecondLine(index: Int, rule: SmartFilterType) -> Bool {
        let hasSubtitle = rule.subtitle != nil
        let showsCountries = rule == .countryAllowlist && self.model.rules[index].state
        return hasSubtitle || showsCountries
    }

    private func secondLineTrim(index: Int, rule: SmartFilterType) -> CGFloat {
        let result: CGFloat
        if self.hasSecondLine(index: index, rule: rule) {
            result = self.secondLineSqueeze
        } else {
            result = 0
        }
        return result
    }

    private var hasRoomForSearch: Bool {
        return self.verticalSizeClass != .compact
    }

    private var isSidebar: Bool {
        return self.horizontalSizeClass == .regular
    }

    private func listLink(to screen: Screen) -> ListLinkModifier {
        return ListLinkModifier(screen: screen, isOpenInSidebar: self.isSidebar && self.model.navigationScreen == screen)
    }

    private var whatsNewHeroAnimationSize: UserInterfaceSizeClass {
        let result: UserInterfaceSizeClass
        if self.horizontalSizeClass == .regular && self.verticalSizeClass == .regular {
            result = .compact
        } else {
            result = .regular
        }
        return result
    }

    @ViewBuilder
    private func smartFilterShortSenderControls(subtitle: String, action: String, actionTitle: String, rule: SmartFilterType) -> some View {
        AdaptiveFlowRow {
            Text(subtitle)
                .font(.tiny)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Menu {
                Text(actionTitle)
                Divider()
                ForEach(3...6, id: \.self) { choice in
                    Button {
                        self.model.setSelectedChoice(for: rule, choice: choice)
                    } label: {
                        Text(choice, format: .number)
                    }
                }
        } label: {
            Text(action)
                .font(.tiny)
        }
        .buttonStyle(AccessibleTextButtonStyle())
    }
    }

    @ViewBuilder
    private var countryAllowlistControls: some View {
        AdaptiveFlowRow {
            Text(self.model.selectedCountriesSummary)
                .font(.tiny)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                self.model.requestSheet(.countryList)
            } label: {
                Text("autoFilter_shortSender_change"~)
                    .font(.tiny)
            }
            .buttonStyle(AccessibleTextButtonStyle())
            .accessibilityIdentifier(TestIdentifier.countryAllowlistButton.rawValue)
        }
    }

    @ViewBuilder
    private var communityListsRow: some View {
        let activeCount = String.localizedStringWithFormat("communityLists_active_count"~, self.model.activeCommunityListsCount)

        AdaptiveRow {
            Image(systemName: "person.2.fill")
                .foregroundStyle(Color.indigo)
                .adaptiveIconColumn()
        } content: {
            Text("communityLists_title"~)
                .fixedSize(horizontal: false, vertical: true)
        } trailing: {
            Text(activeCount)
                .textCase(.uppercase)
                .foregroundStyle(Color.textSecondary)
                .font(.tiny)
                .limitedDynamicTypeSize()
        }
    }

    @ViewBuilder
    private func userFilterRow(filterType: FilterType) -> some View {
        AdaptiveRow {
            Image(systemName: filterType.iconName)
                .foregroundStyle(filterType.iconColor)
                .adaptiveIconColumn()
                .accessibilityHidden(true)
        } content: {
            Text(filterType.name)
                .fixedSize(horizontal: false, vertical: true)
        } trailing: {
            Text(self.model.activeCountText(for: filterType))
                .textCase(.uppercase)
                .foregroundStyle(Color.textSecondary)
                .font(.tiny)
                .limitedDynamicTypeSize()
        }
    }

    private var addFilterMenu: some View {
        Menu {
            Button {
                self.model.requestSheet(.addAllowFilter)
            } label: {
                Label("addFilter_addFilter_allow"~, systemImage: FilterType.allow.iconName)
            }

            Button {
                self.model.requestSheet(.addDenyFilter)
            } label: {
                Label("addFilter_addFilter_deny"~, systemImage: FilterType.deny.iconName)
            }

            Button {
                self.selectedScreen = FilterType.denyLanguage.screen
            } label: {
                Label("addFilter_addLanguage"~, systemImage: "globe")
            }

            Divider()

            Button {
                self.model.requestSheet(.stayReachable)
            } label: {
                Label("stayReachable_title"~, systemImage: "person.badge.shield.checkmark")
            }
        } label: {
            Label("menu_addFilter"~, systemImage: "plus")
        }
        .menuOrder(.fixed)
        .accessibilityIdentifier(TestIdentifier.addFilterMenuButton.rawValue)
        .tint(.primary)
    }

    private var appMenu: some View {
        Menu {

            #if DEBUG
            Menu {
                Button {
                    self.model.loadDebugData()
                } label: {
                    Label("filterList_menu_debug"~, systemImage: "chevron.left.forwardslash.chevron.right")
                }
                .accessibilityIdentifier(TestIdentifier.loadDebugDataMenuButton.rawValue)

                Button {
                    self.model.fireInactivityReminder()
                } label: {
                    Label("Reminder in 30s", systemImage: "bell.badge")
                }

                Button {
                    self.model.refreshFilterListsSoon()
                } label: {
                    Label("AI Refresh in 1m", systemImage: "arrow.clockwise")
                }

                Button {
                    self.model.copyTestListURL()
                } label: {
                    Label("Copy Test List URL", systemImage: "doc.on.clipboard")
                }

                Menu {
                    ForEach(Array(ToastView.Toast.debugSamples.enumerated()), id: \.offset) { _, toast in
                        Button {
                            self.model.showDebugToast(toast)
                        } label: {
                            Label(toast.title, systemImage: toast.icon)
                        }
                    }
                } label: {
                    Label("Show Toast", systemImage: "rectangle.topthird.inset.filled")
                }

                Button(role: .destructive) {
                    self.model.reset()
                } label: {
                    Label("Reset", systemImage: "trash")
                }
            } label: {
                Label("Debug Tools", systemImage: "hammer")
            }
            .accessibilityIdentifier(TestIdentifier.debugToolsButton.rawValue)
            #endif // DEBUG

            Menu {
                Button {
                    self.model.requestSheet(.filterTester)
                } label: {
                    Label("testFilters_title"~, systemImage: "arrow.up.message")
                }
                .accessibilityIdentifier(TestIdentifier.testYourFiltersMenuButton.rawValue)

                Button {
                    self.model.requestSheet(.reportMessage)
                } label: {
                    Label("reportMessage_title"~, systemImage: "exclamationmark.bubble")
                }

                Button {
                    self.model.requestSheet(.enableReportingExtension)
                } label: {
                    Label("autoFilter_improveAIFiltering"~, systemImage: "wand.and.stars")
                }

                Divider()

                Button {
                    self.model.exportFilters()
                } label: {
                    Label("menu_exportFilters"~, systemImage: "square.and.arrow.up")
                }
                .disabled(self.model.filters.isEmpty)
                .accessibilityIdentifier(TestIdentifier.exportFiltersMenuButton.rawValue)

                Button {
                    self.model.beginFileImport()
                } label: {
                    Label("menu_importFilters"~, systemImage: "square.and.arrow.down")
                }
                .accessibilityIdentifier(TestIdentifier.importFiltersMenuButton.rawValue)
            } label: {
                Label("menu_filterTools"~, systemImage: "wrench.and.screwdriver")
            }
            .accessibilityIdentifier(TestIdentifier.filterToolsMenuButton.rawValue)

            Divider()

            Button {
                self.model.requestSheet(.help)
            } label: {
                Label("menu_help"~, systemImage: "questionmark.circle")
            }

            if !WhatsNewEntry.allCases.isEmpty {
                Button {
                    self.model.requestSheet(.whatsNew)
                } label: {
                    Label("whatsNew_menuItem"~, systemImage: "sparkles")
                }
            }

            Button {
                self.model.requestSheet(.about)
            } label: {
                Label("filterList_menu_about"~, systemImage: "info.circle")
            }

            Divider()

            Button {
                self.model.requestSheet(.chooseAccentColor)
            } label: {
                Label("accentColor_menuItem"~, systemImage: "paintpalette")
            }

            Divider()

            Button {
                self.model.requestSheet(.tipJar)
            } label: {
                Label("tipJar_menuItem"~, systemImage: "heart.fill")
            }

        } label: {
            Label("a11y_home_menuButton"~, systemImage: "ellipsis")
        }
        .tint(.primary)
        .accessibilityIdentifier(TestIdentifier.appMenuButton.rawValue)
    }
}


//MARK: - Sidebar Background -
private struct SidebarBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    private let shadeOpacity: Double = 0.025

    var body: some View {
        let openScreenTraits = UITraitCollection { traits in
            traits.userInterfaceStyle = UIUserInterfaceStyle(self.colorScheme)
            traits.accessibilityContrast = UIAccessibilityContrast(self.contrast)
            traits.userInterfaceLevel = .base
        }
        let openScreenColor = UIColor(Color.surfaceScreen).resolvedColor(with: openScreenTraits)
        Color(openScreenColor)
            .overlay(Color.text.opacity(self.shadeOpacity))
            .ignoresSafeArea()
    }
}


//MARK: - List Link -
private struct ListLinkModifier: ViewModifier {
    let screen: Screen
    let isOpenInSidebar: Bool

    func body(content: Content) -> some View {
        NavigationLink(value: self.screen) {
            content
                .foregroundStyle(self.labelStyle)
                .background(ListCellHighlight(isOpen: self.isOpenInSidebar))
        }
        .accessibilityAddTraits(self.isOpenInSidebar ? .isSelected : [])
        .listRowSeparator(self.isOpenInSidebar ? .hidden : .automatic)
    }

    private var labelStyle: AnyShapeStyle {
        return self.isOpenInSidebar ? AnyShapeStyle(Color.text) : AnyShapeStyle(.foreground)
    }
}


//MARK: - Motion -
private enum SearchMotion {
    static let revealBounceDelay: Double = 0.3
}


//MARK: - ViewModel -
extension AppHomeView {
    
    @Observable
    class ViewModel: BaseViewModel, PersistentStoreReloadRefreshing {
        private(set) var filters: [Filter]
        private(set) var title: String
        private(set) var hasActiveFilterLists: Bool
        private(set) var activeCommunityListsCount: Int
        private(set) var isAllUnknownFilteringOn: Bool
        private(set) var shortSenderChoice: Int
        private(set) var subtitle: String
        private(set) var selectedCountriesSummary: String
        private(set) var didRequestReview = false
        var rules: [StatefulItem<SmartFilterType>]
        let overlayWindow: OverlayWindowModifier.ViewModel
        var navigationScreen: Screen? = nil {
            didSet {
                if oldValue != self.navigationScreen {
                    Log.debug("navigation changed, screen: \(oldValue) → \(self.navigationScreen)")
                }
                if oldValue != nil,
                   self.navigationScreen == nil {
                    self.search.releaseHeldResults()
                    if !self.tryRequestReview() {
                        self.tryShowInactivityNotification()
                    }
                }
            }
        }
        var sheetScreen: Screen? = nil {
            didSet {
                if self.sheetScreen == nil, let dismissed = oldValue {
                    self.completeDismissedSheet(dismissed)
                    self.appManager.flowManager.showWaitingToast()
                }
            }
        }
        @ObservationIgnored var pendingScreenAfterDismiss: Screen? {
            didSet {
                guard oldValue != self.pendingScreenAfterDismiss else { return }
                Log.debug("screen after dismiss, screen: \(oldValue) → \(self.pendingScreenAfterDismiss)")
            }
        }
        var showNothingToImportAlert = false {
            didSet {
                if oldValue && !self.showNothingToImportAlert {
                    self.appManager.flowManager.showWaitingToast()
                }
            }
        }
        var showInactivityNotificationAlert = false {
            didSet {
                if oldValue && !self.showInactivityNotificationAlert {
                    self.appManager.flowManager.showWaitingToast()
                }
            }
        }
        var isImportingFile = false
        var fileImporterID = UUID()
        var customAccent: Color? = nil
        var searchPushRequest: Screen? = nil
        private(set) var searchDetailID = UUID()
        private(set) var revealedSmartFilter: SmartFilterType?
        @ObservationIgnored lazy var search = HomeSearchModifier.ViewModel(appManager: self.appManager,
                                                                           onOpen: { [weak self] result in
                                                                               self?.openSearchResult(result)
                                                                           })

        override init(appManager: AppManagerProtocol = AppManager.shared) {
            let hasActiveFilterLists = appManager.filterListManager.hasActiveFilterLists

            self.title = "filterList_filters"~
            self.subtitle = hasActiveFilterLists ? appManager.filterListManager.activeFilterListsTitle ?? "" : ""
            self.hasActiveFilterLists = hasActiveFilterLists
            self.activeCommunityListsCount = appManager.filterListManager.activeCommunityListsCount
            self.isAllUnknownFilteringOn = appManager.smartFilterManager.isSmartFilterActive(for: .allUnknown)
            self.shortSenderChoice = appManager.smartFilterManager.selectedChoice(for: .shortSender)
            self.filters = appManager.persistenceManager.fetchFilterRecords()
            self.rules = []
            self.overlayWindow = OverlayWindowModifier.ViewModel(appManager: appManager)
            self.selectedCountriesSummary = Self.makeCountrySummary(appManager: appManager)
            super.init(appManager: appManager)
            self.customAccent = Color(accentRGB: self.defaultsManager.accentColorRGB)
            self.lastUIFingerprint = appManager.persistenceManager.fingerprint
            self.rules = self.makeRules()
        }

        override func start() {
            self.appManager.flowManager.setHomeIdleCheck { [weak self] in
                return self?.isHomeIdle ?? false
            }
            self.appManager.flowManager.setScreenPresenter { [weak self] in
                self?.presentNextScreen()
            }
            self.runLaunchFlowIfNeeded()
            self.appManager.searchManager.indexSpotlightItems()
        }

        func restoreSidebarScreen() {
            guard self.navigationScreen == nil else { return }
            let lastTag = self.defaultsManager.lastSidebarScreen
            let lastScreen = Screen.allCases.first { $0.opensFromHomeList && $0.tag == lastTag }
            let screen: Screen
            if self.isAllUnknownFilteringOn {
                screen = .allowFilters
            } else {
                screen = lastScreen ?? .filterLists
            }
            Log.debug("empty detail pane, last screen: \(lastScreen), allUnknown: \(self.isAllUnknownFilteringOn) → \(screen)")
            self.navigationScreen = screen
        }

        func setRule(at index: Int, isOn: Bool) {
            var rule = self.rules[index]
            rule.state = isOn
            self.rules[index] = rule
        }
        
        func refresh() {
            let hasActiveFilterLists = self.appManager.filterListManager.hasActiveFilterLists

            self.title = "filterList_filters"~
            self.subtitle = hasActiveFilterLists ? self.appManager.filterListManager.activeFilterListsTitle ?? "" : ""
            self.hasActiveFilterLists = hasActiveFilterLists
            self.activeCommunityListsCount = self.appManager.filterListManager.activeCommunityListsCount
            self.isAllUnknownFilteringOn = self.appManager.smartFilterManager.isSmartFilterActive(for: .allUnknown)
            self.shortSenderChoice = self.appManager.smartFilterManager.selectedChoice(for: .shortSender)
            self.filters = self.appManager.persistenceManager.fetchFilterRecords()
            self.selectedCountriesSummary = Self.makeCountrySummary(appManager: self.appManager)
            self.rules = self.makeRules()
            self.lastUIFingerprint = self.appManager.persistenceManager.fingerprint
            if self.sheetScreen != .chooseAccentColor {
                self.customAccent = Color(accentRGB: self.defaultsManager.accentColorRGB)
            }
            self.appManager.flowManager.showWaitingToast()
        }
        
        func setSelectedChoice(for rule: SmartFilterType, choice: Int) {
            self.appManager.smartFilterManager.setSelectedChoice(for: rule, choice: choice)
            self.refresh()
        }
        
        func activeCount(for filterType: FilterType) -> Int {
            return self.filters.filter({ $0.filterType == filterType }).count
        }

        var blockedLanguagesCount: Int {
            return Set(self.filters.compactMap(\.blockedLanguage)).count
        }

        func activeCountText(for filterType: FilterType) -> String {
            switch filterType {
            case .allow, .deny:
                return String.localizedStringWithFormat("general_active_count"~, self.activeCount(for: filterType))
            case .denyLanguage:
                return String.localizedStringWithFormat("blockedLanguages_active_count"~, self.blockedLanguagesCount)
            }
        }

        func takeSearchPushRequest() -> Screen? {
            guard let screen = self.searchPushRequest else { return nil }
            self.searchPushRequest = nil
            self.searchDetailID = UUID()
            return screen
        }

        func handleDeepLink(url: URL) {
            Log.debug("url opened, url: \(url)")
            if self.appManager.filterTransferManager.isExportFile(url) {
                self.importFromFileURL(url)
                return
            }

            guard url.scheme == "simplyfiltersms",
                  let host = url.host,
                  let screen = Screen.fromDeepLink(host: host) else {
                Log.debug("url not recognized, scheme: \(url.scheme), host: \(url.host) → ignored")
                return
            }
            if self.appManager.flowManager.recordLaunch(screen) {
                self.presentLaunch()
            }
        }

        func exportFilters() {
            _ = self.appManager.filterTransferManager.queueExport()
            self.requestSheet(.filterExport)
        }

        func beginFileImport() {
            Log.debug("file picker opened")
            self.isImportingFile = false
            Task {
                self.isImportingFile = true
            }
        }

        func handlePickedFiles(_ result: Result<[URL], Error>) {
            self.isImportingFile = false
            self.fileImporterID = UUID()

            switch result {
            case .failure(let error):
                let nsError = error as NSError
                if nsError.domain == NSCocoaErrorDomain && nsError.code == NSUserCancelledError {
                    Log.debug("file picker cancelled")
                    return
                }
                Log.error("file picker failed", error: error)
                self.appManager.flowManager.requestToast(.filterImportFailed)

            case .success(let urls):
                guard let url = urls.first else {
                    Log.error("file picker returned no file")
                    self.appManager.flowManager.requestToast(.filterImportFailed)
                    return
                }
                Log.debug("file picked, file: \(url.lastPathComponent)")
                self.importFromFileURL(url)
            }
        }

        func requestSheet(_ screen: Screen) {
            self.appManager.flowManager.requestScreen(screen)
        }

        func openSpotlightItem(_ identifier: String?) {
            guard let identifier, let result = self.appManager.searchManager.spotlightResult(for: identifier) else {
                Log.debug("spotlight item not recognized, id: \(identifier) → ignored")
                return
            }
            Log.debug("spotlight item opened, id: \(identifier)")
            switch result {
            case .list(let list):
                self.searchPushRequest = list.screen
            case .action(let action):
                self.perform(action)
            default:
                break
            }
        }

        func openSearchResult(_ result: SearchResult) {
            let searchManager = self.appManager.searchManager
            switch result {
            case .list(let list):
                self.searchPushRequest = list.screen
            case .aiLanguage(let language):
                searchManager.setPendingFocus(.aiLanguage(language))
                self.searchPushRequest = .filterLists
            case .smartFilter(let rule):
                self.revealSmartFilter(rule)
            case .communityList(let communityList):
                searchManager.setPendingFocus(.communityList(communityList.id))
                self.searchPushRequest = .communityLists
            case .filter(let filter):
                if let uuid = filter.uuid {
                    searchManager.setPendingFocus(.filter(uuid))
                }
                self.searchPushRequest = filter.filterType.screen
            case .help(let faq):
                searchManager.setPendingFocus(.help(faq))
                self.requestSheet(.help)
            case .action(let action):
                self.perform(action)
            }
        }

        private func revealSmartFilter(_ rule: SmartFilterType) {
            Log.debug("search focus revealed, smart filter: \(rule)")
            self.revealedSmartFilter = rule
            Task { [weak self] in
                try? await Task.sleep(for: kSearchRevealDuration)
                guard let self, self.revealedSmartFilter == rule else { return }
                self.revealedSmartFilter = nil
            }
        }

        private func perform(_ action: SearchAction) {
            switch action {
            case .exportFilters:
                self.exportFilters()
            case .importFilters:
                self.beginFileImport()
            default:
                guard let screen = action.screen else { return }
                self.requestSheet(screen)
            }
        }

        private func importFromFileURL(_ url: URL) {
            Log.debug("importing, file: \(url.lastPathComponent)")
            do {
                let data = try self.appManager.filterTransferManager.readFile(at: url)
                _ = try self.appManager.filterTransferManager.queueImport(data: data)
                if self.appManager.flowManager.recordLaunch(.filterImport) {
                    self.presentLaunch(preservingImportSession: true)
                }
            } catch {
                Log.error("import failed, file: \(url.lastPathComponent)", error: error)
                self.appManager.flowManager.requestToast(.filterImportFailed)
            }
        }

        private func completeDismissedSheet(_ screen: Screen) {
            self.appManager.flowManager.completeScreen(screen)

            if screen == .whatsNew && !self.isReplacingSheetForLaunch {
                self.markWhatsNewSeen()
            }

            if screen == .filterImport, !self.isReplacingSheetForLaunch {
                if let result = self.appManager.filterTransferManager.clearPendingImport() {
                    self.appManager.flowManager.requestToast(.filtersImported(added: result.added, skipped: result.skippedCount))
                }
            }

            if screen == .filterExport {
                self.appManager.filterTransferManager.clearPendingExport()
            }

            if screen == .chooseAccentColor {
                self.customAccent = Color(accentRGB: self.defaultsManager.accentColorRGB)
            }
        }

        func presentNextScreen() {
            guard !self.isReplacingSheetForLaunch else {
                Log.debug("sheet being replaced for launch → skipped")
                return
            }
            guard let screen = self.appManager.flowManager.nextScreen() else {
                self.appManager.flowManager.showWaitingToast()
                return
            }
            if screen == .filterImport,
               self.appManager.filterTransferManager.pendingPreview.count == 0 {
                Log.debug("import has no filters → nothing-to-import alert")
                _ = self.appManager.filterTransferManager.clearPendingImport()
                self.appManager.flowManager.completeScreen(.filterImport)
                self.showNothingToImportAlert = true
                return
            }
            self.sheetScreen = screen
        }

        func enableWhatsNewAndPresent() {
            self.appManager.flowManager.enableWhatsNew()
            self.presentNextScreen()
        }

        func appBecameActive() {
            self.startIfNeeded()
            self.appManager.schedulingManager.refreshInactivityReminder()
            self.appManager.flowManager.appBecameActive()
            let didStartNewSession = self.appManager.onAppBecameActive()
            guard didStartNewSession else { return }
            self.appManager.flowManager.showSessionNudges()
        }

        private func runLaunchFlowIfNeeded() {
            #if DEBUG
            if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
                return
            }
            #endif
            self.startMonitoring()
            self.enableWhatsNewAndPresent()
        }

        private func markWhatsNewSeen() {
            let lastSeenVersion = self.defaultsManager.lastSeenWhatsNewVersion
            guard lastSeenVersion < currentWhatsNewVersion else { return }
            self.defaultsManager.lastSeenWhatsNewVersion = currentWhatsNewVersion
            Log.debug("What's New seen, version: \(lastSeenVersion) → \(currentWhatsNewVersion)")
        }

        private func presentLaunch(preservingImportSession: Bool = false) {
            if self.sheetScreen == .filterImport && !preservingImportSession {
                _ = self.appManager.filterTransferManager.clearPendingImport()
            }
            if self.sheetScreen == .filterExport {
                self.appManager.filterTransferManager.clearPendingExport()
            }

            self.replacePresentedSheetIfNeeded()
        }

        func completeInterruptedSheet() -> Bool {
            guard self.isReplacingSheetForLaunch else { return false }
            self.isReplacingSheetForLaunch = false
            Task { [weak self] in
                try? await Task.sleep(for: kNextScreenDelay)
                self?.presentNextScreen()
            }
            return true
        }

        private func replacePresentedSheetIfNeeded() {
            self.pendingScreenAfterDismiss = nil
            self.isImportingFile = false

            let isBlockingFirstRun = self.sheetScreen == .enableExtension
                && self.defaultsManager.isAppFirstRun
            let hasSheet = self.sheetScreen != nil

            guard hasSheet, !isBlockingFirstRun else {
                Log.debug("launch, sheet: \(self.sheetScreen), blockingFirstRun: \(isBlockingFirstRun) → presenting next")
                self.presentNextScreen()
                return
            }

            Log.debug("launch, sheet: \(self.sheetScreen) → replacing the sheet")
            self.isReplacingSheetForLaunch = true
            self.sheetScreen = nil
        }

        private var isHomeIdle: Bool {
            return self.sheetScreen == nil
                && self.pendingScreenAfterDismiss == nil
                && !self.isAlertPresented
                && !self.isReplacingSheetForLaunch
        }

        func startMonitoring() {
            self.appManager.flowManager.startAppEventToasts()

            if !didAddObservers {
                self.didAddObservers = true

                NotificationCenter.default.addObserver(forName: .cloudSyncOperationComplete, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.refresh()
                    }
                }

                NotificationCenter.default.addObserver(forName: .filtersSaveFailed, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.refresh()
                    }
                }

                NotificationCenter.default.addObserver(forName: .filtersStateChanged, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        withAnimation {
                            self?.refresh()
                        }
                    }
                }

                NotificationCenter.default.addObserver(forName: .filterListsUpdated, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.refresh()
                    }
                }
            }

            self.catchUpFromStoreIfNeeded()
            self.appManager.flowManager.showWaitingToast()
        }

        private func catchUpFromStoreIfNeeded() {
            let currentFingerprint = self.appManager.persistenceManager.fingerprint
            guard currentFingerprint != self.lastUIFingerprint else { return }
            Log.debug("store ahead of the UI → refreshing")
            self.refresh()
        }

        var inactivityNotificationDismissTitle: String {
            return self.appManager.schedulingManager.isFinalInactivityNotificationAsk
                ? "inactivityNotification_stopAsking"~
                : "inactivityNotification_notNow"~
        }

        func tryShowInactivityNotification() {
            Task { [weak self] in
                guard let self,
                      await self.appManager.schedulingManager.shouldShowInactivityNotificationAlert() else { return }
                guard self.isHomeIdle else {
                    Log.debug("Home busy → inactivity alert skipped")
                    return
                }

                Log.debug("inactivity alert shown")
                self.showInactivityNotificationAlert = true
            }
        }

        func allowInactivityNotification() {
            Task { [weak self] in
                await self?.appManager.schedulingManager.requestInactivityNotificationPermission()
            }
        }

        func declineInactivityNotification() {
            self.appManager.schedulingManager.recordInactivityNotificationDecline()
        }

        func tryRequestReview() -> Bool {
            let didPrompt = self.defaultsManager.didPromptForReview
            let daysSinceInstall = self.defaultsManager.installDate.daysBetween(date: Date())
            let session = self.defaultsManager.sessionCounter
            guard !didPrompt,
                  daysSinceInstall > 7,
                  session > 5 else {
                Log.debug("not eligible, prompted: \(didPrompt), daysSinceInstall: \(daysSinceInstall), session: \(session) → skipped")
                return false
            }

            self.didRequestReview = true
            self.defaultsManager.didPromptForReview = true
            Log.debug("review requested, daysSinceInstall: \(daysSinceInstall), session: \(session)")
            return true
        }
        
        #if DEBUG
        func loadDebugData() {
            self.appManager.loadDebugData()
            self.refresh()
        }

        func reset() {
            self.appManager.reset()
            self.refresh()
            self.presentNextScreen()
        }

        func fireInactivityReminder() {
            self.appManager.schedulingManager.scheduleInactivityReminderSoon()
        }

        func refreshFilterListsSoon() {
            self.appManager.debugDataManager.expireFilterListsCache()
            self.appManager.schedulingManager.scheduleFilterListsProcessingSoon()
        }

        func showDebugToast(_ toast: ToastView.Toast) {
            self.appManager.flowManager.requestToast(toast)
        }

        func copyTestListURL() {
            let url = "https://grizz-apps-dev.s3.us-east-2.amazonaws.com/simply-filter-sms/ui-tests/subscribe.sfsfilters"
            UIPasteboard.general.setValue(url, forPasteboardType: UTType.plainText.identifier)
            Log.debug("copied to clipboard, item: test list URL, content: \(url)")
            self.appManager.flowManager.requestToast(.onClipboardSet("Test List URL"))
        }
        #endif // DEBUG
        
        @ObservationIgnored private var lastUIFingerprint: String = ""
        @ObservationIgnored private var didAddObservers = false
        @ObservationIgnored private var isReplacingSheetForLaunch = false
        private var isAlertPresented: Bool {
            return self.showNothingToImportAlert || self.showInactivityNotificationAlert
        }
        
        private func makeRules() -> [StatefulItem<SmartFilterType>] {
            let smartFilterManager = self.appManager.smartFilterManager
            let setter: (SmartFilterType, Bool) -> Void = { [weak self] rule, value in
                self?.setSmartFilterActive(for: rule, value: value)
            }
            let rules = smartFilterManager.smartFilterTypes.map { rule in
                return StatefulItem<SmartFilterType>(item: rule,
                                                     getter: smartFilterManager.isSmartFilterActive,
                                                     setter: setter)
            }
            return rules.sorted(by: { $0.id.sortIndex < $1.id.sortIndex })
        }

        private func setSmartFilterActive(for rule: SmartFilterType, value: Bool) {
            self.appManager.smartFilterManager.setSmartFilterActive(for: rule, value: value)
            self.refresh()
            if value {
                self.appManager.flowManager.offerStayReachable()
            }
        }

        private static func makeCountrySummary(appManager: AppManagerProtocol) -> String {
            let codes = appManager.smartFilterManager.selectedCountries(for: .countryAllowlist)
            guard !codes.isEmpty else { return "autoFilter_countryAllowlist_empty"~ }
            let names = codes
                .compactMap { CallingCodeEntry.byCallingCode[$0] }
                .sorted { countrySortIndex($0) < countrySortIndex($1) }
                .map { $0.summaryName }
            guard let first = names.first else { return "autoFilter_countryAllowlist_empty"~ }
            if names.count == 1 {
                return first
            } else {
                return "\(first) + \(names.count - 1) \("general_more"~)"
            }
        }

        private static func countrySortIndex(_ entry: CallingCodeEntry) -> Int {
            switch entry.callingCode {
            case "+1":   return -2
            case "+972": return -1
            default:     return Int(entry.callingCode.dropFirst()) ?? Int.max
            }
        }
    }
}



//MARK: - Preview -
#Preview {
    AppHomeView(model: AppHomeView.ViewModel(appManager: AppManager.previews))
}


