//
//  SheetLayout.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 22/12/2026.
//

import SwiftUI

extension View {
    func fittedSheetHeight(_ contentHeight: CGFloat?) -> some View {
        let detent: PresentationDetent
        if let contentHeight {
            detent = .height(contentHeight)
        } else {
            detent = .medium
        }
        return self.presentationDetents([detent])
    }
}
