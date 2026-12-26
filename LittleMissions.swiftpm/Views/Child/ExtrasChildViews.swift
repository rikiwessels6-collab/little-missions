import SwiftUI
import PhotosUI
import UIKit

// MARK: - Which child

/// "Hi Jackson ▾": tap to switch to another child's board.
struct ProfileSwitcher: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @State private var tap = 0
    /// A teen's board, waiting for her PIN.
    @State private var unlocking: UnlockTarget?

    struct UnlockTarget: Identifiable { let id: String }

    var body: some View {
        Menu {
            ForEach(store.profiles) { profile in
                let teen = store.isTeenBoard(profile.id)
                Button {
                    tap += 1
                    if teen {
                        // Her board opens with her PIN, so younger children can't tick her jobs.
                        unlocking = UnlockTarget(id: profile.id)
                    } else {
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { store.switchProfile(to: profile.id) }
                    }
                } label: {
                    Label("\(profile.icon) \(profile.displayName)",
                          systemImage: profile.id == store.profileID ? "checkmark" : (teen ? "lock" : "person"))
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text("\(store.activeProfile?.icon ?? "🙂") \(store.settings.greeting)")
                Image(systemName: "chevron.down.circle.fill")
            }
            .font(.title3.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        .accessibilityLabel("Showing \(store.settings.nameInSentence)'s board. Switch child.")
        .softHaptic(.selection, trigger: tap, enabled: effects.hapticsOn)
        .sheet(item: $unlocking) { target in
            TeenUnlockSheet(childID: target.id)
                .environmentObject(store)
                .presentationDetents([.medium, .large])
        }
    }
}

// MARK: - Streaks

/// The form guide: the last seven mornings as dots, and the run so far.
/// Two rest days a week never break the run, so a missed day is just a
/// rest, never a reset.
struct StreakChip: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette

    var body: some View {
        if store.extras.trophies {
            let streak = store.morningStreak
            let form = store.morningForm
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(Array(form.enumerated()), id: \.offset) { _, day in
                        FormDot(day: day, color: palette.primary)
                    }
                }
                Text(streak >= 2 ? "\(streak) great mornings. Rest days don't break it." : "Your last 7 mornings. Rest days are fine.")
                    .font(.headline)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText(streak: streak, form: form))
        }
    }

    private func accessibilityText(streak: Int, form: [GentleStreak.FormDay]) -> String {
        let played = form.filter { $0 == .played }.count
        return "\(played) of the last \(form.count) mornings done. \(streak) great mornings in your run. Rest days don't break it."
    }
}

/// One day in the form guide: a filled dot for a done morning, a soft ring
/// for a rest, a dashed ring for today.
struct FormDot: View {
    let day: GentleStreak.FormDay
    let color: Color

    var body: some View {
        ZStack {
            switch day {
            case .played:
                Circle().fill(color)
                Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
            case .rest:
                Circle().stroke(Color.secondary.opacity(0.35), lineWidth: 2)
            case .today:
                Circle().stroke(color, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
            }
        }
        .frame(width: 26, height: 26)
    }
}

// MARK: - Kit checklists

/// "Pack for training": tick each thing as it goes in the bag.
struct KitChecklistCard: View {
    let list: KitList
    let dateKey: String
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var tap = 0

    var body: some View {
        let allPacked = store.isAllPacked(list, dateKey: dateKey)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(list.icon).font(.title)
                Text(allPacked ? "\(list.name): all packed!" : "Pack your \(list.name.lowercased())")
                    .font(.title3.weight(.heavy))
                Spacer()
                if allPacked { BouncyCheck(size: 34) }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                ForEach(Array(list.items.enumerated()), id: \.offset) { index, item in
                    let packed = store.isPacked(list, item: index, dateKey: dateKey)
                    Button {
                        tap += 1
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) {
                            store.setPacked(list, item: index, packed: !packed, dateKey: dateKey)
                        }
                        if !packed { SoundCue.pop.play(effects) }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: packed ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(packed ? .green : .secondary)
                            Text(item).font(.headline)
                                .strikethrough(packed)
                                .foregroundStyle(packed ? .secondary : .primary)
                            Spacer(minLength: 0)
                        }
                        .padding(12)
                        .background(packed ? Color.green.opacity(0.12) : Theme.cardBackground,
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(SquishyButtonStyle())
                    .accessibilityLabel("\(item)\(packed ? ", packed" : "")")
                }
            }
        }
        .padding(16)
        .background(palette.highlight.opacity(0.14), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .softHaptic(.impact(weight: .light), trigger: tap, enabled: effects.hapticsOn)
    }
}

// MARK: - Photo proof

