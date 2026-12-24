import SwiftUI

/// Parent planner: which board each day uses, and one-off events on dates.
struct PlannerView: View {
    @EnvironmentObject private var store: MissionStore

    enum Mode: String, CaseIterable, Identifiable {
        case week = "Week"
        case month = "Month"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .week
    @State private var anchor = Date()
    @State private var editingDay: DayRef?
    @State private var showHolidays = false

    struct DayRef: Identifiable { let key: String; var id: String { key } }

    private var calendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2 // Monday
        return c
    }

    var body: some View {
        List {
            Section {
                Picker("View", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                HStack {
                    Button { move(-1) } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Earlier")
                    Spacer()
                    Text(title).font(.headline)
                    Spacer()
                    Button { move(1) } label: { Image(systemName: "chevron.right") }
                        .accessibilityLabel("Later")
                }
                .buttonStyle(.borderless)
                .padding(.vertical, 4)
            }

            switch mode {
            case .week:
                Section {
                    ForEach(weekDays, id: \.self) { date in
                        weekRow(date)
                    }
                }
            case .month:
                Section {
                    monthGrid
                        .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                } footer: {
                    legend
                }
            }

            Section {
                Button {
                    showHolidays = true
                } label: {
                    Label("Mark school holidays", systemImage: TileBoard.holiday.icon)
                }
            } footer: {
                Text("Weekdays use the school board and Saturday and Sunday the weekend board, unless you choose something else for a day. Events show as a tile on the board that day and in the bedtime preview the night before.")
            }
        }
        .navigationTitle("Planner")
        .sheet(item: $editingDay) { day in
            DayPlannerView(dateKey: day.key)
                .environmentObject(store)
        }
        .sheet(isPresented: $showHolidays) {
            HolidayRangeSheet()
                .environmentObject(store)
        }
    }

    // MARK: Week

    private var weekDays: [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: anchor)?.start ?? anchor
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    private func weekRow(_ date: Date) -> some View {
        let key = DateKey.key(for: date)
        let board = store.board(for: key)
        let events = store.events(on: key)
        return Button {
            editingDay = DayRef(key: key)
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 2) {
                    Text(date.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(date.formatted(.dateTime.day()))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(key == DateKey.today ? Color.accentColor : .primary)
                }
                .frame(width: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Label(board.label, systemImage: board.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Self.color(for: board))
                    if events.isEmpty {
                        Text("No events").font(.caption).foregroundStyle(.secondary)
                    } else {
                        ForEach(events) { event in
                            Text("\(event.icon) \(event.spokenText)")
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                        }
                    }
                }
                Spacer()
                if store.settings.alarmOn {
                    Label(TimeFormat.text(for: store.settings.wakeMinute(for: board)), systemImage: "alarm")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
        .foregroundStyle(.primary)
    }

    // MARK: Month

    private var monthDays: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: anchor) else { return [] }
        let first = interval.start
        let weekdayOfFirst = calendar.component(.weekday, from: first)
        let leading = (weekdayOfFirst - calendar.firstWeekday + 7) % 7
        let count = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        var days: [Date?] = Array(repeating: nil, count: leading)
        days += (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
        return days
    }

    private var monthGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
        let headers = ["M", "T", "W", "T", "F", "S", "S"]
        return LazyVGrid(columns: columns, spacing: 6) {
            ForEach(headers.indices, id: \.self) { i in
                Text(headers[i]).font(.caption.weight(.bold)).foregroundStyle(.secondary)
            }
            ForEach(Array(monthDays.enumerated()), id: \.offset) { _, date in
                if let date {
                    monthCell(date)
                } else {
                    Color.clear.frame(height: 56)
                }
            }
        }
    }

    private func monthCell(_ date: Date) -> some View {
        let key = DateKey.key(for: date)
        let board = store.board(for: key)
        let events = store.events(on: key)
        let isToday = key == DateKey.today
        return Button {
            editingDay = DayRef(key: key)
        } label: {
            VStack(spacing: 3) {
                Text(date.formatted(.dateTime.day()))
                    .font(.subheadline.weight(isToday ? .heavy : .semibold))
                Image(systemName: board.icon)
                    .font(.caption)
                    .foregroundStyle(Self.color(for: board))
                HStack(spacing: 2) {
                    ForEach(events.prefix(3)) { _ in
                        Circle().fill(Color.orange).frame(width: 5, height: 5)
                    }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Self.color(for: board).opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isToday ? Color.accentColor : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.primary)
        .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide).day().month(.wide))), \(board.label)\(events.isEmpty ? "" : ", \(events.count) events")")
    }

