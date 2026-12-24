//
//  AppDesign.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 28/11/2026.
//

import SwiftUI


enum AppDesign {


    //MARK: - Apple Defaults -
    enum Apple {
        static let screenEdge: CGFloat = 16
        static let rowMargin: CGFloat = 20
        static let disclosureIndent: CGFloat = 20
        static let buttonHeight: CGFloat = 50
        static let minTapTarget: CGFloat = 44
        static let separatorWidth: CGFloat = 1
        static let pageDot: CGFloat = 7
        static let appIconCornerRatio: CGFloat = 0.225
    }


    //MARK: - Text Style -
    enum TextStyle {
        case hero
        case strong
        case plain
        case detail
        case small
        case tiny
        case mark

        var font: Font {
            switch self {
            case .hero: return .title2.bold()
            case .strong: return .headline
            case .plain: return .body
            case .detail: return .subheadline
            case .small: return .footnote
            case .tiny: return .caption
            case .mark: return .caption2
            }
        }

        var size: CGFloat {
            return self.systemStyle.size
        }

        var lineHeight: CGFloat {
            return self.systemStyle.lineHeight
        }

        var capHeight: CGFloat {
            return self.systemStyle.capHeight
        }

        private var systemStyle: UIFont.TextStyle {
            switch self {
            case .hero: return .title2
            case .strong: return .headline
            case .plain: return .body
            case .detail: return .subheadline
            case .small: return .footnote
            case .tiny: return .caption1
            case .mark: return .caption2
            }
        }
    }


    //MARK: - Spacing -
    enum Spacing {
        static let tight: CGFloat = 4
        static let item: CGFloat = 8
        static let edge: CGFloat = Apple.screenEdge
        static let rowMargin: CGFloat = Apple.rowMargin
    }

    enum LayoutOffset {
        static let disclosureFlush: CGFloat = -Apple.disclosureIndent
        static let secondLineSqueeze: CGFloat = 8.5
    }


    //MARK: - Shape -
    enum Radius {
        static let small: CGFloat = 8
        static let large: CGFloat = 24

        static func appIcon(side: CGFloat) -> CGFloat {
            return side * Apple.appIconCornerRatio
        }

        static func nested(in outer: CGFloat, inset: CGFloat) -> CGFloat {
            return outer - inset
        }
    }


    //MARK: - Size -
    enum IconSize {
        static let column: CGFloat = 28
        static let chevronColumn: CGFloat = 18
        static let header: CGFloat = 64
        static let headerLandscape: CGFloat = 48
        static let featureMark: CGFloat = UIFont.TextStyle.largeTitle.size
        static let signature: CGFloat = UIFont.TextStyle.title1.size
    }


    //MARK: - Scaled Size -
    @propertyWrapper
    struct Scaled: DynamicProperty {
        enum Metric {
            case headerIcon
            case headerIconLandscape
            case featureMark
            case signature
            case iconColumn
            case chevronColumn
            case detailIcon
            case stepCircle
            case twoDetailLines
            case strongCapHeight
            case statusLineGap
            case secondLineSqueeze

            var base: CGFloat {
                switch self {
                case .headerIcon: return IconSize.header
                case .headerIconLandscape: return IconSize.headerLandscape
                case .featureMark: return IconSize.featureMark
                case .signature: return IconSize.signature
                case .iconColumn: return IconSize.column
                case .chevronColumn: return IconSize.chevronColumn
                case .detailIcon: return TextStyle.detail.size
                case .stepCircle: return TextStyle.hero.lineHeight + Spacing.item * 2
                case .twoDetailLines: return TextStyle.detail.lineHeight * 2
                case .strongCapHeight: return TextStyle.strong.capHeight
                case .statusLineGap: return Spacing.tight
                case .secondLineSqueeze: return LayoutOffset.secondLineSqueeze
                }
            }

            var textStyle: Font.TextStyle {
                switch self {
                case .headerIcon: return .largeTitle
                case .headerIconLandscape: return .title2
                case .featureMark: return .largeTitle
                case .signature: return .title
                case .iconColumn: return .subheadline
                case .chevronColumn: return .caption2
                case .detailIcon: return .subheadline
                case .stepCircle: return .title2
                case .twoDetailLines: return .subheadline
                case .strongCapHeight: return .headline
                case .statusLineGap: return .caption2
                case .secondLineSqueeze: return .caption
                }
            }
        }

        @ScaledMetric private var value: CGFloat

        init(_ metric: Metric) {
            self._value = ScaledMetric(wrappedValue: metric.base, relativeTo: metric.textStyle)
        }

        var wrappedValue: CGFloat {
            return self.value
        }
    }


    //MARK: - Opacity -
    enum Opacity {
        static let highlight: Double = 0.12
        static let dim: Double = 0.35
        static let soft: Double = 0.6

        static func rowHighlight(in colorScheme: ColorScheme) -> Double {
            return colorScheme == .dark ? 0.35 : Self.highlight
        }
    }


    //MARK: - Color -
    enum Color {
        static let text = SwiftUI.Color.primary
        static let textSecondary = SwiftUI.Color.secondary
        static let textError = SwiftUI.Color.red
        static let destructive = SwiftUI.Color.red
        static let glyph = SwiftUI.Color.white

        static let surfaceScreen = SwiftUI.Color(.systemGroupedBackground)
        static let surfaceRow = SwiftUI.Color(.secondarySystemGroupedBackground)
        static let surfaceControl = SwiftUI.Color(.tertiarySystemFill)
    }
} // AppDesign


//MARK: - Short Names -
extension Font {
    static let hero: Font = AppDesign.TextStyle.hero.font
    static let strong: Font = AppDesign.TextStyle.strong.font
    static let plain: Font = AppDesign.TextStyle.plain.font
    static let detail: Font = AppDesign.TextStyle.detail.font
    static let small: Font = AppDesign.TextStyle.small.font
    static let tiny: Font = AppDesign.TextStyle.tiny.font
    static let mark: Font = AppDesign.TextStyle.mark.font
}

extension Color {
    static let text = AppDesign.Color.text
    static let textSecondary = AppDesign.Color.textSecondary
    static let textError = AppDesign.Color.textError
    static let destructive = AppDesign.Color.destructive
    static let glyph = AppDesign.Color.glyph
    static let surfaceScreen = AppDesign.Color.surfaceScreen
    static let surfaceRow = AppDesign.Color.surfaceRow
    static let surfaceControl = AppDesign.Color.surfaceControl
}


//MARK: - System Text -
private extension UIFont.TextStyle {
    var defaultFont: UIFont {
        let defaultSize = UITraitCollection(preferredContentSizeCategory: .large)
        return UIFont.preferredFont(forTextStyle: self, compatibleWith: defaultSize)
    }

    var size: CGFloat {
        return self.defaultFont.pointSize
    }

    var capHeight: CGFloat {
        return self.defaultFont.capHeight
    }

    var lineHeight: CGFloat {
        return self.defaultFont.lineHeight + self.defaultFont.leading
    }
}
