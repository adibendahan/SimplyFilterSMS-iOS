//
//  ReportingConfirmationView.swift
//  Reporting Extension
//

import SwiftUI

struct ReportingConfirmationView: View {
    @State private var model: ViewModel

    private let reportTypes: [ReportType] = [.junk, .junkAndBlockSender, .notJunk]

    init(model: ViewModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 0) {
                        if !model.sender.isEmpty {
                            Label(model.sender, systemImage: "person.fill")
                                .font(.detail.weight(.medium))
                                .foregroundStyle(Color.text)
                                .padding(.bottom, model.bodies.isEmpty ? 0 : AppDesign.Spacing.item)
                        }
                        ForEach(Array(model.bodies.enumerated()), id: \.offset) { index, body in
                            if !model.sender.isEmpty || index > 0 {
                                Divider()
                                    .padding(.bottom, AppDesign.Spacing.item)
                            }
                            Text(model.bodies.count > 1 ? String.localizedStringWithFormat("reportingExtension_messageIndex"~, index + 1) : "reportingExtension_message"~)
                                .font(.tiny)
                                .foregroundStyle(Color.textSecondary)
                                .padding(.bottom, AppDesign.Spacing.tight)
                            Text(body)
                                .font(.detail)
                                .foregroundStyle(Color.text)
                                .lineLimit(4)
                                .padding(.bottom, index < model.bodies.count - 1 ? AppDesign.Spacing.item : 0)
                        }
                    }
                    .padding(.vertical, AppDesign.Spacing.tight)
                } header: {
                    Text(model.isCall
                         ? "reportingExtension_selectedCall"~
                         : String.localizedStringWithFormat("reportingExtension_selectedMessage"~, model.bodies.count))
                        .font(.strong)
                        .foregroundStyle(Color.text)
                        .textCase(nil)
                        .padding(.bottom, AppDesign.Spacing.tight)
                }

                Section {
                    ForEach(reportTypes, id: \.id) { reportType in
                        Button {
                            model.selectedReportType = reportType
                        } label: {
                            HStack(spacing: AppDesign.Spacing.item) {
                                Image(systemName: reportType.icon)
                                    .foregroundStyle(reportType.color)
                                    .frame(width: AppDesign.IconSize.column)
                                Text(reportType.name)
                                    .foregroundStyle(Color.text)
                                Spacer()
                                if model.selectedReportType == reportType {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.accentColor)
                                        .font(.plain.weight(.semibold))
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(model.selectedReportType == reportType ? .isSelected : [])
                    }
                } header: {
                    Text(String.localizedStringWithFormat("reportingExtension_classify"~, model.isCall ? 1 : model.bodies.count))
                        .font(.strong)
                        .foregroundStyle(Color.text)
                        .textCase(nil)
                        .padding(.bottom, AppDesign.Spacing.tight)
                } footer: {
                    Text("reportingExtension_footer"~)
                        .multilineTextAlignment(.center)
                }
            }
            .listStyle(.insetGrouped)
            FooterView()
                .ignoresSafeArea(.keyboard, edges: .all)
        }
    }
}

extension ReportingConfirmationView {
    @MainActor
    @Observable
    class ViewModel {
        var selectedReportType: ReportType? {
            didSet {
                self.onSelectionChanged(self.selectedReportType)
            }
        }
        var sender: String = ""
        var bodies: [String] = []
        var isCall: Bool = false
        private let onSelectionChanged: (ReportType?) -> Void

        init(onSelectionChanged: @escaping (ReportType?) -> Void) {
            self.onSelectionChanged = onSelectionChanged
        }
    }
}
