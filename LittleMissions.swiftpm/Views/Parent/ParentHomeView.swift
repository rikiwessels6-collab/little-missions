import SwiftUI

/// Parent mode: change plans, missions, rewards and settings.
struct ParentHomeView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    /// True when shown inside another navigation stack (on a parent's phone).
    var embedded = false
    @State private var showPlayerMaker = false
    @State private var shortcut: Shortcut?
    @State private var setupTarget: SetupTarget?
    @State private var confirmParentDevice = false
    @Environment(\.palette) private var palette
    @ObservedObject private var sync = CloudSync.shared

    var body: some View {
        if embedded {
            list
        } else {
            NavigationStack {
                list
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { dismiss() }
                        }
                    }
            }
        }
    }

    /// The main parent screen: the three things parents do most, anything
    /// waiting for them, and everything else under More.
    private var list: some View {
        List {
            // Family sync isn't working on this device: say so here, where a grown-up looks.
            if sync.role != .off, case .failed(let text) = sync.status {
                Section {
                    Button { shortcut = .family } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Family sync needs a look").font(.headline)
                                Text(text).font(.footnote).foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "exclamationmark.icloud.fill").foregroundStyle(.orange)
                        }
                    }
                }
            }
            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    bigLink("Edit board", icon: "square.grid.2x2.fill", color: palette.primary, to: .board)
                    bigLink("Rewards", icon: "gift.fill", color: .orange, to: .rewards)
                    Button {
                        setupTarget = SetupTarget(mode: .child(store.profileID))
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: "wand.and.stars").font(.system(size: 34, weight: .semibold))
                            Text("Guided setup").font(.title3.bold())
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(SquishyButtonStyle())
                    if CloudSync.isAvailable {
                        bigLink("Family", icon: "person.2.fill", color: .blue, to: .family)
                    }
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
                .listRowBackground(Color.clear)
            }

            if !store.claimsToApprove.isEmpty || !store.claimsToGive.isEmpty || !store.data.payAsks.isEmpty {
                Section("Waiting for you") {
                    ForEach(store.data.payAsks) { tile in
                        PayAskRow(childID: store.profileID, name: store.settings.parentName, tile: tile, showName: true)
                    }
                    ForEach(store.claimsToApprove) { claim in
                        ClaimApprovalRow(claim: claim)
                    }
                    if !store.claimsToGive.isEmpty {
                        NavigationLink { RewardsEditorView() } label: {
                            Label("\(store.claimsToGive.count) reward\(store.claimsToGive.count == 1 ? "" : "s") to give", systemImage: "gift.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }
            }

            Section {
                Label("Today: \(store.activeBoard.label)", systemImage: store.activeBoard.icon)
                Label("\(store.starTotal) \(store.isTeen ? "points" : "stars") to spend", systemImage: "star.fill")
                NavigationLink { TeenSettingsView() } label: {
                    Label(store.isTeen ? "Teen mode is on" : "Teen mode", systemImage: "person.crop.circle.badge.checkmark")
                }
            } footer: {
                Text(store.isTeen ? "Pay, PIN, colour and privileges for \(store.settings.nameInSentence)'s grown-up board." : "A grown-up board for an older child, around 12 and up.")
            }

            Section {
                NavigationLink {
                    moreList
                } label: {
                    Label("More", systemImage: "ellipsis.circle.fill")
                }
            } footer: {
                Text("Planner and holidays, wake-up alarm, plans, missions, voice and settings.")
            }
        }
        .navigationTitle("Parent mode")
        .navigationDestination(item: $shortcut) { place in
            switch place {
            case .board: JobBoardEditorView()
            case .rewards: RewardsEditorView()
            case .family: FamilySharingView()
            }
        }
        .sheet(item: $setupTarget) { target in
            ChildSetupFlow(mode: target.mode)
                .environmentObject(store)
        }
        .fullScreenCover(isPresented: $showPlayerMaker) {
            PlayerMakerView()
                .environmentObject(store)
                .environment(\.palette, palette)
        }
    }

    enum Shortcut: Hashable { case board, rewards, family }

    private func bigLink(_ title: String, icon: String, color: Color, to place: Shortcut) -> some View {
        Button {
            shortcut = place
        } label: {
            VStack(spacing: 10) {
                Image(systemName: icon).font(.system(size: 34, weight: .semibold))
                Text(title).font(.title3.bold())
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(SquishyButtonStyle())
    }

    private var moreList: some View {
            List {
                Section {
                    if store.extras.profiles {
                        NavigationLink { ChildrenEditorView() } label: {
                            Label("Children", systemImage: "person.2.crop.square.stack.fill")
                        }
                    }
                    if store.extras.pocketMoney {
                        NavigationLink { PocketMoneyEditorView() } label: {
                            Label("Pocket money", systemImage: "dollarsign.circle.fill")
                        }
                    }
                    if store.extras.kitLists {
                        NavigationLink { KitListsEditorView() } label: {
                            Label("Kit checklists", systemImage: "bag.fill")
                        }
                    }
                } header: {
                    Text("Extras")
                }

                if CloudSync.isAvailable {
                    Section {
                        NavigationLink {
                            FamilySharingView()
                        } label: {
                            Label("Family sharing", systemImage: "person.2.fill")
                        }
                        if CloudSync.shared.role == .off {
                            Button {
                                confirmParentDevice = true
                            } label: {
                                Label("Make this a parent device instead", systemImage: "arrow.left.arrow.right")
                            }
                        }
                    } footer: {
                        Text("Link parents' phones so you can change jobs from your phone and get an alert when a job is ticked off.")
                    }
                }

                Section {
                    NavigationLink {
                        JobBoardEditorView()
                    } label: {
                        Label("Job board", systemImage: "square.grid.2x2.fill")
                    }
                    NavigationLink {
                        PlannerView()
                    } label: {
                        Label("Planner: holidays and events", systemImage: "calendar.day.timeline.left")
                    }
                    NavigationLink {
                        MorningSettingsView()
                    } label: {
                        Label("Wake-up alarm and morning briefing", systemImage: "alarm.fill")
                    }
                    Button {
                        showPlayerMaker = true
                    } label: {
                        Label("Make your player", systemImage: "figure.rugby")
                    }
                } footer: {
                    Text("The picture tiles your child taps when a job is done, which board each day uses, events like footy training, and the morning wake-up.")
                }

                Section {
                    NavigationLink {
                        PlanEditorView(target: .date(DateKey.today), title: "Today (\(DateKey.dayName(for: DateKey.today)))")
                    } label: {
                        Label("Today's plan", systemImage: "calendar")
                    }
                    NavigationLink {
                        PlanEditorView(target: .date(DateKey.tomorrow), title: "Tomorrow (\(DateKey.dayName(for: DateKey.tomorrow)))")
                    } label: {
                        Label("Tomorrow's plan", systemImage: "calendar.badge.clock")
                    }
                } header: {
                    Text("Plans")
                } footer: {
                    Text("Changes you make here only affect that day. Turn on \"This is a change\" on an item to warn your child ahead of time.")
                }

                Section {
                    ForEach(DateKey.usualPlanNames, id: \.key) { day in
                        NavigationLink {
                            PlanEditorView(target: .weekday(day.key),
                                           title: day.key == AppData.holidayPlanKey ? "Holiday days" : "Every \(day.name)")
                        } label: {
                            HStack {
                                Text(day.name)
                                Spacer()
                                Text("\(store.templateItems(for: day.key).count) items")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Usual week")
                } footer: {
                    Text("Each new day starts as a copy of its usual weekday plan. Days marked as holidays in the planner use the Holidays plan instead, so school never shows on a holiday.")
                }

                Section("Missions and rewards") {
                    NavigationLink {
                        MissionsListView()
                    } label: {
                        Label("Missions", systemImage: "flag.checkered")
                    }
                    NavigationLink {
                        RewardsEditorView()
                    } label: {
                        HStack {
                            Label("Rewards and stars", systemImage: "star.fill")
                            Spacer()
                            if !store.claimsToGive.isEmpty {
                                Text("\(store.claimsToGive.count) to give")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }

                Section("Feelings") {
                    NavigationLink {
                        FeelingsAndBraveView()
                    } label: {
                        Label("Feelings and brave tries", systemImage: "face.smiling")
                    }
                }

                Section {
                    NavigationLink {
                        SendCheerView()
                    } label: {
                        Label("Send a cheer", systemImage: "heart.text.square.fill")
                    }
                    if !CloudSync.isAvailable {
                        NavigationLink {
                            Form { CheerSendersEditor() }.navigationTitle("Who can send cheers")
                        } label: {
                            Label("Who can send cheers", systemImage: "person.crop.circle.badge.checkmark")
                        }
                    }
                } header: {
                    Text("Cheers from home")
                } footer: {
                    Text("A short kind note that pops up on the board.")
                }

                Section {
                    NavigationLink {
                        VoiceSettingsView()
                    } label: {
                        Label("Voice", systemImage: "waveform")
                    }
                    NavigationLink {
                        ParentSettingsView()
                    } label: {
                        Label("Settings", systemImage: "gearshape.fill")
                    }
                }
            }
            .navigationTitle("More")
            .confirmationDialog("Make this a parent device?", isPresented: $confirmParentDevice, titleVisibility: .visible) {
                Button("Make it a parent device", role: .destructive) {
                    UserDefaults.standard.set("parent", forKey: "device.purpose")
                    dismiss()
                }
            } message: {
                Text("This device stops showing the kids' board and opens the parent app once you scan your family's QR code. Stars and ticks already on it are added to the family board when it links.")
            }
    }
}
