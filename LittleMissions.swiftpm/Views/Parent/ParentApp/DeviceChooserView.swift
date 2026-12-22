import SwiftUI

/// The first thing a fresh install shows: is this the child's device or a parent's?
/// The child's device goes into guided setup, then the kids' board.
/// A parent's phone shows how to scan the family QR code, then opens the parent app.
struct DeviceChooserView: View {
    @EnvironmentObject private var store: MissionStore
    @AppStorage("device.purpose") private var purpose = ""
    @State private var settingUp = false

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                VStack(spacing: 10) {
                    Image(systemName: "star.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(Theme.star, Theme.navy)
                    Text("Welcome to Little Missions")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                    Text("Whose device is this?")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 40)

                ChooserCard(emoji: "🧒", title: "This is my child's device",
                            detail: "Their picture job board, stars and games. You set it up next in about two minutes, then link your phone.",
                            color: .orange) {
                    settingUp = true
                }

                ChooserCard(emoji: "📱", title: "I'm a parent",
                            detail: "Your parent app: see jobs ticked off live, say yes to rewards and change the board. You link it by scanning the QR code on your child's device.",
                            color: .blue) {
                    purpose = "parent"
                }

                Text("You can change this later in settings.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.pageBackground)
        .sheet(isPresented: $settingUp, onDismiss: { purpose = "child" }) {
            ChildSetupFlow(mode: .child(store.profileID), linkAfter: CloudSync.isAvailable)
                .environmentObject(store)
        }
    }
}

private struct ChooserCard: View {
    let emoji: String
    let title: String
    let detail: String
    let color: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 16) {
                Text(emoji)
                    .font(.system(size: 40))
                    .frame(width: 64, height: 64)
                    .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.title3.bold()).foregroundStyle(.primary)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.tertiary).padding(.top, 6)
            }
            .padding(18)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(SquishyButtonStyle())
        .multilineTextAlignment(.leading)
    }
}

/// A parent's view of the kids' board, with a way back.
struct KidsPreview: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HomeView()
            .overlay(alignment: .bottom) {
                Button {
                    dismiss()
                } label: {
                    Label("Back to parent app", systemImage: "chevron.backward.circle.fill")
                        .font(.headline)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.bottom, 12)
            }
    }
}
