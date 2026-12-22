//
//  ShieldGlintIcon.swift
//  Simply Filter SMS
//

import SwiftUI


struct AIFilteringShieldIcon: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let isGlinting: Bool

    var body: some View {
        if self.isGlinting && !self.reduceMotion {
            ShieldGlintIcon()
        } else {
            Image(systemName: "bolt.shield.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.white.opacity(0.9), Color.indigo)
        }
    }
}

struct ShieldGlintIcon: View {
    @State private var glintTrigger = false

    private let glintInterval: Duration = .milliseconds(1500)

    var body: some View {
        Image(systemName: "bolt.shield.fill")
            .phaseAnimator([0, 1, 2, 1, 0], trigger: self.glintTrigger) { view, phase in
                view
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(
                        { switch phase {
                            case 1:  Color.yellow
                            case 2:  Color.white.opacity(0.3)
                            default: Color.white.opacity(0.9)
                        }}(),
                        Color.indigo
                    )
            } animation: { phase in
                phase == 0 ? .linear(duration: 0.3) : .easeInOut(duration: 0.08)
            }
            .task {
                await self.glintRepeatedly()
            }
    }

    private func glintRepeatedly() async {
        guard !ProcessInfo.processInfo.isInTestingMode else { return }
        while true {
            try? await Task.sleep(for: self.glintInterval)
            guard !Task.isCancelled else { return }
            self.glintTrigger.toggle()
        }
    }
}
