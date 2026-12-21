//
//  Openings.swift
//  Scenario Kit
//
//  Created by Adi Ben-Dahan on 21/12/2026.
//

import Foundation

@MainActor
enum Openings {
    private(set) static var counts: [String: Int] = [:]

    static func reset() {
        self.counts = [:]
    }

    static func record(_ viewModel: String) {
        self.counts[viewModel, default: 0] += 1
    }
}
