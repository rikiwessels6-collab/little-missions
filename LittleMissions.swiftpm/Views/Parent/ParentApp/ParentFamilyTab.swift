import SwiftUI

/// Family tab: cheers, pocket money, the week, and how this phone is linked.
struct ParentFamilyTab: View {
    let family: FamilySnapshot

    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.palette) private var palette
    @AppStorage("parent.senderName") private var senderName = ""
    @State private var showWeek = false
    @State private var showKids = false
    @State private var confirmSwitch = false
    @AppStorage("device.purpose") private var purpose = ""

    var body: some View {
        NavigationStack {
            List {
                ParentChildPicker()

                Section("Cheer them on") {
                    NavigationLink { SendCheerView() } label: {
                        PlanLinkLabel(title: "Send a cheer", detail: "A note that pops up on \(store.settings.nameInSentence)'s board",
                                      symbol: "heart.text.square.fill", color: .red)
                    }
                    if store.settings.extras.weekReview {
                        Button { showWeek = true } label: {
                            PlanLinkLabel(title: "\(store.settings.parentName)'s week", detail: "Jobs, stars, full days and brave tries",
                                          symbol: "chart.bar.fill", color: .purple)
                        }
                        .foregroundStyle(.primary)
                    }
                    NavigationLink { FeelingsAndBraveView() } label: {
                        PlanLinkLabel(title: "Brave tries and feelings", detail: "What \(store.settings.nameInSentence) shared",
                                      symbol: "bolt.heart.fill", color: .orange)
                    }
                }

                if store.settings.extras.pocketMoney {
                    Section {
                        NavigationLink { PocketMoneyEditorView() } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "dollarsign.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.green)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Pocket money")
                                    Text(store.settings.centsPerStar > 0
                                         ? "\(Money.text(store.settings.centsPerStar)) a star"
                                         : "Off. Set a rate to turn stars into money.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if store.settings.centsPerStar > 0 {
                                    VStack(alignment: .trailing, spacing: 1) {
                                        Text(Money.text(store.moneyOwedCents)).font(.headline.monospacedDigit())
                                        Text("to pay").font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text("Money")
                    } footer: {
                        if family.hasManyChildren {
                            Text(moneyLine)
                        }
                    }
                }

                Section {
                    if store.cheerSenders.isEmpty {
                        Text("Add your family's names on the child's device (parent mode, Family sharing) to choose who this phone is.")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("This phone is", selection: $senderName) {
                            Text("Not set").tag("")
                            ForEach(store.cheerSenders, id: \.self) { Text($0).tag($0) }
                        }
                    }
                    NavigationLink { FamilySharingView() } label: {
                        Label("Family sharing and alerts", systemImage: "person.2.fill")
                    }
                    if store.settings.extras.profiles {
                        NavigationLink { ChildrenEditorView() } label: {
                            Label("Children", systemImage: "figure.2.and.child.holdinghands")
                        }
                    }
                    Button { showKids = true } label: {
                        Label("See the kids' board", systemImage: "rectangle.on.rectangle")
                    }
                    if !sync.notificationsAllowed {
                        Button {
                            Task { await sync.requestNotificationPermission() }
                        } label: {
                            Label("Turn on alerts for ticks and rewards", systemImage: "bell.badge.fill")
                        }
                    }
                } header: {
                    Text("This phone")
                } footer: {
                    Text("Cheers and bonus stars sent from this phone use this name.")
                }

                Section {
                    NavigationLink { ParentHomeView(embedded: true) } label: {
                        Label("All settings", systemImage: "gearshape.fill")
                    }
                    Button(role: .destructive) { confirmSwitch = true } label: {
                        Label("Use this as a child's device instead", systemImage: "arrow.left.arrow.right")
                    }
                } footer: {
                    SyncStatusLine()
                        .padding(.top, 6)
                }
            }
            .navigationTitle("Family")
            .refreshable { sync.syncNow() }
            .task { await sync.refreshNotificationPermission() }
            .fullScreenCover(isPresented: $showKids) {
                KidsPreview().environmentObject(store)
            }
            .confirmationDialog("Use this as a child's device?", isPresented: $confirmSwitch, titleVisibility: .visible) {
                Button("Unlink and switch", role: .destructive) {
                    purpose = "child"
                    if sync.mode == .code { sync.stopCode() } else { sync.leave() }
                }
            } message: {
                Text("This phone stops being a parent phone and opens the kids' board. To be a parent phone again, scan the QR code again.")
            }
            .sheet(isPresented: $showWeek) {
                NavigationStack {
                    WeekReviewView()
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { showWeek = false }
                            }
                        }
                }
            }
        }
    }

    private var moneyLine: String {
        family.children.compactMap { child in
            child.moneyOwedCents.map { "\(child.name): \(Money.text($0))" }
        }.joined(separator: ", ")
    }
}
