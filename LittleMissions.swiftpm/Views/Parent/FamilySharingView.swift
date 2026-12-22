import SwiftUI
import CoreImage.CIFilterBuiltins

/// Link parents' phones to the child's iPad, with a QR code.
struct FamilySharingView: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @State private var confirmStop = false

    var body: some View {
        List {
            statusSection

            switch sync.role {
            case .off:
                Section {
                    Button {
                        sync.startSharing()
                    } label: {
                        Label("Share this board with parents' phones", systemImage: "person.2.fill")
                    }
                    .disabled(isWorking)
                } header: {
                    Text("On the child's iPad")
                } footer: {
                    Text("Do this on the iPad your child uses. It makes a QR code. Each parent scans it with their iPhone camera and opens it in Little Missions.")
                }
                Section {
                    Text("Install Little Missions from TestFlight on your phone. Then scan the QR code shown on your child's iPad with the Camera app, and tap the link.")
                } header: {
                    Text("On a parent's phone")
                }

            case .child:
                CheerSendersEditor()
                Section {
                    if let url = sync.shareURL {
                        VStack(spacing: 14) {
                            QRCodeView(text: url.absoluteString)
                                .frame(width: 240, height: 240)
                            Text("Scan with a parent's iPhone camera")
                                .font(.headline)
                            ShareLink(item: url) {
                                Label("Send the link instead", systemImage: "square.and.arrow.up")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical)
                    } else {
                        HStack(spacing: 12) {
                            if isWorking { ProgressView() }
                            Text(isWorking ? "Getting the share link from iCloud…" : "There is no share link yet.")
                        }
                        if !isWorking {
                            Button {
                                sync.refreshShareLink(force: true)
                            } label: {
                                Label("Get the share link", systemImage: "arrow.clockwise")
                            }
                            Button {
                                sync.restartSharing()
                            } label: {
                                Label("Make a brand new share link", systemImage: "qrcode")
                            }
                        }
                    }
                } header: {
                    Text("Linked parents")
                } footer: {
                    Text("Anyone with this link can see and change the board, so only share it with family. Linked phones get an alert when a job is ticked off.")
                }
                Section {
                    Button("Stop sharing", role: .destructive) { confirmStop = true }
                } footer: {
                    Text("Linked phones lose access. The board stays on this iPad.")
                }

            case .parent:
                Section {
                    Label("This phone is linked to \(store.settings.childName)'s board.", systemImage: "checkmark.circle.fill")
                    if !sync.notificationsAllowed {
                        Button("Turn on tick-off alerts") {
                            Task { await sync.requestNotificationPermission() }
                        }
                    }
                } footer: {
                    Text(sync.notificationsAllowed
                         ? "You get an alert when a job is ticked off. Alerts can arrive a little late when your phone is saving battery."
                         : "If you turned alerts off before, turn them on in the Settings app under Little Missions.")
                }
                Section {
                    Button("Unlink this phone", role: .destructive) { sync.leave() }
                }
            }
        }
        .navigationTitle("Family sharing")
        .refreshable { sync.syncNow() }
        .task {
            await sync.refreshNotificationPermission()
            sync.refreshShareLink()
        }
        .confirmationDialog("Stop sharing with all linked phones?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) { sync.stopSharing() }
        }
    }

    private var isWorking: Bool {
        if case .working = sync.status { return true }
        return false
    }

    @ViewBuilder
    private var statusSection: some View {
        switch sync.status {
        case .working(let text):
            Section { HStack { ProgressView(); Text(text) } }
        case .failed(let text):
            Section {
                Label(text, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                if let detail = sync.lastErrorDetail {
                    Text(detail)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Button("Try again") {
                    switch sync.role {
                    case .off: sync.startSharing()
                    case .child: sync.shareURL == nil ? sync.refreshShareLink(force: true) : sync.syncNow()
                    case .parent: sync.syncNow()
                    }
                }
            } footer: {
                Text("If this keeps showing, take a screenshot of this screen. The grey text says exactly what iCloud replied.")
            }
        case .idle:
            if sync.role != .off, let last = sync.lastSynced {
                Section {
                    Label("Last synced \(last.formatted(date: .omitted, time: .shortened))", systemImage: "icloud.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A QR code drawn from text.
struct QRCodeView: View {
    let text: String

    var body: some View {
        if let image = Self.make(text) {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                .accessibilityLabel("QR code for the family link")
        } else {
            Image(systemName: "qrcode").font(.system(size: 120))
        }
    }

    static func make(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
