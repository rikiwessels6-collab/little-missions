import SwiftUI

// Parent screens for the bounty board, the goal jar and routine packs.
// Each is a short list with one-tap ideas, so setting up stays quick.

struct BountyEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var editing: Bounty?

    var body: some View {
        List {
            Section {
                ForEach(store.bounties) { bounty in
                    Button {
                        editing = bounty
                    } label: {
                        HStack(spacing: 12) {
                            IconView(icon: bounty.icon, size: 26).frame(width: 36)
                            Text(bounty.title).foregroundStyle(.primary)
                            Spacer()
                            Text("\(bounty.stars) ⭐️").foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in store.deleteBounties(offsets.map { store.bounties[$0].id }) }
                Button {
                    editing = Bounty(title: "", icon: "⭐️")
                } label: {
                    Label("Add your own", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("On the board")
            } footer: {
                Text("Your child can pick any of these, once a day, for bonus stars. Stars are given straight away.")
            }

            let unused = BountyIdeas.all.filter { idea in !store.bounties.contains { $0.title == idea.title } }
            if !unused.isEmpty {
                Section("Ideas, tap to add") {
                    ForEach(unused, id: \.title) { idea in
                        Button {
                            store.saveBounty(Bounty(title: idea.title, icon: idea.icon, stars: idea.stars))
                        } label: {
                            HStack(spacing: 12) {
                                Text(idea.icon).font(.title2).frame(width: 36)
                                Text(idea.title).foregroundStyle(.primary)
                                Spacer()
                                Text("\(idea.stars) ⭐️").foregroundStyle(.secondary)
                                Image(systemName: "plus.circle").foregroundStyle(.tint)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Bounty board")
        .sheet(item: $editing) { bounty in
            BountyForm(bounty: bounty)
                .environmentObject(store)
        }
    }
}

private struct BountyForm: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State var bounty: Bounty

    var body: some View {
        NavigationStack {
            Form {
                TextField("Job, for example Wash the car", text: $bounty.title)
                IconPickerRow(icon: $bounty.icon)
                Stepper("\(store.isTeen ? "Points" : "Bonus stars"): \(bounty.stars)", value: $bounty.stars, in: 1...5)
                if store.isTeen {
                    Toggle("Pays money too", isOn: Binding(
                        get: { (bounty.cents ?? 0) > 0 },
                        set: { bounty.cents = $0 ? 300 : nil }
                    ))
                    if let cents = bounty.cents, cents > 0 {
                        Stepper(Money.text(cents), value: Binding(get: { cents }, set: { bounty.cents = $0 }),
                                in: 50...5000, step: 50)
                    }
                }
            }
            .navigationTitle(bounty.title.isEmpty ? "New bounty" : bounty.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if bounty.title.trimmingCharacters(in: .whitespaces).isEmpty { bounty.title = "Extra job" }
                        store.saveBounty(bounty)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct GoalJarEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var title = ""
    @State private var icon = "🏆"
    @State private var stars = 100

    private let ideas: [(String, String, Int)] = [
        ("A Lions game", "🏉", 150),
        ("A Broncos game", "🏉", 150),
        ("A new footy", "⚽️", 80),
        ("A movie night out", "🎬", 100),
        ("A day at the beach", "🏖️", 120)
    ]

    var body: some View {
        Form {
            if let jar = store.goalJar, jar.givenAt == nil {
                Section("Now saving for") {
                    LabeledContent("\(jar.icon) \(jar.title)", value: "\(min(store.goalJarStars, jar.stars)) of \(jar.stars) stars")
                    if store.goalJarFull {
                        Button("I gave the reward") { store.markGoalJarGiven() }
                    }
                    Button("Stop this goal", role: .destructive) { store.setGoalJar(nil) }
                }
            }
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(ideas, id: \.0) { idea in
                            Button("\(idea.1) \(idea.0)") {
                                title = idea.0
                                icon = idea.1
                                stars = idea.2
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                        }
                    }
                }
                TextField("Reward, for example A Lions game", text: $title)
                IconPickerRow(icon: $icon)
                Stepper("Stars to fill the jar: \(stars)", value: $stars, in: 20...500, step: 10)
                Button(store.goalJar == nil || store.goalJar?.givenAt != nil ? "Start this goal" : "Start this goal instead") {
                    let name = title.trimmingCharacters(in: .whitespaces)
                    store.setGoalJar(GoalJar(title: name.isEmpty ? "A big reward" : name, icon: icon, stars: stars))
                    title = ""
                }
            } header: {
                Text("A new goal")
            } footer: {
                Text("Pick one real reward. Every star your child earns from now fills the jar, and none are taken away, so the reward shop still works as before. A full day of jobs is about 20 stars.")
            }
        }
        .navigationTitle("Big goal jar")
    }
}

struct RoutinePacksView: View {
    @EnvironmentObject private var store: MissionStore
    let board: TileBoard
    @State private var added: [String: Int] = [:]

    var body: some View {
        List {
            ForEach(RoutinePack.all) { pack in
                Section {
                    Text(pack.jobs.map { "\($0.icon) \($0.title)" }.joined(separator: "  "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if let count = added[pack.id] {
                        Label(count == 0 ? "All of these are already on the board" : "Added \(count) job\(count == 1 ? "" : "s")",
                              systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button {
                            added[pack.id] = store.addRoutinePack(pack, board: board)
                        } label: {
                            Label("Add to the \(board.label.lowercased()) board", systemImage: "plus.circle.fill")
                        }
                    }
                } header: {
                    Text("\(pack.icon) \(pack.name), \(pack.part.label.lowercased())")
                }
            }
        }
        .navigationTitle("Routine packs")
    }
}
