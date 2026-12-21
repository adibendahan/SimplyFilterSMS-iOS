//
//  RemoveLanguageSheet.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 22/12/2026.
//

import SwiftUI


//MARK: - View -
struct RemoveLanguageSheet: View {

    @Environment(\.dismiss)
    var dismiss

    let onRemove: () -> Void
    @State private var contentHeight: CGFloat? = nil

    var body: some View {
        VStack(spacing: AppDesign.Spacing.edge + AppDesign.Spacing.item) {
            VStack(spacing: AppDesign.Spacing.item) {
                Text("stayReachable_removeLanguage"~)
                    .font(.hero)
                    .accessibilityAddTraits(.isHeader)

                Text("stayReachable_removeLanguage_message"~)
                    .font(.detail)
                    .foregroundStyle(Color.textSecondary)
            }
            .multilineTextAlignment(.center)

            VStack(spacing: AppDesign.Spacing.item) {
                Button(role: .destructive) {
                    self.onRemove()
                } label: {
                    Text("filterList_delete"~)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(FilledButton())
                .tint(Color.destructive)

                Button {
                    dismiss()
                } label: {
                    Text("general_cancel"~)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(.primary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, AppDesign.Spacing.edge)
        .padding(.top, AppDesign.Spacing.edge * 2)
        .onGeometryChange(for: CGFloat.self) { geometry in
            return geometry.size.height
        } action: { newHeight in
            self.contentHeight = newHeight
        }
        .presentationDetents(self.detents)
    }

    private var detents: Set<PresentationDetent> {
        let detents: Set<PresentationDetent>
        if let contentHeight {
            detents = [.height(contentHeight)]
        } else {
            detents = [.medium]
        }
        return detents
    }
}


//MARK: - Preview -
#Preview {
    RemoveLanguageSheet(onRemove: { })
}
