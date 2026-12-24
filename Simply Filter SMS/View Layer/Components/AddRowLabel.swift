//
//  AddRowLabel.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 21/12/2026.
//

import SwiftUI


//MARK: - View -
struct AddRowLabel: View {

    let title: String
    let systemImage: String

    var body: some View {
        Label {
            Text(self.title)
        } icon: {
            Image(systemName: self.systemImage)
                .foregroundStyle(.tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(ListCellHighlight())
    }
}
