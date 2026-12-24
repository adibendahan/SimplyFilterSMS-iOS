//
//  ListCellHighlight.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 24/12/2026.
//

import SwiftUI
import UIKit

struct ListCellHighlight: UIViewRepresentable {
    var isOpen = false

    static func opacity(in colorScheme: ColorScheme) -> Double {
        return colorScheme == .dark ? AppDesign.Opacity.dim : AppDesign.Opacity.highlight
    }

    func makeUIView(context: Context) -> CellFinder {
        let view = CellFinder()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: CellFinder, context: Context) {
        let rowColor = Color.surfaceRow.resolve(in: context.environment)
        uiView.rowColor = UIColor(Color(rowColor))
        uiView.litOpacity = Self.opacity(in: context.environment.colorScheme)
        uiView.isOpen = self.isOpen
        uiView.enclosingCell?.setNeedsUpdateConfiguration()
    }
}

extension ListCellHighlight {
    class CellFinder: UIView {
        var isOpen = false
        var rowColor: UIColor?
        var litOpacity = AppDesign.Opacity.highlight

        var enclosingCell: UICollectionViewCell? {
            var current = self.superview
            while let view = current, !(view is UICollectionViewCell) {
                current = view.superview
            }
            return current as? UICollectionViewCell
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard self.window != nil, let cell = self.enclosingCell else { return }
            cell.configurationUpdateHandler = { [weak self] cell, state in
                guard let self, self.isDescendant(of: cell) else { return }
                let isLit = state.isHighlighted || state.isSelected || self.isOpen
                let litColor = cell.tintColor.withAlphaComponent(self.litOpacity)
                var background = UIBackgroundConfiguration.listGroupedCell()
                background.backgroundColor = isLit ? litColor : self.rowColor
                cell.backgroundConfiguration = background
            }
            cell.setNeedsUpdateConfiguration()
        }
    }
}
