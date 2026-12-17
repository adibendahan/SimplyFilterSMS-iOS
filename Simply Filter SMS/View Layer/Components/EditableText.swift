//
//  EditableText.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 04/06/2022.
//

import SwiftUI

struct EditableText: View {

    private enum EndReason: CaseIterable {
        case onCommit
        case onEditingChanged
        case focusChanged
    }

    @Binding private var text: String
    private let focusID: UUID
    private var focusedID: FocusState<UUID?>.Binding

    @State private var newValue: String
    @State private var sessionActive = false

    private var onCommit: (() -> ())?
    private var onEditingChanged: ((Bool) -> ())?
    private var onTextChange: ((String) -> ())?
    private var minimumCharacters: Int
    private var attributedText: ((String) -> AttributedString)?

    public init(_ text: Binding<String>,
                focusID: UUID,
                focusedID: FocusState<UUID?>.Binding,
                minimumCharacters: Int = 0,
                attributedText: ((String) -> AttributedString)? = nil,
                onCommit: (() -> ())? = nil,
                onEditingChanged: ((Bool) -> ())? = nil,
                onTextChange: ((String) -> ())? = nil) {

        self._text = text
        self.focusID = focusID
        self.focusedID = focusedID
        self._newValue = State(initialValue: text.wrappedValue)
        self.onCommit = onCommit
        self.onEditingChanged = onEditingChanged
        self.onTextChange = onTextChange
        self.minimumCharacters = minimumCharacters
        self.attributedText = attributedText
    }

    private var isFocused: Bool {
        focusedID.wrappedValue == focusID
    }

    private var isEditorVisible: Bool {
        sessionActive || isFocused
    }

    @ViewBuilder
    public var body: some View {
        ZStack(alignment: .leading) {
            if let attributedText {
                let displayText = isEditorVisible ? newValue : text
                Text(displayText.isEmpty ? AttributedString("") : attributedText(displayText))
                    .marquee(isActive: !isEditorVisible)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
            } else {
                Text(self.text)
                    .marquee(isActive: !isEditorVisible)
                    .opacity(isEditorVisible ? 0 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityHidden(true)
            }

            TextField(
                String(),
                text: $newValue,
                onEditingChanged: { isEditing in
                    if isEditing {
                        if !sessionActive {
                            beginEditing()
                        }
                    } else {
                        finishEditingIfNeeded(reason: .onEditingChanged)
                    }
                },
                onCommit: {
                    finishEditingIfNeeded(reason: .onCommit)
                })
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .opacity(isEditorVisible ? 1 : 0)
            .foregroundStyle(attributedText != nil ? Color.clear : Color.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .focused(focusedID, equals: focusID)
            .accessibilityLabel(self.text)
            .onChange(of: newValue) { _, value in
                self.onTextChange?(value)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture(count: 1, perform: {
            self.beginEditing()
        })
        .onChange(of: focusedID.wrappedValue) { _, newFocus in
            if newFocus == focusID {
                if !sessionActive {
                    beginEditing()
                }
            } else if sessionActive {
                finishEditingIfNeeded(reason: .focusChanged)
            }
        }
    }

    private func beginEditing() {
        guard !sessionActive else {
            focusedID.wrappedValue = focusID
            return
        }

        newValue = text
        sessionActive = true
        focusedID.wrappedValue = focusID
        onEditingChanged?(true)
        Log.debug("editing began, text: \(text)")
    }

    private func finishEditingIfNeeded(reason: EndReason) {
        guard sessionActive else { return }

        sessionActive = false

        let shouldCommit = minimumCharacters == 0 || newValue.count >= minimumCharacters
        if shouldCommit {
            Log.debug("editing finished, reason: \(reason), text: \(newValue) → committed")
            text = newValue
        } else {
            Log.debug("editing finished, reason: \(reason), characters: \(newValue.count), minimum: \(minimumCharacters) → reverted")
            newValue = text
        }

        let commit = shouldCommit ? onCommit : nil
        let editingChanged = onEditingChanged
        let focus = focusedID
        let id = focusID

        DispatchQueue.main.async {
            if focus.wrappedValue == id {
                focus.wrappedValue = nil
            }
            editingChanged?(false)

            commit?()
        }
    }
}
