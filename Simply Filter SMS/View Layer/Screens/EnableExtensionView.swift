//
//  EnableExtensionView.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 22/11/2025.
//

import SwiftUI

private let kEnableExtensionCycleStartDelay: UInt64  = 600_000_000   // pause before first step and after reset
private let kEnableExtensionStepDuration: UInt64     = 1_100_000_000 // time each step stays highlighted
private let kEnableExtensionResetPause: UInt64       = 800_000_000   // pause before resetting to step 0

struct EnableExtensionView: View {

    @Environment(\.dismiss)
    var dismiss

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.accessibilityVoiceOverEnabled)
    private var voiceOverEnabled

    @State private var model: ViewModel
    @State private var activeStep = 0
    @State private var isPressing = false

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppDesign.Spacing.rowMargin) {
                    Text(model.description)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(model.steps.indices, id: \.self) { index in
                            EnableExtensionStepView(step: model.steps[index], isActive: activeStep >= model.steps[index].stepNumber)
                        }
                    }
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: .infinity, maximumDistance: .infinity) {
                    } onPressingChanged: { isPressing in
                        self.isPressing = isPressing
                    }
                    .task {
                        guard !voiceOverEnabled else {
                            activeStep = model.steps.last?.stepNumber ?? 0
                            return
                        }

                        @MainActor func pausableSleep(_ nanoseconds: UInt64) async {
                            let chunk: UInt64 = 50_000_000
                            var remaining = nanoseconds
                            while remaining > 0 && !Task.isCancelled {
                                if isPressing {
                                    try? await Task.sleep(nanoseconds: chunk)
                                } else {
                                    let slice = min(chunk, remaining)
                                    try? await Task.sleep(nanoseconds: slice)
                                    remaining -= slice
                                }
                            }
                        }

                        while !Task.isCancelled {
                            await pausableSleep(kEnableExtensionCycleStartDelay)
                            for step in model.steps {
                                withAnimation(reduceMotion ? nil : .default) {
                                    activeStep = step.stepNumber
                                }
                                await pausableSleep(kEnableExtensionStepDuration)
                            }
                            await pausableSleep(kEnableExtensionResetPause)
                            withAnimation(reduceMotion ? nil : .default) {
                                activeStep = 0
                            }
                            await pausableSleep(kEnableExtensionCycleStartDelay)
                        }
                    }
                }
                .padding()
                .background(RefreshControlDisabler())
            }
            .background(Color.surfaceScreen)
            .safeAreaInset(edge: .bottom) {
                Button(action: openSettings) {
                    Text("enableExtension_ready_callToAction"~)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(FilledButton())
                .padding(.horizontal, AppDesign.Spacing.edge)
                .padding(.vertical, AppDesign.Spacing.item)
                .background(Color.surfaceScreen.ignoresSafeArea())
                .accessibilityIdentifier(TestIdentifier.callToActionButton.rawValue)
                .accessibilityHint("a11y_enableExtension_ctaHint"~)
            }
            .navigationTitle(model.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: dismissView) {
                        Image(systemName: "xmark")
                            .foregroundStyle(Color.text)
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(TestIdentifier.cancelButton.rawValue)
                }
            }
        }
        .interactiveDismissDisabled(model.isInteractiveDismissDisabled)
    }

    private func dismissView() {
        withAnimation {
            model.onDismiss()
            dismiss()
        }
    }

    private func openSettings() {
        withAnimation {
            model.onCTA()
            dismiss()
        }
    }
}

// MARK: - ViewModel -
extension EnableExtensionView {

    @Observable
    class ViewModel: BaseViewModel {
        let steps: [any EnableExtensionStepProtocol]
        let title: String
        let description: String
        let isInteractiveDismissDisabled: Bool
        let onDismiss: () -> Void
        let onCTA: () -> Void

        init(steps: [any EnableExtensionStepProtocol],
             title: String = "enableExtension_welcome"~,
             description: String = "enableExtension_welcome_desc"~,
             isInteractiveDismissDisabled: Bool,
             onDismiss: @escaping () -> Void,
             onCTA: @escaping () -> Void,
             appManager: AppManagerProtocol = AppManager.shared) {
            self.steps = steps
            self.title = title
            self.description = description
            self.isInteractiveDismissDisabled = isInteractiveDismissDisabled
            self.onDismiss = onDismiss
            self.onCTA = onCTA
            super.init(appManager: appManager)
        }
    }
}

// MARK: - Preview -
#Preview {
    EnableExtensionView(
        model: EnableExtensionView.ViewModel(
            steps: Array(EnableFilterExtensionStep.allCases),
            isInteractiveDismissDisabled: false,
            onDismiss: {},
            onCTA: {},
            appManager: AppManager.previews
        )
    )
    .adaptiveLayoutEnvironment()
}
