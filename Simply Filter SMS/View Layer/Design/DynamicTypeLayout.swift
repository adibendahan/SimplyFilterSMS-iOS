//
//  DynamicTypeLayout.swift
//  Simply Filter SMS
//
//  Shared adaptive layout for Large Text / accessibility Dynamic Type sizes.
//

import SwiftUI

enum DynamicTypeLayout {
    static let stackedThreshold: DynamicTypeSize = .xxLarge
    static let iconColumnWidth: CGFloat = AppDesign.IconSize.column
    static let stackedSpacing: CGFloat = AppDesign.Spacing.item
    static let stackedVerticalPadding: CGFloat = AppDesign.Spacing.tight

    static func needsStackedLayout(_ size: DynamicTypeSize) -> Bool {
        size.isAccessibilitySize || size >= stackedThreshold
    }
}

private struct NeedsStackedLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var needsStackedLayout: Bool {
        get { self[NeedsStackedLayoutKey.self] }
        set { self[NeedsStackedLayoutKey.self] = newValue }
    }
}

struct AdaptiveLayoutEnvironment: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.environment(\.needsStackedLayout, DynamicTypeLayout.needsStackedLayout(dynamicTypeSize))
    }
}

private struct AdaptiveStackedRowPadding: ViewModifier {
    @Environment(\.needsStackedLayout) private var needsStackedLayout

    func body(content: Content) -> some View {
        if needsStackedLayout {
            content.padding(.vertical, DynamicTypeLayout.stackedVerticalPadding)
        } else {
            content
        }
    }
}

struct AdaptiveRow<Leading: View, Content: View, Trailing: View>: View {
    @Environment(\.needsStackedLayout) private var needsStackedLayout

    var stackedTrailingAlignment: HorizontalAlignment = .leading
    var compactAlignment: VerticalAlignment = .center
    var compactSpacing: CGFloat = DynamicTypeLayout.stackedSpacing
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var content: () -> Content
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        if needsStackedLayout {
            VStack(alignment: .leading, spacing: DynamicTypeLayout.stackedSpacing) {
                HStack(alignment: .top, spacing: DynamicTypeLayout.stackedSpacing) {
                    leading()
                    content()
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                trailing()
                    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: stackedTrailingAlignment, vertical: .center))
            }
            .modifier(AdaptiveStackedRowPadding())
        } else {
            HStack(alignment: compactAlignment, spacing: compactSpacing) {
                leading()
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
                trailing()
            }
        }
    }
}

extension AdaptiveRow where Trailing == EmptyView {
    init(
        stackedTrailingAlignment: HorizontalAlignment = .leading,
        compactAlignment: VerticalAlignment = .center,
        compactSpacing: CGFloat = DynamicTypeLayout.stackedSpacing,
        @ViewBuilder leading: @escaping () -> Leading,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.stackedTrailingAlignment = stackedTrailingAlignment
        self.compactAlignment = compactAlignment
        self.compactSpacing = compactSpacing
        self.leading = leading
        self.content = content
        self.trailing = { EmptyView() }
    }
}

struct AdaptiveToggle<Label: View>: View {
    @Binding var isOn: Bool
    @Environment(\.needsStackedLayout) private var needsStackedLayout
    @ViewBuilder var label: () -> Label

    var body: some View {
        if needsStackedLayout {
            VStack(alignment: .leading, spacing: DynamicTypeLayout.stackedSpacing) {
                label()
                Toggle(isOn: $isOn) { EmptyView() }
                    .labelsHidden()
            }
            .accessibilityElement(children: .combine)
            .modifier(AdaptiveStackedRowPadding())
        } else {
            Toggle(isOn: $isOn, label: label)
        }
    }
}

struct AdaptiveFlowRow<Content: View>: View {
    @Environment(\.needsStackedLayout) private var needsStackedLayout
    @ViewBuilder var content: () -> Content

    var body: some View {
        if needsStackedLayout {
            VStack(alignment: .leading, spacing: AppDesign.Spacing.tight, content: content)
        } else {
            HStack(alignment: .center, spacing: AppDesign.Spacing.tight, content: content)
        }
    }
}

struct AdaptiveStack<Content: View>: View {
    @Environment(\.needsStackedLayout) private var needsStackedLayout
    var spacing: CGFloat = DynamicTypeLayout.stackedSpacing
    @ViewBuilder var content: () -> Content

    var body: some View {
        if needsStackedLayout {
            VStack(spacing: spacing, content: content)
        } else {
            HStack(spacing: spacing, content: content)
        }
    }
}

private struct AdaptiveLineLimit: ViewModifier {
    @Environment(\.needsStackedLayout) private var needsStackedLayout

    let limit: Int

    func body(content: Content) -> some View {
        if needsStackedLayout {
            content.lineLimit(nil)
        } else {
            content.lineLimit(limit)
        }
    }
}

extension View {
    func adaptiveLayoutEnvironment() -> some View {
        modifier(AdaptiveLayoutEnvironment())
    }

    func adaptiveIconColumn() -> some View {
        frame(width: DynamicTypeLayout.iconColumnWidth, alignment: .center)
    }

    func adaptiveLineLimit(_ limit: Int) -> some View {
        modifier(AdaptiveLineLimit(limit: limit))
    }

    func limitedDynamicTypeSize(_ max: DynamicTypeSize = .xxxLarge) -> some View {
        dynamicTypeSize(...max)
    }
}
