import SwiftUI

/// Add or change one of her jobs. Pay she asks for waits for a parent's yes;
/// the job itself works straight away.
struct TeenJobEditor: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    let accent: Color

    @State private var tile: RoutineTile
    @State private var askForPay: Bool
    @State private var askCents: Int
    private let isNew: Bool
    /// A job a parent set: she can only ask for pay on it.
    private let payOnly: Bool

    init(draft: TeenJobDraft, accent: Color) {
        self.accent = accent
        let start = draft.tile ?? RoutineTile(title: "", icon: "✅", part: draft.part, board: draft.board, addedByTeen: true)
        _tile = State(initialValue: start)
        let asked = start.payAsked ?? start.payCents ?? 0
        _askForPay = State(initialValue: asked > 0)
        _askCents = State(initialValue: asked > 0 ? asked : 200)
        isNew = draft.tile == nil
        payOnly = draft.tile.map { !$0.addedByTeen } ?? false
    }

    var body: some View {
        NavigationStack {
            Form {
                if payOnly {
                    Section {
                        LabeledContent("Job", value: tile.title)
                    } footer: {
                        Text("Mum or Dad set this job, so only they can change it. You can still ask for it to pay.")
                    }
                } else {
                    Section("Job") {
                        TextField("For example Walk the dog", text: $tile.title)
                        IconPickerRow(icon: $tile.icon)
                        Picker("When", selection: $tile.part) {
                            ForEach(DayPart.allCases) { Text($0.teenLabel).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Picker("Board", selection: $tile.board) {
                            ForEach(TileBoard.allCases) { Text($0.label).tag($0) }
                        }
                        if tile.board == .school {
                            Toggle("Monday to Friday only", isOn: $tile.schoolDaysOnly)
                        }
                    }

                    Section("Timer") {
                        Toggle("Add a timer", isOn: Binding(
                            get: { tile.timerMinutes != nil },
                            set: { tile.timerMinutes = $0 ? 20 : nil }
                        ))
                        if let minutes = tile.timerMinutes {
                            Stepper("\(minutes) minutes", value: Binding(
                                get: { minutes },
                                set: { tile.timerMinutes = $0 }
                            ), in: 5...120, step: 5)
                        }
                    }
                }

                Section {
                    if let agreed = tile.payCents, agreed > 0 {
                        LabeledContent("Pays now", value: Money.text(agreed))
                    }
                    Toggle((tile.payCents ?? 0) > 0 ? "Ask for a different amount" : "Ask for this job to pay", isOn: $askForPay)
                    if askForPay {
                        Stepper(Money.text(askCents), value: $askCents, in: 50...5000, step: 50)
                    }
                } header: {
                    Text("Pay")
                } footer: {
                    Text("Your ask goes to Mum or Dad. The job pays from when they say yes. If they say not now, the job stays as it was.")
                }
            }
            .navigationTitle(isNew ? "New job" : (tile.title.isEmpty ? "Job" : tile.title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Add" : "Save") {
                        save()
                        dismiss()
                    }
                    .disabled(tile.title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .tint(accent)
    }

    private func save() {
        tile.title = tile.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if tile.board != .school { tile.schoolDaysOnly = false }
        let ask = askForPay ? askCents : 0
        if payOnly {
            // Only the ask changes on a parent's job.
            guard var current = store.data.tiles.first(where: { $0.id == tile.id }) else { return }
            current.payAsked = ask > 0 && ask != (current.payCents ?? 0) ? ask : nil
            store.saveTile(current)
            if let asked = current.payAsked { store.onTick?("asked for \(Money.text(asked)) for \(current.title)") }
        } else {
            store.saveTeenJob(tile, askCents: ask)
        }
    }
}

/// What she's saving for. It only tracks progress, and never spends anything.
struct SavingsGoalEditor: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    let accent: Color

    @State private var title = ""
    @State private var icon = "🎯"
    @State private var dollars = 50
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("For example New headphones", text: $title)
                    IconPickerRow(icon: $icon)
                    Stepper("Goal: \(Money.text(dollars * 100))", value: $dollars, in: 5...2000, step: 5)
                } footer: {
                    Text("Money from paid jobs counts towards it from today. Nothing is spent or taken.")
                }
                if store.data.savingsGoal != nil {
                    Section {
                        Button("Stop saving for this", role: .destructive) {
                            store.setSavingsGoal(nil)
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Savings goal")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let goal = store.data.savingsGoal {
                    title = goal.title
                    icon = goal.icon
                    dollars = max(5, goal.cents / 100)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        var goal = SavingsGoal(title: name.isEmpty ? "Something big" : name, icon: icon, cents: dollars * 100)
                        // Changing the name or amount keeps the money already counted.
                        if let old = store.data.savingsGoal { goal.startedAt = old.startedAt }
                        store.setSavingsGoal(goal)
                        dismiss()
                    }
                }
            }
        }
        .tint(accent)
    }
}

/// A plain countdown for a timed job, like study. Done ticks the job.
struct TeenTimerSheet: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    let tile: RoutineTile
    let todayKey: String
    let accent: Color
    var ticked: () -> Void

    @State private var started = Date()

    private var total: TimeInterval { TimeInterval((tile.timerMinutes ?? 20) * 60) }

    var body: some View {
        VStack(spacing: 20) {
            Text(tile.title).font(.title2.bold())
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let left = max(0, total - context.date.timeIntervalSince(started))
                ZStack {
                    Circle().stroke(accent.opacity(0.15), lineWidth: 14)
                    Circle()
                        .trim(from: 0, to: CGFloat(left / total))
                        .stroke(accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: left)
                    Text(left > 0 ? Self.clock(left) : "Time's up")
                        .font(.system(size: 40, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
                .frame(width: 200, height: 200)
            }
            HStack(spacing: 14) {
                Button("Stop") { dismiss() }
                    .buttonStyle(.bordered)
                Button("Done") {
                    if !store.isTileDone(tile.id, dateKey: todayKey) {
                        store.setTile(tile, done: true, dateKey: todayKey)
                        ticked()
                    }
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .tint(accent)
    }

    private static func clock(_ seconds: TimeInterval) -> String {
        let s = Int(seconds.rounded(.up))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
