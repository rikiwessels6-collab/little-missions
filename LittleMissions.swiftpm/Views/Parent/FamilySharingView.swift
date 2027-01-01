import SwiftUI
import CoreImage.CIFilterBuiltins

/// Link parents' phones to the child's iPad, with a QR code.
struct FamilySharingView: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @State private var confirmStop = false
    @State private var confirmNewCode = false
    @State private var confirmUseCode = false
    @State private var typedCode = ""

    var body: some View {
        List {
            statusSection
            boardsSection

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
                    TextField("Family code, like ABCD-EFGH-JKMN", text: $typedCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.title3.monospaced())
                    Button {
                        sync.join(code: typedCode)
                    } label: {
                        Label("Join", systemImage: "link")
                    }
                    .disabled(CloudSync.normalized(typedCode).count != 12 || isWorking)
                } header: {
                    Text("On a parent's phone, with a family code")
                } footer: {
                    Text("Install Little Missions from TestFlight first. Scanning either QR code with the Camera app opens Little Missions and joins by itself. Type a code here only if the iPad shows a family code.")
                }
                Section {
                    Button {
                        sync.startCodeSharing()
                    } label: {
                        Label("Use a family code instead", systemImage: "qrcode")
                    }
                    .disabled(isWorking)
                } footer: {
                    Text("A backup way to link if the share link gives trouble. The iPad shows a QR code and a short code that phones can type.")
                }

            case .child where sync.mode == .code:
                CheerSendersEditor()
                Section {
                    if let code = sync.familyCode, let url = CloudSync.joinURL(for: code) {
                        VStack(spacing: 14) {
                            QRCodeView(text: url.absoluteString)
                                .frame(width: 240, height: 240)
                            Text("Scan with a parent's iPhone camera")
                                .font(.headline)
                            Text(code)
                                .font(.system(size: 30, weight: .heavy, design: .monospaced))
                                .textSelection(.enabled)
                            Text("Or type this code on the phone, in Family sharing.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical)
                    }
                } header: {
                    Text("Family code")
                } footer: {
                    Text("Anyone with this code can see and change the board, so only share it with family. Linked phones get an alert when a job is ticked off.")
                }
                Section {
                    Button {
                        confirmNewCode = true
                    } label: {
                        Label("Make a new code", systemImage: "arrow.triangle.2.circlepath")
                    }
                    Button("Stop sharing", role: .destructive) { confirmStop = true }
                } footer: {
                    Text("A new code locks out every phone using the old one. Phones you want to keep join again with the new code.")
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
                    Button {
                        confirmUseCode = true
                    } label: {
                        Label("Show a code to type instead", systemImage: "character.textbox")
                    }
                    .disabled(isWorking)
                } footer: {
                    Text("The iPad then shows a QR code and a short family code. A phone can scan it or type the code in \"Got a family code instead?\". Phones linked now join again once.")
                }
                Section {
                    Button("Stop sharing", role: .destructive) { confirmStop = true }
                } footer: {
                    Text("Linked phones lose access. The board stays on this iPad.")
                }

            case .parent:
                Section {
                    Label("This phone is linked to \(store.settings.nameInSentence)'s board.", systemImage: "checkmark.circle.fill")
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
                    Button("Unlink this phone", role: .destructive) {
                        if sync.mode == .code { sync.stopCode() } else { sync.leave() }
                    }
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
            Button("Stop sharing", role: .destructive) {
                if sync.mode == .code { sync.stopCode() } else { sync.stopSharing() }
            }
        }
        .confirmationDialog("Make a new code? Phones using the old code stop syncing.", isPresented: $confirmNewCode, titleVisibility: .visible) {
            Button("Make a new code") { sync.startCodeSharing() }
        }
        .confirmationDialog("Switch to a family code? Phones linked now need to scan the new QR code or type the code once.",
                            isPresented: $confirmUseCode, titleVisibility: .visible) {
            Button("Switch to a family code") {
                // Ends the share link first, so old phones are told to link again
                // instead of quietly falling behind.
                sync.stopSharing()
                sync.startCodeSharing()
            }
        }
    }

    private var isWorking: Bool {
        if case .working = sync.status { return true }
        return false
    }

    /// Each child's board: when this device last sent and fetched it, or what went wrong.
    @ViewBuilder
    private var boardsSection: some View {
        if sync.role != .off {
            BoardSyncSection(rows: store.profiles.map { profile in
                BoardSyncSection.Row(id: profile.id, title: "\(profile.icon) \(profile.name.isEmpty ? "Child" : profile.name)",
                                     info: sync.recordName(forChild: profile.id).flatMap { sync.boardSync[$0] })
            })
        }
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
                    case .child where sync.mode == .code: sync.syncNow()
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

/// Each child's board on this device: when it was last sent and fetched, or what went wrong.
struct BoardSyncSection: View {
    struct Row: Identifiable {
        let id: String
        let title: String
        let info: CloudSync.BoardSync?
    }

    let rows: [Row]

    var body: some View {
        Section {
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.title).font(.headline)
                    if let problem = row.info?.problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                    Text(Self.timesText(row.info))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Each child's board on this device")
        } footer: {
            Text("Sent means this device's changes reached iCloud. Fetched means it has the family's latest copy.")
        }
    }

    static func timesText(_ info: CloudSync.BoardSync?) -> String {
        func time(_ date: Date?) -> String {
            guard let date else { return "not yet" }
            return date.formatted(date: .omitted, time: .shortened)
        }
        guard let info else { return "Not synced since the app opened" }
        return "Sent \(time(info.sent)) · Fetched \(time(info.fetched))"
    }
}

/// Screenshot check for the sync screens: the warning in parent mode and each child's board.
struct SyncDemoView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Family sync needs a look").font(.headline)
                            Text("iCloud won't let this device save. In Settings, tap the name at the top, then iCloud, and check Little Missions is switched on. Then tap Try again.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "exclamationmark.icloud.fill").foregroundStyle(.orange)
                    }
                }
                BoardSyncSection(rows: [
                    .init(id: "a", title: "⚽️ Jackson", info: CloudSync.BoardSync(
                        sent: nil, fetched: Date().addingTimeInterval(-60),
                        problem: "iCloud won't let this device save. In Settings, tap the name at the top, then iCloud, and check Little Missions is switched on. Then tap Try again.")),
                    .init(id: "b", title: "🎧 Sister", info: CloudSync.BoardSync(
                        sent: Date().addingTimeInterval(-120), fetched: Date().addingTimeInterval(-60), problem: nil)),
                ])
            }
            .navigationTitle("Family sharing")
        }
    }
}