/// Takes a photo with the camera (or picks one when there's no camera).
struct ProofCameraView: UIViewControllerRepresentable {
    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    /// The camera needs its permission text, which Swift Playgrounds builds don't have.
    static var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
            && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = Self.cameraAvailable ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ProofCameraView
        init(_ parent: ProofCameraView) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.85) {
                parent.onPhoto(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

/// "Snap a photo to finish": shown before a job that needs photo proof.
struct ProofPromptView: View {
    let tile: RoutineTile
    let dateKey: String
    let finished: (Bool) -> Void
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State private var showCamera = false

    var body: some View {
        VStack(spacing: 22) {
            IconView(icon: tile.icon, size: 90)
            Text("Snap a photo of \(tile.title.lowercased())!")
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
            Text("It shows a grown-up the job is done.")
                .font(.title3)
                .foregroundStyle(.secondary)
            Button {
                showCamera = true
            } label: {
                Label("Take the photo", systemImage: "camera.fill")
            }
            .buttonStyle(BigButtonStyle(color: .blue, height: 72))
            .frame(maxWidth: 380)
            Button("Not now") { dismiss() }
                .font(.title3)
        }
        .padding(32)
        .fullScreenCover(isPresented: $showCamera) {
            ProofCameraView { data in
                guard let id = PhotoStore.saveSmall(data) else { return }
                let finishedPart = store.addProof(id, for: tile, dateKey: dateKey)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    dismiss()
                    finished(finishedPart)
                }
            }
            .ignoresSafeArea()
        }
    }
}

/// A proof photo, fetched from iCloud on a parent's phone if needed.
struct ProofThumbnail: View {
    let photoID: String
    var size: CGFloat = 44
    @State private var image: UIImage?
    @State private var showBig = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "photo").foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .background(Color.secondary.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onTapGesture { if image != nil { showBig = true } }
        .task(id: photoID) {
            var have = PhotoStore.exists(photoID)
            if !have { have = await CloudSync.shared.fetchProof(photoID) }
            if have { image = PhotoStore.image(photoID) }
        }
        .sheet(isPresented: $showBig) {
            if let image {
                Image(uiImage: image).resizable().scaledToFit().padding()
            }
        }
        .accessibilityLabel("Photo proof")
    }
}

// MARK: - Week in review

/// A short replay of the week, read out loud.
struct WeekReviewView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var shown = 0

    var body: some View {
        let w = store.weekReview
        let cards: [(String, String, String)] = [
            ("✅", "\(w.jobs)", w.jobs == 1 ? "job done" : "jobs done"),
            ("⭐️", "\(w.stars)", w.stars == 1 ? "star earned" : "stars earned"),
            ("🏅", "\(w.fullDays)", w.fullDays == 1 ? "full day" : "full days"),
            ("🦁", "\(w.braveTries)", w.braveTries == 1 ? "brave try" : "brave tries"),
            ("🔥", "\(w.morningStreak)", "great mornings")
        ]
        ScrollView {
            VStack(spacing: 22) {
                PlayerFigure(mood: .cheer, size: 140)
                Text(store.settings.trimmedName.isEmpty ? "My week" : "\(store.settings.trimmedName)'s week")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                if let best = w.bestDay {
                    Text("Best day: \(best)").font(.title2.bold()).foregroundStyle(palette.primary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14)], spacing: 14) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { index, card in
                        VStack(spacing: 6) {
                            Text(card.0).font(.system(size: 40))
                            Text(card.1).font(.system(size: 36, weight: .heavy, design: .rounded))
                            Text(card.2).font(.headline).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 150)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .scaleEffect(index < shown ? 1 : 0.6)
                        .opacity(index < shown ? 1 : 0)
                    }
                }
                if !w.trophies.isEmpty {
                    Text("Trophies: " + w.trophies.map(\.icon).joined(separator: " "))
                        .font(.title2)
                }
                Button {
                    Speaker.shared.speak(store.weekReviewSpeech())
                } label: {
                    Label("Read it to me", systemImage: "speaker.wave.2.fill")
                }
                .buttonStyle(BigButtonStyle(color: palette.primary, height: 64))
                .frame(maxWidth: 360)
                Button("Done") { Speaker.shared.stop(); dismiss() }
                    .font(.title3)
            }
            .padding(28)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.pageBackground.ignoresSafeArea())
        .onAppear {
            Speaker.shared.speak(store.weekReviewSpeech())
            for i in 0..<5 {
                DispatchQueue.main.asyncAfter(deadline: .now() + (effects.animates ? 0.25 * Double(i + 1) : 0)) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { shown = i + 1 }
                }
            }
        }
        .celebration(trigger: shown == 5 ? 1 : 0, confetti: true, star: false)
    }
}

// MARK: - Trophy cabinet

struct TrophyCabinetCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette

    var body: some View {
        let list = store.trophies
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Trophy cabinet").font(.title2.bold())
                Spacer()
                Text("\(list.filter(\.unlocked).count) of \(list.count)").font(.headline).foregroundStyle(.secondary)
            }
            StreakChip()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 12)], spacing: 12) {
                ForEach(list) { trophy in
                    VStack(spacing: 6) {
                        Text(trophy.unlocked ? trophy.icon : "🔒").font(.system(size: 40))
                            .saturation(trophy.unlocked ? 1 : 0)
                        Text(trophy.title).font(.subheadline.bold()).multilineTextAlignment(.center)
                        Text(trophy.detail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        if !trophy.unlocked {
                            ProgressView(value: trophy.progress).tint(palette.primary)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, minHeight: 150)
                    .background(trophy.unlocked ? palette.highlight.opacity(0.2) : Theme.cardBackground,
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Pocket money

struct PocketMoneyCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 16) {
            Text("💰").font(.system(size: 50))
            VStack(alignment: .leading, spacing: 4) {
                Text("Pocket money").font(.title2.bold())
                Text(Money.text(store.moneyOwedCents))
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.primary)
                    .contentTransition(.numericText())
                Text("Every star is worth \(Money.text(store.settings.centsPerStar)).")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
