//
//  ButtonStyles.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 02/01/2022.
//

import SwiftUI

struct FilledButton: PrimitiveButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        Button(configuration)
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
    }
}

struct FilterBadge: View {
    let text: String
    let color: Color
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: AppDesign.Spacing.tight) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.small)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.small)
                .fontWeight(.medium)
        }
        .foregroundColor(color)
        .padding(.horizontal, AppDesign.Spacing.item)
        .padding(.vertical, AppDesign.Spacing.tight)
        .background(color.opacity(AppDesign.Opacity.highlight))
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
    }
}

struct AccessibleTextButtonStyle: ButtonStyle {
    @Environment(\.accessibilityShowButtonShapes) private var showButtonShapes

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.tint)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.vertical, showButtonShapes ? AppDesign.Spacing.tight : 0)
            .padding(.horizontal, showButtonShapes ? AppDesign.Spacing.item : 0)
            .background {
                if showButtonShapes {
                    RoundedRectangle(cornerRadius: AppDesign.Radius.small, style: .continuous)
                        .fill(.tint.opacity(AppDesign.Opacity.highlight))
                }
            }
    }
}
