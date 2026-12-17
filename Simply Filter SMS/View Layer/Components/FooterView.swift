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
                .foregroundColor(Color(.separator))
                .padding(.bottom, AppDesign.Spacing.item)
            Text(verbatim: self.footerText)
                .frame(maxWidth: .infinity, alignment: .center)
                .font(.small)
                .foregroundColor(.text)
                .multilineTextAlignment(.center)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .frame(maxWidth: .infinity)
        .modifier(FooterBackground())
    }


    //MARK: Private
    private var footerText: String {
        let year = Calendar.current.component(.year, from: Date())
        let copyright = String(format: "general_copyright"~, year)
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
struct FooterView_Previews: PreviewProvider {
    static var previews: some View {
        FooterView()
    }
}
#endif