    private var legend: some View {
        HStack(spacing: 14) {
            ForEach(TileBoard.allCases) { board in
                Label(board.label, systemImage: board.icon)
                    .foregroundStyle(Self.color(for: board))
            }
            Label("Event", systemImage: "circle.fill").foregroundStyle(.orange)
        }
        .font(.caption)
    }

    // MARK: Moving

    private var title: String {
        switch mode {
        case .week:
            guard let first = weekDays.first, let last = weekDays.last else { return "" }
            return "\(first.formatted(.dateTime.day().month(.abbreviated))) to \(last.formatted(.dateTime.day().month(.abbreviated)))"
        case .month:
            return anchor.formatted(.dateTime.month(.wide).year())
        }
    }

    private func move(_ step: Int) {
        let component: Calendar.Component = mode == .week ? .weekOfYear : .month
        anchor = calendar.date(byAdding: component, value: step, to: anchor) ?? anchor
    }

    static func color(for board: TileBoard) -> Color {
        switch board {
        case .school: return .blue
        case .holiday: return .orange
        case .weekend: return .green
        }
    }
}

// MARK: - One day

struct DayPlannerView: View {
    let dateKey: String
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State private var editing: PlannerEvent?

    private var title: String {
        guard let date = DateKey.date(for: dateKey) else { return dateKey }
        return date.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Board", selection: Binding<TileBoard?>(
                        get: { store.isBoardChosen(for: dateKey) ? store.board(for: dateKey) : nil },
                        set: { store.setBoard($0, for: [dateKey]) }
                    )) {
                        Text("Automatic (\(store.automaticBoard(for: dateKey).label.lowercased()))").tag(TileBoard?.none)
                        ForEach(TileBoard.allCases) { board in
                            Label(board.label, systemImage: board.icon).tag(TileBoard?.some(board))
                        }
                    }
                    if store.settings.alarmOn {
                        LabeledContent("Wake-up alarm",
                                       value: TimeFormat.text(for: store.settings.wakeMinute(for: store.board(for: dateKey))))
                    }
                } header: {
                    Text("Kind of day")
                }

                Section {
                    ForEach(store.events(on: dateKey)) { event in
                        Button {
                            editing = event
                        } label: {
                            HStack {
                                IconView(icon: event.icon, size: 24).frame(width: 34)
                                VStack(alignment: .leading) {
                                    Text(event.title).foregroundStyle(.primary)
                                    Text([event.timeText, event.part.label(on: store.board(for: dateKey))].compactMap { $0 }.joined(separator: ", "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        let list = store.events(on: dateKey)
                        offsets.map { list[$0].id }.forEach { store.deleteEvent(id: $0) }
                    }
                    Button {
                        editing = PlannerEvent(dateKey: dateKey, title: "")
                    } label: {
                        Label("Add an event", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Text("Events")
                } footer: {
                    Text("Each event shows as a tile on the board that day, in the part of the day you pick.")
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(item: $editing) { event in
                EventEditor(event: event)
                    .environmentObject(store)
            }
        }
    }
}

struct EventEditor: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State var event: PlannerEvent

    /// Ideas for a Grand Final job.
    static let bossIdeas: [(String, String)] = [
        ("Tidy the whole room", "🧹"),
        ("Help cook dinner", "🍳"),
        ("Wash the car", "🚗"),
        ("Sort the footy kit", "🎽"),
        ("Clean out the school bag", "🎒"),
        ("Help in the garden", "🌱")
    ]

    private let presets: [(String, String, DayPart, Int?)] = [
        ("Footy training", "🏉", .afterSchool, 16 * 60),
        ("Footy game", "🏟️", .morning, 9 * 60),
        ("Swimming", "🏊", .afterSchool, 16 * 60 + 30),
        ("Dentist", "🦷", .afterSchool, 15 * 60 + 30),
        ("Doctor", "🩺", .afterSchool, 15 * 60 + 30),
        ("Party", "🎉", .afterSchool, 14 * 60),
        ("Visit family", "🏡", .afterSchool, nil)
    ]

    var body: some View {
        NavigationStack {
            Form {
                if event.title.isEmpty {
                    Section("Quick pick") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(presets, id: \.0) { preset in
                                    Button("\(preset.1) \(preset.0)") {
                                        event.title = preset.0
                                        event.icon = preset.1
                                        event.part = preset.2
                                        event.minuteOfDay = preset.3
                                    }
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                }
                            }
                        }
                    }
                }
                Section("Event") {
                    TextField("Name, for example Footy training", text: $event.title)
                    IconPickerRow(icon: $event.icon)
                    Picker("Part of the day", selection: $event.part) {
                        ForEach(DayPart.allCases) { Text($0.label(on: store.board(for: event.dateKey))).tag($0) }
                    }
                    Toggle("Has a time", isOn: Binding(
                        get: { event.minuteOfDay != nil },
                        set: { event.minuteOfDay = $0 ? (event.minuteOfDay ?? 16 * 60) : nil }
                    ))
                    if event.minuteOfDay != nil {
                        DatePicker("Time", selection: Binding(
                            get: { TimeFormat.date(from: event.minuteOfDay ?? 16 * 60) },
                            set: { event.minuteOfDay = TimeFormat.minuteOfDay(from: $0) }
                        ), displayedComponents: .hourAndMinute)
                    }
                    if store.extras.kitLists {
                        Picker("Packing list", selection: $event.kitListID) {
                            Text("None").tag(UUID?.none)
                            ForEach(store.kitLists) { Text("\($0.icon) \($0.name)").tag(UUID?.some($0.id)) }
                        }
                    }
                }
                Section {
                    Toggle("Grand Final job (double stars)", isOn: Binding(
                        get: { event.boss },
                        set: { event.isBoss = $0 ? true : nil }
                    ))
                    if event.boss {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(Self.bossIdeas, id: \.0) { idea in
                                    Button("\(idea.1) \(idea.0)") {
                                        event.title = idea.0
                                        event.icon = idea.1
                                    }
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("A bigger job now and then, like tidying the whole room. It shows as a gold tile and earns double stars.")
                }
            }
            .navigationTitle(event.title.isEmpty ? "New event" : event.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if event.title.trimmingCharacters(in: .whitespaces).isEmpty { event.title = "Event" }
                        store.saveEvent(event)
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - School holidays

struct HolidayRangeSheet: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State private var from = Date()
    @State private var to = Calendar.current.date(byAdding: .day, value: 14, to: Date()) ?? Date()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("First day", selection: $from, displayedComponents: .date)
                    DatePicker("Last day", selection: $to, in: from..., displayedComponents: .date)
                } footer: {
                    Text("Every day from the first to the last uses the holiday board, weekends included. You can still change single days after.")
                }
                Section {
                    Button("Use the usual boards again for these days", role: .destructive) {
                        store.setBoard(nil, for: keys)
                        dismiss()
                    }
                }
            }
            .navigationTitle("School holidays")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.setBoard(.holiday, for: keys)
                        dismiss()
                    }
                }
            }
        }
    }

    private var keys: [String] {
        var result: [String] = []
        var day = Calendar.current.startOfDay(for: from)
        let end = Calendar.current.startOfDay(for: max(from, to))
        while day <= end && result.count < 400 {
            result.append(DateKey.key(for: day))
            day = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? end.addingTimeInterval(86_400)
        }
        return result
    }
}
