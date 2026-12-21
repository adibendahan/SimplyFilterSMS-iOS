//
//  SearchFieldCompletion.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 22/12/2026.
//

import UIKit

final class SearchFieldCompletion: NSObject {
    let typed: String
    let addition: String

    init(typed: String, addition: String) {
        self.typed = typed
        self.addition = addition
    }

    @MainActor
    func applyToFocusedField() -> Bool {
        return UIApplication.shared.sendAction(#selector(UITextField.insertSelected(_:)), to: nil, from: self, for: nil)
    }
}

extension UITextField {
    @objc fileprivate func insertSelected(_ completion: SearchFieldCompletion) {
        let isComposing = self.markedTextRange != nil
        let isCursorAtEnd = self.selectedTextRange?.start == self.endOfDocument
        guard self.text == completion.typed, isCursorAtEnd, !isComposing else { return }

        self.insertText(completion.addition)

        guard let start = self.position(from: self.endOfDocument, offset: -completion.addition.utf16.count) else { return }
        self.selectedTextRange = self.textRange(from: start, to: self.endOfDocument)
    }
}
