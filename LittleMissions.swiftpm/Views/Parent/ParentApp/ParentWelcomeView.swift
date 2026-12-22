import SwiftUI

/// What an iPhone shows before it is linked: how to make it a parent phone.
/// A phone for a child can skip this and go to the job board.
struct ParentWelcomeView: View {
    @ObservedObject private var sync = CloudSync.shared
    @AppStorage("device.purpose") private var purpose = ""
    @State private var typedCode = ""
    @Environment(\.palette) private var palette

    private var isWorking: Bool {
        if case .working = sync.status { return true }
        return false
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 26) {
                    VStack(spacing: 12) {
                        Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                            .font(.system(size: 54, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 104, height: 104)
                            .background(palette.primary.gradient, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .shadow(color: palette.primary.opacity(0.35), radius: 16, y: 8)
                        Text("Link your parent app")
                            .font(.largeTitle.bold())
                        Text("See every job ticked off as it happens, say yes to rewards and send cheers, all from here.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)

                    VStack(alignment: .leading, spacing: 16) {
                        WelcomeStep(number: 1, text: "On your child's iPad, open parent mode, then Family sharing.")
                        WelcomeStep(number: 2, text: "Point this iPhone's Camera at the QR code on the iPad.")
                        WelcomeStep(number: 3, text: "Tap the link and choose Little Missions. This phone switches to the parent app and stays that way.")
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                    if isWorking {
                        ProgressView("Linking with the iPad")
                    }
                    if case .failed(let text) = sync.status {
                        Label(text, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Got a family code instead?").font(.headline)
                        HStack {
                            TextField("ABCD-EFGH-JKMN", text: $typedCode)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .font(.title3.monospaced())
                                .padding(12)
                                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            Button("Join") { sync.join(code: typedCode) }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .disabled(CloudSync.normalized(typedCode).count != 12 || isWorking)
                        }
                    }

                    Button {
                        purpose = ""
                    } label: {
                        Label("Back to \"Whose device is this?\"", systemImage: "chevron.backward")
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(.top, 8)
                }
                .padding(24)
            }
            .background(Theme.pageBackground)
        }
    }
}

private struct WelcomeStep: View {
    let number: Int
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(palette.primary, in: Circle())
            Text(text).font(.body)
            Spacer(minLength: 0)
        }
    }
}
