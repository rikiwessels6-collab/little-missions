import SwiftUI

/// A row that shows the chosen icon and opens a picker.
struct IconPickerRow: View {
    @Binding var icon: String
    @State private var showPicker = false

    var body: some View {
        Button {
            showPicker = true
        } label: {
            HStack {
                Text("Picture")
                    .foregroundStyle(.primary)
                Spacer()
                IconView(icon: icon, size: 28)
                Image(systemName: "chevron.right")
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.borderless)
        .sheet(isPresented: $showPicker) {
            IconPickerSheet(icon: $icon)
        }
    }
}

struct IconPickerSheet: View {
    @Binding var icon: String
    @Environment(\.dismiss) private var dismiss
    @State private var custom = ""

    static let emoji: [String] = [
        "🪥", "🦷", "🚿", "🛁", "🧼", "🪮", "👕", "🩳", "🧦", "👟", "🧢", "🎒",
        "🥣", "🥪", "🍎", "🍝", "🥕", "💧", "🥛", "🍽️", "🧺", "🛏️", "🧸", "🧹",
        "📚", "📘", "✏️", "🖍️", "🧪", "🔬", "🔭", "🧲", "🦕", "🚀", "🪐", "🌍",
        "🏫", "🏠", "🚗", "🚌", "🚲", "⚽️", "🏉", "🏈", "🏊", "🎾", "🏏", "🎮",
        "📺", "🎨", "🧩", "🎵", "🐶", "🐱", "🌳", "🌙", "☀️", "⭐️", "🎉", "🏆",
        "🥄", "🧘", "😴", "💊", "🩺", "👨‍👩‍👧‍👦", "🎂", "🛒"
    ]

    static let symbols: [String] = [
        "sun.max.fill", "moon.stars.fill", "bed.double.fill", "tshirt.fill", "fork.knife",
        "backpack.fill", "book.fill", "books.vertical.fill", "pencil.and.ruler.fill", "graduationcap.fill",
        "figure.walk", "figure.run", "figure.mind.and.body", "sportscourt.fill", "soccerball",
        "basketball.fill", "bicycle", "gamecontroller.fill", "tv.fill", "music.note",
        "paintpalette.fill", "puzzlepiece.fill", "atom", "flask.fill", "leaf.fill",
        "pawprint.fill", "house.fill", "car.fill", "bus.fill", "cart.fill",
        "heart.fill", "star.fill", "sparkles", "flag.checkered", "timer",
        "alarm.fill", "headphones", "lightbulb.fill", "drop.fill", "hands.clap.fill"
    ]

    private let columns = [GridItem(.adaptive(minimum: 56), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        TextField("Or type any emoji", text: $custom)
                            .textFieldStyle(.roundedBorder)
                        Button("Use") {
                            let trimmed = custom.trimmingCharacters(in: .whitespaces)
                            if !trimmed.isEmpty { choose(String(trimmed.prefix(2))) }
                        }
                        .disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    Text("Emoji").font(.headline)
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(Self.emoji, id: \.self) { e in
                            cell(e)
                        }
                    }
                    Text("Symbols").font(.headline)
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(Self.symbols, id: \.self) { s in
                            cell(s)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Choose a picture")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func cell(_ value: String) -> some View {
        Button {
            choose(value)
        } label: {
            IconView(icon: value, size: 30)
                .frame(width: 56, height: 56)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(value == icon ? Color.secondary.opacity(0.3) : Theme.cardBackground)
                )
        }
        .buttonStyle(SquishyButtonStyle())
    }

    private func choose(_ value: String) {
        icon = value
        dismiss()
    }
}
