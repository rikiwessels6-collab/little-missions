import SwiftUI

/// Parent mode: change plans, missions, rewards and settings.
struct ParentHomeView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    /// True when shown inside another navigation stack (on a parent's phone).
    var embedded = false
    @State private var showPlayerMaker = false
    @Environment(\.palette) private var palette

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

    private var list: some View {
            List {
                if CloudSync.isAvailable {
                    Section {
                        NavigationLink {
                            FamilySharingView()
                        } label: {
                            Label("Family sharing", systemImage: "person.2.fill")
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
                    ForEach(DateKey.weekdayNames, id: \.key) { day in
                        NavigationLink {
                            PlanEditorView(target: .weekday(day.key), title: "Every \(day.name)")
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
                    Text("Each new day starts as a copy of its usual weekday plan.")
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
            .navigationTitle("Parent mode")
            .fullScreenCover(isPresented: $showPlayerMaker) {
                PlayerMakerView()
                    .environmentObject(store)
                    .environment(\.palette, palette)
            }
    }
}
