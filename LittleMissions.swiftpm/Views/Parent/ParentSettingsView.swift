import SwiftUI
import PhotosUI

struct ParentSettingsView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var settings = AppSettings()
    @State private var loaded = false
    @State private var newPIN = ""
    @State private var newCheer = ""
    @State private var newIdea = ""
    @State private var badgeItem: PhotosPickerItem?
    @State private var confirmReset = false
    @State private var wallAddress = HomeScoreboardLink.address

    /// Quick picks for team cheers. Shown as plain words only.
    private let cheerPresets = ["Broncos win!", "Go Lions!", "Up the Maroons!", "What a try!", "What a goal!"]

    var body: some View {
        Form {
            Section("Child") {
                TextField("Name", text: $settings.childName)
            }

            Section {
                Picker("Theme", selection: $settings.sport) {
                    ForEach(["Sport", "Adventure", "Creative"], id: \.self) { tag in
                        Section(tag) {
                            ForEach(Sport.allCases.filter { $0.tag == tag }) { Text("\($0.ball) \($0.label)").tag($0) }
                        }
                    }
                }
                Picker("Colours", selection: $settings.colorTheme) {
                    Section("Suits \(settings.sport.label)") {
                        ForEach(settings.sport.suggestedColors) { Text($0.label).tag($0) }
                    }
                    Section("All colours") {
                        ForEach(ColorTheme.allCases.filter { !settings.sport.suggestedColors.contains($0) }) { Text($0.label).tag($0) }
                    }
                }
                Picker("Celebrations", selection: $settings.celebrationStyle) {
                    ForEach(CelebrationStyle.allCases) { Text($0.label).tag($0) }
                }
            } header: {
                Text("Look")
            } footer: {
                Text("Your child can also change these on the My stars screen.")
            }

            Section {
                ForEach(settings.teamCheers, id: \.self) { cheer in
                    Text(cheer)
                }
                .onDelete { settings.teamCheers.remove(atOffsets: $0) }
                HStack {
                    TextField("Add a cheer", text: $newCheer)
                    Button("Add") { addCheer(newCheer); newCheer = "" }
                        .buttonStyle(.borderless)
                        .disabled(newCheer.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(cheerPresets.filter { !settings.teamCheers.contains($0) }, id: \.self) { preset in
                            Button(preset) { addCheer(preset) }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                        }
                    }
                }
            } header: {
                Text("Team cheers")
            } footer: {
                Text("Shown in footy celebrations, for example after a goal.")
            }

            Section {
                HStack {
                    if let image = PhotoStore.image(settings.badgePhotoID) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 56, height: 56)
                            .clipShape(Circle())
                    }
                    PhotosPicker(selection: $badgeItem, matching: .images) {
                        Label(settings.badgePhotoID == nil ? "Add a badge photo" : "Change badge photo", systemImage: "photo")
                    }
                }
                if settings.badgePhotoID != nil {
                    Button("Remove badge photo", role: .destructive) {
                        PhotoStore.delete(settings.badgePhotoID)
                        settings.badgePhotoID = nil
                    }
                }
            } header: {
                Text("Team badge")
            } footer: {
                Text("A picture from your Photos, like a badge or your child in their jersey. It shows on the main screen and in goal celebrations. It stays on this iPad.")
            }

            Section {
                Picker("Animations", selection: $settings.effects) {
                    ForEach(EffectsLevel.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Sounds", isOn: $settings.soundsOn)
                Toggle("Vibration", isOn: $settings.hapticsOn)
                Toggle("Read it to me buttons", isOn: $settings.readAloudOn)
                Toggle("Commentator calls", isOn: $settings.commentatorOn)
                if settings.commentatorOn {
                    Toggle("Read the calls out loud", isOn: $settings.commentatorVoiceOn)
                }
            } header: {
                Text("Fun effects")
            } footer: {
                Text("Full fun has confetti. Calm keeps the gentle movements without confetti. Off has no animations. Sounds are off to start with. Commentator calls show a short line like \"Tackle 3!\" when a job is ticked.")
            }

            Section {
                Toggle("More than one child", isOn: $settings.extras.profiles)
                Toggle("Pocket money", isOn: $settings.extras.pocketMoney)
                Toggle("Photo proof", isOn: $settings.extras.photoProof)
                Toggle("Streaks and trophies", isOn: $settings.extras.trophies)
                Toggle("Kit checklists", isOn: $settings.extras.kitLists)
                Toggle("Week in review", isOn: $settings.extras.weekReview)
            } header: {
                Text("Extras")
            } footer: {
                Text("Switch off anything you don't use. Set them up under More: Children, Pocket money and Kit checklists. Photo proof is a switch on each job.")
            }

            Section {
                Toggle("Rewards need my yes", isOn: $settings.rewardApproval)
            } header: {
                Text("Reward shop")
            } footer: {
                Text("When on, your child asks for a reward and you say yes or not now, here or on your phone. Stars are only taken when you say yes.")
            }

            Section {
                Toggle("Weekend board on Saturday and Sunday", isOn: $settings.autoBoards)
            } header: {
                Text("Boards")
            } footer: {
                Text("Holidays set in the planner always use the holiday board. Turn this off to use the school board every day unless the planner says otherwise.")
            }

            Section {
                TextField("Paste the Home Scoreboard address", text: $wallAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .onChange(of: wallAddress) { _, new in
                        HomeScoreboardLink.address = new
                        HomeScoreboardLink.schedule(from: store)
                    }
                if !wallAddress.isEmpty {
                    if HomeScoreboardLink.isValid(wallAddress) {
                        Label("Stars will show on the Home Scoreboard", systemImage: "checkmark.circle")
                    } else {
                        Label("That doesn't look like the Home Scoreboard address", systemImage: "exclamationmark.triangle")
                    }
                }
            } header: {
                Text("Home Scoreboard")
            } footer: {
                Text("Shows \(settings.childName)'s stars and today's missions on the Home Scoreboard. Only the name, star count and mission count are sent.")
            }

            Section("Rest") {
                Stepper("\"I need a rest\" lasts \(settings.calmPassMinutes) minutes", value: $settings.calmPassMinutes, in: 2...30)
            }

            Section {
                Stepper("Block length: \(settings.blockMinutes) minutes", value: $settings.blockMinutes, in: 3...15)
                Stepper("Movement break: \(settings.breakMinutes) minutes", value: $settings.breakMinutes, in: 1...10)
            } header: {
                Text("Short blocks")
            } footer: {
                Text("5 to 8 minute blocks, with a movement break between them, work well for many children.")
            }

            Section("Movement break ideas") {
                ForEach(settings.movementIdeas, id: \.self) { Text($0) }
                    .onDelete { settings.movementIdeas.remove(atOffsets: $0) }
                HStack {
                    TextField("Add an idea", text: $newIdea)
                    Button("Add") {
                        let idea = newIdea.trimmingCharacters(in: .whitespaces)
                        if !idea.isEmpty { settings.movementIdeas.append(idea) }
                        newIdea = ""
                    }
                    .buttonStyle(.borderless)
                }
            }

            Section {
                if BiometricLock.isAvailable {
                    Toggle("Unlock with \(BiometricLock.name)", isOn: Binding(
                        get: { settings.faceIDLock },
                        set: { on in
                            if on {
                                BiometricLock.check(reason: "Turn on \(BiometricLock.name) for parent mode") { ok in
                                    if ok { settings.faceIDLock = true }
                                }
                            } else {
                                settings.faceIDLock = false
                            }
                        }
                    ))
                    .disabled(settings.parentPIN?.isEmpty != false)
                }
                if settings.parentPIN?.isEmpty == false {
                    Text("A PIN is set.")
                    Button("Remove PIN", role: .destructive) {
                        settings.parentPIN = nil
                        settings.faceIDLock = false
                    }
                } else {
                    SecureField("New 4-digit PIN", text: $newPIN)
                        .keyboardType(.numberPad)
                    Button("Set PIN") {
                        settings.parentPIN = newPIN
                        newPIN = ""
                    }
                    .disabled(newPIN.count != 4 || !newPIN.allSatisfy(\.isNumber))
                }
            } header: {
                Text("Parent mode")
            } footer: {
                Text(BiometricLock.isAvailable
                     ? "Parent mode always needs the lock held for 3 seconds. Set a PIN first, then \(BiometricLock.name) can open it, with the PIN as the backup. Only turn on \(BiometricLock.name) if this iPad knows a grown-up's face or finger, not your child's."
                     : "Parent mode always needs the lock held for 3 seconds. A PIN is optional.")
            }

            Section {
                Button("Start again with the starter plans", role: .destructive) { confirmReset = true }
            } footer: {
                Text("Removes all your missions, plans, stars and photos from this app.")
            }
        }
        .navigationTitle("Settings")
        .onAppear {
            if !loaded {
                settings = store.settings
                loaded = true
            }
        }
        .onChange(of: settings) { _, value in
            store.updateSettings(value)
        }
        .onChange(of: badgeItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let id = PhotoStore.save(data) {
                    PhotoStore.delete(settings.badgePhotoID)
                    settings.badgePhotoID = id
                }
                badgeItem = nil
            }
        }
        .confirmationDialog("Start again? This removes everything you have set up.", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Start again", role: .destructive) {
                store.resetEverything()
                settings = store.settings
            }
        }
    }

    private func addCheer(_ text: String) {
        let cheer = text.trimmingCharacters(in: .whitespaces)
        guard !cheer.isEmpty, !settings.teamCheers.contains(cheer) else { return }
        settings.teamCheers.append(cheer)
    }
}
