import SwiftUI

/// A grown-up gives fair play stars for a good choice: staying calm, sharing,
/// being kind. Stars are only added, never taken away, and the child sees a
/// fair play cheer on their board. Used in parent mode on the iPad and in the
/// parent app on a phone.
struct FairPlayAwardView: View {
    /// The child to give the stars to, in the parent app. Nil in parent mode on the child's iPad.
    var childID: String? = nil

    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @AppStorage("parent.senderName") private var senderName = ""

    @State private var choice: FairPlayChoice? = .calm
    @State private var custom = ""
    @State private var stars = 1
    @State private var from = ""

    private var text: String {
        if let choice { return choice.forChild }
        let typed = custom.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                        ForEach(FairPlayChoice.allCases) { item in
                            let selected = choice == item
                            Button {
                                choice = item
                            } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: item.symbol).font(.title2)
                                    Text(item.label).font(.subheadline.bold())
                                }
                                .frame(maxWidth: .infinity, minHeight: 70)
                                .foregroundStyle(selected ? .white : .primary)
                                .background(selected ? Color.accentColor : Color(.tertiarySystemFill),
                                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                    TextField("Or type your own, like \"You waited your turn\"", text: $custom)
                        .onChange(of: custom) { _, value in
                            if !value.trimmingCharacters(in: .whitespaces).isEmpty { choice = nil }
                        }
                } header: {
                    Text("What did they do well?")
                }

                Section {
                    Picker("Stars", selection: $stars) {
                        ForEach(1...3, id: \.self) { n in Text("\(n) star\(n == 1 ? "" : "s")").tag(n) }
                    }
                    .pickerStyle(.segmented)
                    if !store.cheerSenders.isEmpty {
                        Picker("From", selection: $from) {
                            ForEach(store.cheerSenders, id: \.self) { Text($0).tag($0) }
                        }
                    }
                } header: {
                    Text("Fair play stars")
                } footer: {
                    Text("They go into the star jar and count toward the season and the wardrobe. Stars are never taken away for a hard moment.")
                }

                Section {
                    Button {
                        give()
                    } label: {
                        Label("Give \(stars) fair play star\(stars == 1 ? "" : "s")", systemImage: "star.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(text.isEmpty)
                } footer: {
                    if !text.isEmpty {
                        Text("They'll see: Fair play award! \(text).")
                    }
                }
            }
            .navigationTitle("Fair play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .onAppear {
                if from.isEmpty {
                    from = store.cheerSenders.contains(senderName) ? senderName : (store.cheerSenders.first ?? "")
                }
            }
        }
    }

    private func give() {
        if let childID { store.focus(on: childID) }
        store.awardFairPlay(text, stars: stars, from: from)
        if !from.isEmpty { senderName = from }
        CloudSync.shared.syncNow()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }
}
