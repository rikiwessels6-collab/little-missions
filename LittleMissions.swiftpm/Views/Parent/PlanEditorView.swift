import SwiftUI

/// Edits one plan: a real date (today or tomorrow) or a usual weekday.
struct PlanEditorView: View {
    @EnvironmentObject private var store: MissionStore
    let target: PlanTarget
    let title: String

    @State private var editing: PlanItem?
    @State private var showCopy = false
    @State private var confirmReset = false

    private var items: [PlanItem] { store.items(in: target) }

    private var totalSpoons: Int {
        items.filter { $0.kind == .activity || $0.kind == .mission }.reduce(0) { $0 + $1.spoonCost }
    }

    var body: some View {
        List {
            if stackedPairs > 0 {
                Section {
                    Button {
                        addRests()
                    } label: {
                        Label("Add a rest between big-energy items", systemImage: "leaf.fill")
                    }
                } footer: {
                    Text("This plan has \(stackedPairs == 1 ? "one place" : "\(stackedPairs) places") where two big-energy items come one after the other.")
                }
            }
            Section {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    Button {
                        editing = item
                    } label: {
                        ParentPlanRow(item: item, showDone: target.isDate,
                                      stackedAfterBigItem: index > 0 && Self.isStacked(items[index - 1], item))
                    }
                    .foregroundStyle(.primary)
                }
                .onDelete { offsets in
                    let ids = Set(offsets.map { items[$0].id })
                    store.deleteItems(ids, in: target)
                }

                Button {
                    editing = PlanItem(kind: .activity, title: "", icon: "star.fill",
                                       minuteOfDay: (items.last?.minuteOfDay ?? 15 * 60) + 30)
                } label: {
                    Label("Add to this plan", systemImage: "plus.circle.fill")
                }
            } footer: {
                Text("Big-energy items planned today: \(totalSpoons) spoons. Your child has up to \(store.settings.maxSpoons) spoons at a time. Put demanding things earlier in the day, with a rest between them.")
            }

            if case .date(let key) = target {
                Section {
                    Button("Start this day again from the usual \(DateKey.dayName(for: key)) plan") {
                        confirmReset = true
                    }
                }
            } else {
                Section {
                    Button("Copy this plan to other days") { showCopy = true }
                }
            }
        }
        .navigationTitle(title)
        .sheet(item: $editing) { item in
            PlanItemEditor(item: item, isDatePlan: target.isDate) { saved in
                store.saveItem(saved, in: target)
            }
        }
        .sheet(isPresented: $showCopy) {
            if case .weekday(let key) = target {
                CopyPlanSheet(sourceKey: key)
            }
        }
        .confirmationDialog("Replace this day's plan with the usual plan?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Replace", role: .destructive) {
                if case .date(let key) = target { store.resetFromTemplate(dateKey: key) }
            }
        }
    }

    /// Two demanding things one after the other, with no rest between.
    static func isStacked(_ first: PlanItem, _ second: PlanItem) -> Bool {
        first.spoonCost >= 2 && second.spoonCost >= 2 && first.kind != .rest && second.kind != .rest
    }

    private var stackedPairs: Int {
        guard items.count > 1 else { return 0 }
        return (1..<items.count).filter { Self.isStacked(items[$0 - 1], items[$0]) }.count
    }

    private func addRests() {
        let current = items
        guard current.count > 1 else { return }
        for i in 1..<current.count where Self.isStacked(current[i - 1], current[i]) {
            let first = current[i - 1], second = current[i]
            let minute = second.minuteOfDay > first.minuteOfDay
                ? (first.minuteOfDay + second.minuteOfDay) / 2
                : second.minuteOfDay
            let rest = PlanItem(kind: .rest, title: "Quiet rest", icon: "leaf.fill", minuteOfDay: minute, restMinutes: 10)
            store.saveItem(rest, in: target)
        }
    }
}

struct ParentPlanRow: View {
    let item: PlanItem
    let showDone: Bool
    var stackedAfterBigItem: Bool = false
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            Text(item.timeText)
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            IconView(icon: item.icon, size: 22, color: palette.color(for: item.kind))
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title.isEmpty ? item.kind.label : item.title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
                if item.isChange {
                    Text("Change: \(item.changeNote.isEmpty ? "marked as different" : item.changeNote)")
                        .font(.caption)
                        .foregroundStyle(Theme.change)
                }
                if stackedAfterBigItem {
                    Label("Comes straight after another big-energy item", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
            SpoonCostBadge(cost: item.kind == .rest || item.kind == .spoonCheck ? 0 : item.spoonCost)
            if showDone && item.isDone {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        }
    }

    private var detail: String {
        switch item.kind {
        case .activity: return "Activity"
        case .mission: return "Mission"
        case .rest: return "Rest, \(item.restMinutes) minutes"
        case .spoonCheck: return "Spoon check, \(item.spoonMoment?.label ?? "Other")"
        case .jobs: return "Job board, \((item.jobPart ?? .morning).label.lowercased()) jobs"
        }
    }
}

/// Edits one plan item.
struct PlanItemEditor: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss

