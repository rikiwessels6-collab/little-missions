import SwiftUI

/// Needs you tab: rewards to say yes to, rewards to hand over, and today's photos.
struct ParentInboxView: View {
    let family: FamilySnapshot

    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.palette) private var palette

    var body: some View {
        NavigationStack {
            List {
                if family.approvals.isEmpty && family.toGive.isEmpty && family.payAsks.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 44))
                                .foregroundStyle(.green)
                            Text("All caught up").font(.title3.bold())
                            Text("When a reward needs your yes, or is ready to give, it shows up here and on your lock screen.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    }
                }

                if !family.payAsks.isEmpty {
                    Section {
                        ForEach(family.payAsks, id: \.tile.id) { item in
                            PayAskRow(childID: item.childID, name: item.name, tile: item.tile,
                                      showName: family.hasManyChildren)
                        }
                    } header: {
                        Text("Pay asks")
                    } footer: {
                        Text("Yes means the job pays this much each time it's done, from now on. Not now leaves the job as it was.")
                    }
                }

                if !family.approvals.isEmpty {
                    Section {
                        ForEach(family.approvals, id: \.claim.id) { item in
                            ApprovalCard(childID: item.childID, name: item.name, claim: item.claim,
                                         showName: family.hasManyChildren)
                        }
                    } header: {
                        Text("Say yes or not now")
                    } footer: {
                        Text("Yes takes the stars and the reward moves to To give. Not now gives nothing back because no stars were taken.")
                    }
                }

                if !family.toGive.isEmpty {
                    Section("To give") {
                        ForEach(family.toGive, id: \.claim.id) { item in
                            HStack(spacing: 12) {
                                IconView(icon: item.claim.icon, size: 26).frame(width: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.claim.title).font(.headline)
                                    Text(subtitle(name: item.name, claim: item.claim))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Given") {
                                    store.focus(on: item.childID)
                                    withAnimation { store.markClaimGiven(item.claim.id) }
                                    sync.syncNow()
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Give stars back") {
                                    store.focus(on: item.childID)
                                    store.refundClaim(item.claim.id)
                                    sync.syncNow()
                                }
                                .tint(.orange)
                            }
                        }
                    }
                }

                if !family.proofs.isEmpty {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(family.proofs, id: \.photoID) { proof in
                                    VStack(alignment: .leading, spacing: 6) {
                                        ProofThumbnail(photoID: proof.photoID, size: 110)
                                        Text(proof.tile.title).font(.caption.weight(.semibold)).lineLimit(1)
                                        if family.hasManyChildren {
                                            Text(proof.name).font(.caption2).foregroundStyle(.secondary)
                                        }
                                    }
                                    .frame(width: 110)
                                }
                            }
                            .padding(.vertical, 6)
                        }
                    } header: {
                        Text("Photos today")
                    } footer: {
                        Text("Tap a photo to see it bigger. To undo a job, untick it on the child's page in Today.")
                    }
                }
            }
            .navigationTitle("Needs you")
            .refreshable { sync.syncNow() }
        }
    }

    private func subtitle(name: String, claim: RewardClaim) -> String {
        let when = claim.date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        return family.hasManyChildren ? "\(name), \(claim.cost) stars, \(when)" : "\(claim.cost) stars, \(when)"
    }
}

/// A reward the child asked for, with big Yes and Not now buttons.
struct ApprovalCard: View {
    let childID: String
    let name: String
    let claim: RewardClaim
    var showName: Bool

    @EnvironmentObject private var store: MissionStore

    private var starsInJar: Int { store.storedData(for: childID)?.starTotal ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconView(icon: claim.icon, size: 30)
                    .frame(width: 48, height: 48)
                    .background(Color.pink.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(claim.title).font(.headline)
                    Text("\(showName ? name + " asked, " : "Asked ")\(claim.date.formatted(.dateTime.weekday(.wide).hour().minute()))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(claim.cost) stars. \(starsInJar) in the jar.")
                        .font(.caption)
                        .foregroundStyle(starsInJar < claim.cost ? .orange : .secondary)
                }
            }
            HStack(spacing: 10) {
                Button {
                    store.focus(on: childID)
                    withAnimation { store.declineClaim(claim.id) }
                    CloudSync.shared.syncNow()
                } label: {
                    Text("Not now").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button {
                    store.focus(on: childID)
                    withAnimation { store.approveClaim(claim.id) }
                    CloudSync.shared.syncNow()
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                } label: {
                    Text("Yes").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(starsInJar < claim.cost)
            }
            .controlSize(.large)
        }
        .padding(.vertical, 6)
    }
}
