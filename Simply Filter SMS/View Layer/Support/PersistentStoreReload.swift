//
//  PersistentStoreReload.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 24/08/2026.
//

import SwiftUI


@MainActor
protocol PersistentStoreReloadRefreshing: AnyObject {
    func refresh()
}

struct PersistentStoreReloadModifier<Model: PersistentStoreReloadRefreshing>: ViewModifier {
    let model: Model

    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: .persistentStoreReloaded)) { _ in
            model.refresh()
        }
    }
}

extension View {
    func persistentStoreReload<Model: PersistentStoreReloadRefreshing>(_ model: Model) -> some View {
        return self.modifier(PersistentStoreReloadModifier(model: model))
    }
}