    @State var item: PlanItem
    let isDatePlan: Bool
    let onSave: (PlanItem) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $item.kind) {
                        ForEach(PlanItemKind.allCases) { Text($0.label).tag($0) }
                    }
                    .onChange(of: item.kind) { _, kind in
                        applyDefaults(for: kind)
                    }
                    DatePicker("Time", selection: Binding(
                        get: { TimeFormat.date(from: item.minuteOfDay) },
                        set: { item.minuteOfDay = TimeFormat.minuteOfDay(from: $0) }
                    ), displayedComponents: .hourAndMinute)
                }

                if item.kind == .mission {
                    Section("Mission") {
                        Picker("Mission", selection: $item.missionID) {
                            Text("Choose a mission").tag(UUID?.none)
                            ForEach(store.missions) { mission in
                                Text(mission.title).tag(UUID?.some(mission.id))
                            }
                        }
                        .onChange(of: item.missionID) { _, id in
                            if let mission = store.mission(id: id) {
                                item.title = mission.title
                                item.icon = mission.icon
                                item.spoonCost = mission.spoonCost
                            }
                        }
                    }
                }

                Section("What the child sees") {
                    TextField("Name, for example School", text: $item.title)
                    IconPickerRow(icon: $item.icon)
                }

                switch item.kind {
                case .jobs:
                    Section {
                        Picker("Jobs", selection: Binding(
                            get: { item.jobPart ?? .morning },
                            set: { item.jobPart = $0 }
                        )) {
                            ForEach(DayPart.allCases) { Text($0.label).tag($0) }
                        }
                        Stepper("Spoons it uses: \(item.spoonCost)", value: $item.spoonCost, in: 0...3)
                    } footer: {
                        Text("Opens that part of the job board. It ticks itself when every job there is done.")
                    }
                case .activity, .mission:
                    Section {
                        Stepper("Spoons it uses: \(item.spoonCost)", value: $item.spoonCost, in: 0...3)
                    } footer: {
                        Text("0 is easy. 3 is very tiring, like a full school day or sport.")
                    }
                case .rest:
                    Section {
                        Stepper("Rest for \(item.restMinutes) minutes", value: $item.restMinutes, in: 2...60)
                    } footer: {
                        Text("Rest is part of the plan. It is never something to earn.")
                    }
                case .spoonCheck:
                    Section("When") {
                        Picker("Moment", selection: Binding(
                            get: { item.spoonMoment ?? .other },
                            set: { item.spoonMoment = $0 }
                        )) {
                            ForEach(SpoonMoment.allCases) { Text($0.label).tag($0) }
                        }
                    }
                }

                if isDatePlan {
                    Section {
                        Toggle("This is a change from normal", isOn: $item.isChange)
                        if item.isChange {
                            TextField("What is different? For example: No swimming today", text: $item.changeNote, axis: .vertical)
                        }
                        Toggle("Done", isOn: Binding(
                            get: { item.isDone },
                            set: { item.isDone = $0; item.doneAt = $0 ? Date() : nil }
                        ))
                    } header: {
                        Text("Pre-warning")
                    } footer: {
                        Text("Changes show in orange, and on the day before, so there are no surprises.")
                    }
                }
            }
            .navigationTitle(item.title.isEmpty ? "New item" : item.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if item.title.trimmingCharacters(in: .whitespaces).isEmpty {
                            item.title = item.kind.label
                        }
                        onSave(item)
                        dismiss()
                    }
                }
            }
        }
    }

    private func applyDefaults(for kind: PlanItemKind) {
        switch kind {
        case .rest:
            if item.title.isEmpty || PlanItemKind.allCases.map(\.label).contains(item.title) { item.title = "Quiet rest" }
            item.icon = "leaf.fill"
            item.spoonCost = 0
        case .spoonCheck:
            item.title = "Spoon check"
            item.icon = "🥄"
            item.spoonCost = 0
            if item.spoonMoment == nil { item.spoonMoment = .other }
        case .jobs:
            let part = item.jobPart ?? DayPart.current()
            item.jobPart = part
            item.title = "\(part.label) jobs"
            item.icon = part.icon
        case .mission, .activity:
            break
        }
    }
}

struct CopyPlanSheet: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    let sourceKey: String
    @State private var chosen: Set<String> = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(DateKey.weekdayNames.filter { $0.key != sourceKey }, id: \.key) { day in
                    Button {
                        if chosen.contains(day.key) { chosen.remove(day.key) } else { chosen.insert(day.key) }
                    } label: {
                        HStack {
                            Text(day.name)
                            Spacer()
                            if chosen.contains(day.key) {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .navigationTitle("Copy to")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copy") {
                        store.copyTemplate(from: sourceKey, to: Array(chosen))
                        dismiss()
                    }
                    .disabled(chosen.isEmpty)
                }
            }
        }
    }
}
