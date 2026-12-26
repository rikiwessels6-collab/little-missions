import SwiftUI

// MARK: - Children

/// Add, switch and remove children. Each has their own board, player and stars.
struct ChildrenEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var newName = ""
    @State private var removing: ChildProfile?
    private let icons = ["🙂", "😎", "🦁", "🐯", "🦊", "🐨", "🦄", "🐼", "🐸", "⚡️", "🌟", "🚀"]

    var body: some View {
        List {
            Section {
                ForEach(store.profiles) { profile in
                    HStack(spacing: 12) {
                        Menu {
                            ForEach(icons, id: \.self) { icon in
                                Button(icon) { store.setProfileIcon(icon, for: profile.id) }
                            }
                        } label: {
                            Text(profile.icon).font(.title)
                        }
                        VStack(alignment: .leading) {
                            Text(profile.displayName).font(.headline)
                            if profile.id == store.profileID {
                                Text("Showing now").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if profile.id != store.profileID {
                            Button("Show") { store.switchProfile(to: profile.id) }
                                .buttonStyle(.bordered)
                        }
                    }
                    .swipeActions {
                        if profile.id != ChildProfile.mainID {
                            Button("Remove", role: .destructive) { removing = profile }
                        }
                    }
                }
            } header: {
                Text("Children")
            } footer: {
                Text("Each child has their own job board, player, stars and rewards. The child can switch from the name at the top of the board. Change a child's name in Settings while their board is showing.")
            }
            Section("Add a child") {
                TextField("Name", text: $newName)
                Button {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    store.addProfile(name: name, icon: icons.randomElement() ?? "🙂")
                    newName = ""
                } label: {
                    Label("Add", systemImage: "person.badge.plus")
                }
                .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Children")
        .confirmationDialog("Remove \(removing?.name ?? "this child") and their board from this device?",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let id = removing?.id { store.removeProfile(id) }
                removing = nil
            }
        }
    }
}

// MARK: - Pocket money

struct PocketMoneyEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var confirmRestart = false

    var body: some View {
        List {
            if store.isTeen {
                Section {
                    Text("In teen mode, money comes from paid jobs and paid extra jobs, not from every star.")
                        .foregroundStyle(.secondary)
                }
            } else {
            Section {
                Stepper("Each star: \(Money.text(store.settings.centsPerStar))",
                        value: Binding(get: { store.settings.centsPerStar },
                                       set: { store.setCentsPerStar($0) }),
                        in: 0...200, step: 5)
            } footer: {
                Text("Stars \(store.settings.nameInSentence) earns turn into pocket money at this rate. Swapping stars in the reward shop doesn't change it. Set it to $0.00 to hide pocket money.")
            }
            }
            Section(store.settings.parentName) {
                LabeledContent("Earned", value: Money.text(store.moneyEarnedCents))
                LabeledContent("Paid", value: Money.text(store.moneyPaidCents))
                LabeledContent("To pay", value: Money.text(store.moneyOwedCents))
                    .font(.headline)
                Button {
                    store.payMoney(store.moneyOwedCents)
                } label: {
                    Label("Mark \(Money.text(store.moneyOwedCents)) as paid", systemImage: "checkmark.circle.fill")
                }
                .disabled(store.moneyOwedCents == 0)
            }
            if store.isTeen && !store.recentMoney.isEmpty {
                Section("Earned lately") {
                    ForEach(store.recentMoney) { event in
                        LabeledContent("\(event.reason), \(event.date.formatted(.dateTime.weekday(.abbreviated).day()))",
                                       value: Money.text(event.cents))
                    }
                }
            }
            if !store.data.moneyPaid.isEmpty {
                Section("Paid") {
                    ForEach(store.data.moneyPaid.sorted { $0.date > $1.date }) { payment in
                        LabeledContent(payment.date.formatted(date: .abbreviated, time: .omitted), value: Money.text(payment.cents))
                    }
                }
            }
            Section {
                Button("Start counting again from today", role: .destructive) { confirmRestart = true }
            }
        }
        .navigationTitle("Pocket money")
        .confirmationDialog("Start again from today? Nothing will be owed.", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("Start again", role: .destructive) { store.restartMoney() }
        }
    }
}

// MARK: - Kit checklists

struct KitListsEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var editing: KitList?

    var body: some View {
        List {
            Section {
                ForEach(store.kitLists) { list in
                    Button {
                        editing = list
                    } label: {
                        HStack {
                            Text(list.icon).font(.title2)
                            VStack(alignment: .leading) {
                                Text(list.name).font(.headline).foregroundStyle(.primary)
                                Text(daysText(list)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets { store.deleteKitList(store.kitLists[index].id) }
                }
                Button {
                    editing = KitList(name: "", icon: "🎒", items: [])
                } label: {
                    Label("New packing list", systemImage: "plus")
                }
            } footer: {
                Text("A list shows on the board on its days, or on a day with a planner event that uses it (pick it when you add the event). Tomorrow's preview reminds your child to pack the night before.")
            }
        }
        .navigationTitle("Kit checklists")
        .sheet(item: $editing) { list in
            KitListEditor(list: list).environmentObject(store)
        }
    }

    private func daysText(_ list: KitList) -> String {
        if list.weekdays.isEmpty { return "With planner events" }
        let names = DateKey.weekdayNames.filter { list.weekdays.contains(Int($0.key) ?? 0) }.map(\.name)
        return "Every " + names.joined(separator: ", ")
    }
}

struct KitListEditor: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State var list: KitList
    @State private var newItem = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("List") {
                    TextField("Name, for example Training kit", text: $list.name)
                    IconPickerRow(icon: $list.icon)
                    Picker("Part of the day", selection: $list.part) {
                        ForEach(DayPart.allCases) { Text($0.label).tag($0) }
                    }
                }
                Section("Things to pack") {
                    ForEach(list.items, id: \.self) { Text($0) }
                        .onDelete { list.items.remove(atOffsets: $0) }
                    HStack {
                        TextField("Add something", text: $newItem)
                        Button("Add") {
                            let item = newItem.trimmingCharacters(in: .whitespaces)
                            if !item.isEmpty { list.items.append(item) }
                            newItem = ""
                        }
                        .buttonStyle(.borderless)
                    }
                }
                Section {
                    ForEach(DateKey.weekdayNames, id: \.key) { day in
                        let number = Int(day.key) ?? 0
                        Toggle(day.name, isOn: Binding(
                            get: { list.weekdays.contains(number) },
                            set: { on in
                                list.weekdays.removeAll { $0 == number }
                                if on { list.weekdays.append(number) }
                            }
                        ))
                    }
                } header: {
                    Text("Every week on")
                } footer: {
                    Text("Leave these off to show the list only with planner events.")
                }
            }
            .navigationTitle(list.name.isEmpty ? "New list" : list.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.saveKitList(list)
                        dismiss()
                    }
                    .disabled(list.name.trimmingCharacters(in: .whitespaces).isEmpty || list.items.isEmpty)
                }
            }
        }
    }
}
