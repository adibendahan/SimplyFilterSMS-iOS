//
//  FooterView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 15/01/2022.
//

import SwiftUI

struct FooterView: View {
    var body: some View {
        VStack (alignment: .center, spacing: 0) {
            Rectangle()
                .frame(height: AppDesign.Apple.separatorWidth, alignment: .bottom)
                .foregroundStyle(Color(.separator))
                .padding(.bottom, AppDesign.Spacing.item)
            Text(verbatim: self.footerText)
                .frame(maxWidth: .infinity, alignment: .center)
                .font(.small)
                .foregroundStyle(Color.text)
                .multilineTextAlignment(.center)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(maxWidth: .infinity)
        .modifier(FooterBackground())
    }


    //MARK: Private
    private var footerText: String {
        let year = Calendar.current.component(.year, from: Date())
        let yearText = year.formatted(.number.grouping(.never))
        let copyright = "general_copyright \(yearText)"~
        return "\(UntranslatedText.appName) v\(appVersion)\n\(copyright)"
    }
}

private struct FooterBackground: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    private var backgroundEdges: Edge.Set { [.bottom, .leading, .trailing] }

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .background {
                    Color.clear
                        .glassEffect(.regular, in: .rect(cornerRadius: 0))
                        .ignoresSafeArea(.container, edges: backgroundEdges)
                        .id(colorScheme)
                }
        } else {
            content
                .background {
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .ignoresSafeArea(.container, edges: backgroundEdges)
                }
                .id(colorScheme)
        }
    }
}

#if !REPORTING_EXTENSION
#Preview {
    FooterView()
}
#endif
