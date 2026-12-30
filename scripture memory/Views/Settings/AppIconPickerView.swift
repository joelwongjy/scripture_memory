import SwiftUI

struct AppIconPickerView: View {
    @ObservedObject private var manager  = AppIconManager.shared
    @ObservedObject private var learning = LearningStore.shared

    private var currentPackTarget: AppIconOption {
        AppIconOption.forPackName(learning.currentVerse?.packName)
    }

    var body: some View {
        AppList {
            AppSection {
                Toggle("Match current pack", isOn: Binding(
                    get: { manager.matchCurrentPack },
                    set: { manager.setMatchCurrentPack($0) }
                ))
            }

            iconSection("Pouch", options: AppIconOption.pouchOptions)
            iconSection("Packs", options: AppIconOption.coreOptions)
            iconSection("DEP 242", options: AppIconOption.depOptions)
            iconSection("TMS 180", options: AppIconOption.tms180Options)
        }
        .navigationTitle("App icon")
        .bareBackButton()
        .pageBar()
        .onAppear { manager.refreshFromSystem() }
    }

    private func iconSection(_ title: String, options: [AppIconOption]) -> some View {
        TitledSection(title) {
            ForEach(options) { option in
                Button {
                    HapticEngine.light()
                    manager.select(option)
                } label: {
                    HStack(spacing: 14) {
                        Image(option.previewAssetName)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 52, height: 52)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(AppColour.line, lineWidth: 0.5)
                            )
                            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)

                        Text(option.displayName)
                            .foregroundStyle(.primary)
                            .lineLimit(2)

                        Spacer(minLength: 8)

                        Radio(isOn: isSelected(option))
                    }
                    .contentShape(Rectangle())
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected(option) ? .isSelected : [])
            }
        }
    }

    private func isSelected(_ option: AppIconOption) -> Bool {
        if manager.matchCurrentPack {
            return option == currentPackTarget
        }
        return manager.activeIcon == option
    }
}

#Preview {
    NavigationStack { AppIconPickerView() }
}
