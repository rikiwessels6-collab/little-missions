import SwiftUI
import PhotosUI

/// Parent editor for the picture job board.
struct JobBoardEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var editing: RoutineTile?
    @State private var board: TileBoard = .school
    @State private var loaded = false

    var body: some View {
        List {
            Section {
                Picker("Editing", selection: $board) {
                    ForEach(TileBoard.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                NavigationLink {
                    PlannerView()
                } label: {
                    Label("Today uses the \(store.activeBoard.label.lowercased()) board", systemImage: store.activeBoard.icon)
                }
            } footer: {
                Text("Weekdays use the school board and Saturday and Sunday the weekend board. Set holidays and other days in the planner.")
            }

            Section {
                NavigationLink {
                    RoutinePacksView(board: board)
                } label: {
                    Label("Add a routine pack", systemImage: "square.stack.3d.up.fill")
                }
            } footer: {
                Text("A whole school morning, after school or bedtime in one tap. Jobs already on the board are skipped.")
            }

            ForEach(DayPart.allCases) { part in
                Section {
                    ForEach(store.allTiles(for: part, board: board)) { tile in
                        Button {
                            editing = tile
                        } label: {
                            HStack(spacing: 12) {
                                if let image = PhotoStore.image(tile.photoID, maxPoints: 80) {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 36, height: 36)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                } else {
                                    IconView(icon: tile.icon, size: 26).frame(width: 36)
                                }
                                VStack(alignment: .leading) {
                                    Text(tile.title).foregroundStyle(.primary)
                                    let notes = [tile.schoolDaysOnly && board == .school ? "School days only" : nil,
                                                 tile.timerMinutes.map { "\($0) minute timer" },
                                                 store.mission(id: tile.missionID).map { "Opens \($0.title)" }]
                                        .compactMap { $0 }
                                    if !notes.isEmpty {
                                        Text(notes.joined(separator: " · "))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        let list = store.allTiles(for: part, board: board)
                        store.deleteTiles(offsets.map { list[$0].id })
                    }
                    .onMove { from, to in
                        store.moveTiles(in: part, board: board, from: from, to: to)
                    }
                    Button {
                        editing = RoutineTile(title: "", icon: "⭐️", part: part, board: board)
                    } label: {
                        Label("Add a \(part.label(on: board).lowercased()) job", systemImage: "plus.circle.fill")
                    }
                } header: {
                    Label(part.label(on: board), systemImage: part.icon)
                }
            }
        }
        .navigationTitle("Job board")
        .onAppear {
            if !loaded {
                board = store.activeBoard
                loaded = true
            }
        }
        .toolbar { EditButton() }
        .sheet(item: $editing) { tile in
            TileEditorView(tile: tile)
        }
    }
}

struct TileEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State var tile: RoutineTile
    @State private var pickerItem: PhotosPickerItem?
    @State private var originalPhotoID: String?
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        JobTile(tile: tile, done: false, tap: {}, undo: {})
                            .frame(width: 200)
                            .allowsHitTesting(false)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Job") {
                    TextField("Name, for example Brush teeth", text: $tile.title)
                    IconPickerRow(icon: $tile.icon)
                    Picker("Part of the day", selection: $tile.part) {
                        ForEach(DayPart.allCases) { Text($0.label(on: tile.board)).tag($0) }
                    }
                    Picker("Board", selection: $tile.board) {
                        ForEach(TileBoard.allCases) { Text($0.label).tag($0) }
                    }
                    if tile.board == .school {
                        Toggle("School days only (Monday to Friday)", isOn: $tile.schoolDaysOnly)
                    }
                    if !store.isTeen {
                        Toggle("Take a photo to finish", isOn: $tile.needsPhoto)
                    }
                }

                if store.isTeen {
                    Section {
                        Toggle("This job pays", isOn: Binding(
                            get: { (tile.payCents ?? 0) > 0 },
                            set: { tile.payCents = $0 ? max(50, tile.payAsked ?? 100) : nil }
                        ))
                        if let pay = tile.payCents, pay > 0 {
                            Stepper(Money.text(pay), value: Binding(
                                get: { pay },
                                set: { tile.payCents = $0 }
                            ), in: 50...5000, step: 50)
                        }
                        if let asked = tile.payAsked, asked > 0 {
                            HStack {
                                Text("Asked for \(Money.text(asked))").foregroundStyle(.orange)
                                Spacer()
                                Button("Agree") {
                                    tile.payCents = asked
                                    tile.payAsked = nil
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    } header: {
                        Text("Pay")
                    } footer: {
                        Text("Paid each time it's ticked, added to what you owe in Pocket money. Taking a tick back the same day takes its pay back too.")
                    }
                }

                Section {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label(tile.photoID == nil ? "Add your own photo" : "Change photo", systemImage: "photo")
                    }
                    if tile.photoID != nil {
                        Button("Remove photo", role: .destructive) {
                            if tile.photoID != originalPhotoID { PhotoStore.delete(tile.photoID) }
                            tile.photoID = nil
                        }
                    }
                } header: {
                    Text("Photo")
                } footer: {
                    Text("A photo of the real thing, like their own school bag, often works better than a drawing.")
                }

                Section {
                    Picker("When tapped", selection: $tile.missionID) {
                        Text("Just tick it off").tag(UUID?.none)
                        ForEach(store.missions) { mission in
                            Text("Open \(mission.title)").tag(UUID?.some(mission.id))
                        }
                    }
                } footer: {
                    Text("Link a mission to show the job one step at a time, or as short timed blocks. The tile ticks when the mission is finished.")
                }

                if tile.missionID == nil {
                    Section {
                        Toggle("Show a timer ring", isOn: Binding(
                            get: { tile.timerMinutes != nil },
                            set: { tile.timerMinutes = $0 ? 5 : nil }
                        ))
                        if let minutes = tile.timerMinutes {
                            Stepper("\(minutes) minute\(minutes == 1 ? "" : "s")", value: Binding(
                                get: { minutes },
                                set: { tile.timerMinutes = $0 }
                            ), in: 1...30)
                        }
                    } header: {
                        Text("Timer")
                    } footer: {
                        Text("A ring shrinks as time passes, so they can see how long is left without asking. It is a guide, never a race.")
                    }
                }
            }
            .navigationTitle(tile.title.isEmpty ? "New job" : tile.title)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if !loaded {
                    originalPhotoID = tile.photoID
                    loaded = true
                }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let id = PhotoStore.save(data) {
                        if tile.photoID != originalPhotoID { PhotoStore.delete(tile.photoID) }
                        tile.photoID = id
                    }
                    pickerItem = nil
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if tile.photoID != originalPhotoID { PhotoStore.delete(tile.photoID) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if tile.title.trimmingCharacters(in: .whitespaces).isEmpty { tile.title = "Job" }
                        if tile.missionID != nil { tile.timerMinutes = nil }
                        store.saveTile(tile)
                        dismiss()
                    }
                }
            }
        }
    }
}
