import CribbageCore
import SwiftUI

/// Choosing the opponent's level, how many games to play to, and who counts the hands.
struct NewMatchSheet: View {
    let start: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.dismiss) private var dismiss

    private static let lengths = [1, 2, 3, 5, 7]

    var body: some View {
        @Bindable var settings = settings
        NavigationStack {
            Form {
                Section("Opponent") {
                    Picker("Level", selection: $settings.level) {
                        ForEach(Level.allCases) { level in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(level.localizedName)
                                Text(level.localizedBlurb).font(.caption).foregroundStyle(.secondary)
                            }
                            .tag(level)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section {
                    Picker("Play to", selection: $settings.matchLength) {
                        ForEach(Self.lengths, id: \.self) { length in
                            Text(length == 1 ? String(localized: "1 game") : String(localized: "\(length) games")).tag(length)
                        }
                    }
                    Toggle("Skunks count extra", isOn: $settings.skunksCount).disabled(settings.matchLength == 1)
                } header: {
                    Text("Match")
                } footer: {
                    Text("Every game is to 121. With skunks on, winning before your opponent reaches 91 counts as 2 games, and before 61 as 3. The first to win the number of games chosen wins the match.")
                }
                Section("Counting the hands") {
                    Picker("Counting", selection: $settings.counting) {
                        ForEach(Counting.allCases) { counting in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(counting.name)
                                Text(counting.blurb).font(.caption).foregroundStyle(.secondary)
                            }
                            .tag(counting)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
            }
            .navigationTitle("New Match")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Play") {
                        dismiss()
                        start()
                    }
                    .bold()
                }
            }
        }
        // A full page on an iPad, where the default sheet is a small box in the middle of the screen.
        .presentationSizing(.page)
        .preferredColorScheme(.dark)
    }
}
