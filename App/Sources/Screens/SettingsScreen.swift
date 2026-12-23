import CribbageCore
import SwiftUI

struct SettingsScreen: View {
    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("Table") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 12) {
                            ForEach(TableTheme.all) { theme in
                                Button { settings.themeID = theme.id } label: { ThemeSwatch(theme: theme, selected: theme.id == settings.themeID) }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(theme.localizedName) table")
                                    .accessibilityAddTraits(theme.id == settings.themeID ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .scrollIndicators(.hidden)
                    LabeledContent("Your pegs") {
                        HStack(spacing: 14) {
                            ForEach([false, true], id: \.self) { swapped in
                                Button { settings.swapPegs = swapped } label: {
                                    PegView(colors: swapped ? settings.theme.pegB : settings.theme.pegA, size: 26)
                                        .padding(4)
                                        .overlay { Circle().strokeBorder(settings.swapPegs == swapped ? settings.theme.accent : .clear, lineWidth: 2.5) }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(swapped ? String(localized: "Second color") : String(localized: "First color"))
                                .accessibilityAddTraits(settings.swapPegs == swapped ? .isSelected : [])
                            }
                        }
                    }
                }
                Section {
                    Toggle("Dim cards that cannot be played", isOn: $settings.showPlayable)
                    Toggle("Move on from counts automatically", isOn: $settings.autoCount)
                } header: {
                    Text("Playing")
                } footer: {
                    Text("When off, each counted hand stays on screen until you tap Continue.")
                }
                Section("Feedback") {
                    Toggle("Sound", isOn: $settings.soundOn)
                    Toggle("Haptics", isOn: $settings.hapticsOn)
                }
                Section("About") {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        // A full page on an iPad, where the default sheet is a small box in the middle of the screen.
        .presentationSizing(.page)
        .preferredColorScheme(.dark)
    }
}

/// A small picture of a theme: a strip of board with two pegs, and a card back on its felt.
private struct ThemeSwatch: View {
    let theme: TableTheme
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(LinearGradient(colors: theme.felt, startPoint: .top, endPoint: .bottom))
                VStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(LinearGradient(colors: theme.wood, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 76, height: 20)
                        .overlay {
                            HStack(spacing: 10) {
                                PegView(colors: theme.pegA, size: 10)
                                PegView(colors: theme.pegB, size: 10)
                                Circle().fill(.black.opacity(0.5)).frame(width: 5, height: 5)
                                Circle().fill(.black.opacity(0.5)).frame(width: 5, height: 5)
                            }
                        }
                    CardBack(size: CGSize(width: 20, height: 28), colors: theme.cardBack)
                }
            }
            .frame(width: 92, height: 72)
            .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? theme.accent : .clear, lineWidth: 3) }
            Text(theme.localizedName).font(.caption).foregroundStyle(selected ? .primary : .secondary)
        }
    }
}
