import SwiftUI
import PhotosUI

struct MissionsListView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var editing: Mission?

    var body: some View {
        List {
            Section {
                ForEach(store.missions) { mission in
                    Button {
                        editing = mission
                    } label: {
                        HStack(spacing: 12) {
                            IconView(icon: mission.icon, size: 26)
                                .frame(width: 36)
                            VStack(alignment: .leading) {
                                Text(mission.title).foregroundStyle(.primary)
                                Text(mission.style == .steps
                                     ? "\(mission.steps.count) steps"
                                     : "\(mission.blockCount) blocks")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            SpoonCostBadge(cost: mission.spoonCost)
                        }
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { store.missions[$0].id }
                    ids.forEach { store.deleteMission(id: $0) }
                }
            } footer: {
                Text("A mission is a job broken into small steps, or a task done in short timed blocks, like homework.")
            }
            Section {
                Button {
                    editing = Mission(title: "", icon: "flag.checkered", steps: [MissionStep(text: "", icon: "star.fill")])
                } label: {
                    Label("New mission", systemImage: "plus.circle.fill")
                }
            }
        }
        .navigationTitle("Missions")
        .sheet(item: $editing) { mission in
            MissionEditorView(mission: mission)
        }
    }
}

struct MissionEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State var mission: Mission
    @State private var newPhotoIDs: [String] = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Mission") {
                    TextField("Name, for example Morning routine", text: $mission.title)
                    IconPickerRow(icon: $mission.icon)
                    Stepper("Spoons it uses: \(mission.spoonCost)", value: $mission.spoonCost, in: 0...3)
                    Picker("How it runs", selection: $mission.style) {
                        ForEach(MissionStyle.allCases) { Text($0.label).tag($0) }
                    }
                }

                if mission.style == .steps {
                    Section {
                        ForEach($mission.steps) { $step in
                            StepEditorRow(step: $step) { id in newPhotoIDs.append(id) }
                        }
                        .onDelete { mission.steps.remove(atOffsets: $0) }
                        .onMove { mission.steps.move(fromOffsets: $0, toOffset: $1) }
                        Button {
                            mission.steps.append(MissionStep(text: "", icon: "star.fill"))
                        } label: {
                            Label("Add a step", systemImage: "plus")
                        }
                    } header: {
                        HStack {
                            Text("Steps")
                            Spacer()
                            EditButton().font(.caption)
                        }
                    } footer: {
                        Text("Keep each step to one thing, with clear words. For example: Put your shoes on.")
                    }
                } else {
                    Section {
                        Stepper("Number of blocks: \(mission.blockCount)", value: $mission.blockCount, in: 1...8)
                        Stepper("Minutes per block: \(mission.blockMinutes ?? store.settings.blockMinutes)",
                                value: Binding(
                                    get: { mission.blockMinutes ?? store.settings.blockMinutes },
                                    set: { mission.blockMinutes = $0 }),
                                in: 3...15)
                    } footer: {
                        Text("There is a movement break of \(store.settings.breakMinutes) minutes between blocks. Your child earns a star for each block.")
                    }
                }
            }
            .navigationTitle(mission.title.isEmpty ? "New mission" : mission.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        newPhotoIDs.forEach { PhotoStore.delete($0) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if mission.title.trimmingCharacters(in: .whitespaces).isEmpty { mission.title = "Mission" }
                        mission.steps.removeAll { $0.text.trimmingCharacters(in: .whitespaces).isEmpty && $0.photoID == nil }
                        store.saveMission(mission)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct StepEditorRow: View {
    @Binding var step: MissionStep
    let onNewPhoto: (String) -> Void
    @State private var pickerItem: PhotosPickerItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Step, for example Brush your teeth", text: $step.text, axis: .vertical)
                .font(.body.weight(.medium))
            HStack(spacing: 14) {
                IconPickerRow(icon: $step.icon)
                    .frame(maxWidth: 170)
                Divider()
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    if let image = PhotoStore.image(step.photoID) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        Label("Add photo", systemImage: "photo")
                    }
                }
                .buttonStyle(.borderless)
                if step.photoID != nil {
                    Button(role: .destructive) {
                        step.photoID = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.borderless)
                }
            }
            .font(.subheadline)
        }
        .padding(.vertical, 4)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let id = PhotoStore.save(data) {
                    step.photoID = id
                    onNewPhoto(id)
                }
                pickerItem = nil
            }
        }
    }
}
