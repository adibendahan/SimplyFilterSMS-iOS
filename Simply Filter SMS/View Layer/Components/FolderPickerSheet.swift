//
//  FolderPickerSheet.swift
//  Simply Filter SMS
//
//  Created by Adi Ben-Dahan on 04/12/2026.
//

import SwiftUI


//MARK: - View -
struct FolderPickerSheet: View {

    @Environment(\.dismiss)
    var dismiss

    let title: String
    let selectedFolder: MessageFolder
    let iconColor: Color
    let onPick: (MessageFolder) -> Void
    @State private var contentHeight: CGFloat? = nil

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(MessageFolder.allCases) { folder in
                        Button {
                            self.onPick(folder)
                        } label: {
                            HStack(spacing: AppDesign.Spacing.item) {
                                Image(systemName: folder.iconName)
                                    .font(.plain)
                                    .foregroundStyle(self.iconColor)
                                    .adaptiveIconColumn()
                                Text(folder.name)
                                    .foregroundStyle(Color.text)
                                Spacer()
                                if folder == self.selectedFolder {
                                    Image(systemName: "checkmark")
                                        .font(.plain.weight(.semibold))
                                        .foregroundStyle(.tint)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(folder == self.selectedFolder ? .isSelected : [])
                    }
                } header: {
                    Text("filterList_folder"~)
                }
            }
            .listStyle(.insetGrouped)
            .modifier(ContentHeightReader(height: $contentHeight))
            .navigationTitle(self.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .foregroundColor(.textSecondary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("general_close"~)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier(TestIdentifier.closeButton.rawValue)
                }
            }
        }
        .presentationDetents(self.detents)
    }

    private var detents: Set<PresentationDetent> {
        let detents: Set<PresentationDetent>
        if let contentHeight {
            detents = [.height(contentHeight)]
        } else {
            detents = [.medium]
        }
        return detents
    }
}


//MARK: - Private -
private struct ContentHeightReader: ViewModifier {
    @Binding var height: CGFloat?

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    return geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom
                } action: { _, newHeight in
                    self.height = newHeight
                }
        } else {
            content
        }
    }
}


//MARK: - Preview -
struct FolderPickerSheet_Previews: PreviewProvider {
    static var previews: some View {
        let appManager = AppManager.previews
        let filter = appManager.persistenceManager.fetchFilterRecords(for: .denyLanguage).first
        if let filter {
            let rowModel = FilterRowView.ViewModel(filter: filter, appManager: appManager)
            FolderPickerSheet(title: rowModel.languageName,
                              selectedFolder: rowModel.messageFolder,
                              iconColor: rowModel.leadingIconColor,
                              onPick: { _ in })
        }
    }
}
