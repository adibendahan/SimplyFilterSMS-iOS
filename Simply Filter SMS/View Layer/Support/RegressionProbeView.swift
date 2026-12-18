//
//  RegressionProbeView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 18/12/2026.
//

#if DEBUG
import SwiftUI

struct RegressionProbeView: View {
    private let probe = RegressionProbe.shared

    var body: some View {
        if self.probe.isEnabled {
            Color.clear
                .frame(width: Self.side, height: Self.side)
                .accessibilityElement()
                .accessibilityValue(Text(verbatim: self.probe.report))
                .accessibilityIdentifier(TestIdentifier.regressionProbe.rawValue)
                .accessibilitySortPriority(Self.lastInOrder)
                .allowsHitTesting(false)
        }
    }

    //MARK: - Private -
    private static let side: CGFloat = 1
    private static let lastInOrder: Double = -1
}
#endif // DEBUG
