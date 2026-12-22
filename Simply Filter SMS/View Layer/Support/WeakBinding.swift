//
//  WeakBinding.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 21/12/2026.
//

import SwiftUI

extension Binding where Value: AnyObject {
    @MainActor
    func weak<Property>(_ keyPath: ReferenceWritableKeyPath<Value, Property>) -> Binding<Property> {
        let owner = self.wrappedValue
        let lastValue = owner[keyPath: keyPath]
        return Binding<Property>(get: { [weak owner] in
            return owner?[keyPath: keyPath] ?? lastValue
        }, set: { [weak owner] newValue in
            owner?[keyPath: keyPath] = newValue
        })
    }

    @MainActor
    func weak<Property>(_ keyPath: ReferenceWritableKeyPath<Value, Property?>) -> Binding<Property?> {
        let owner = self.wrappedValue
        return Binding<Property?>(get: { [weak owner] in
            return owner?[keyPath: keyPath]
        }, set: { [weak owner] newValue in
            owner?[keyPath: keyPath] = newValue
        })
    }
}
