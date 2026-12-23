//
//  FeatureStatusHeader.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 21/11/2026.
//

import SwiftUI


//MARK: - View -
struct FeatureStatusHeader: View {

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @AppDesign.Scaled(.headerIcon) private var iconSizeRegular: CGFloat
    @AppDesign.Scaled(.headerIconLandscape) private var iconSizeCompact: CGFloat

    let feature: Feature
    let isOn: Bool
    var badge: Badge? = nil
    let collapseProgress: CGFloat

    var body: some View {
        VStack(spacing: AppDesign.Spacing.tight) {
            self.icon
                .scrollCollapse(progress: self.collapseProgress)
                .padding(.bottom, AppDesign.Spacing.item)
                .accessibilityHidden(true)

            if let badge = self.badge {
                StatusBadge(isOn: self.isOn,
                            title: badge.title,
                            onWidthSamples: badge.onWidthSamples,
                            offTitle: badge.offTitle)
                .font(.strong)
                .padding(.bottom, AppDesign.Spacing.tight)
            }

            Text(.init(self.feature.description))
                .font(.detail)
                .foregroundStyle(Color.text)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: AppDesign.Spacing.edge, bottom: AppDesign.Spacing.item, trailing: AppDesign.Spacing.edge))
    }


    //MARK: - Private -
    private var iconSize: CGFloat {
        let result: CGFloat
        if self.verticalSizeClass == .compact {
            result = self.iconSizeCompact
        } else {
            result = self.iconSizeRegular
        }
        return result
    }

    @ViewBuilder
    private var icon: some View {
        switch self.feature {
        case .aiFiltering:
            AIFilteringShieldIcon(isGlinting: self.isOn)
                .font(.system(size: self.iconSize))
        case .communityLists:
            RippleIcon(systemName: "person.2.fill", color: .indigo, size: self.iconSize, isRippling: self.isOn)
        case .stayReachable:
            RippleIcon(systemName: "person.badge.shield.checkmark.fill", color: .green, size: self.iconSize, isRippling: self.isOn)
        case .blockedLanguages:
            RippleIcon(systemName: FilterType.denyLanguage.iconName, color: FilterType.denyLanguage.iconColor, size: self.iconSize, isRippling: self.isOn)
        }
    }
}


//MARK: - Feature -
extension FeatureStatusHeader {
    enum Feature {
        case aiFiltering, communityLists, stayReachable, blockedLanguages

        var description: String {
            switch self {
            case .aiFiltering:
                return "autoFilter_description"~
            case .communityLists:
                return "communityLists_description"~
            case .stayReachable:
                return "stayReachable_description"~
            case .blockedLanguages:
                return "lang_how"~
            }
        }
    }

    struct Badge {
        let title: StatusBadge.Title
        let onWidthSamples: [String]
        let offTitle: String
    }
}


//MARK: - Collapse -
extension FeatureStatusHeader {
    struct CollapseTracker: ViewModifier {
        @ScaledMetric(relativeTo: .largeTitle) private var distance: CGFloat = 120
        @Binding var progress: CGFloat

        private let bottomRoom: CGFloat = 50

        func body(content: Content) -> some View {
            content
                .contentMargins(.top, AppDesign.Spacing.item, for: .scrollContent)
                .contentMargins(.bottom, self.bottomRoom, for: .scrollContent)
                .onScrollProgress(distance: self.distance, progress: self.$progress)
        }
    }
}
