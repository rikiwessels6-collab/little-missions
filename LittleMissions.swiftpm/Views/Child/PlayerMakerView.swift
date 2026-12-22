import SwiftUI

/// "Make your player": build a cartoon player that looks like you.
struct PlayerMakerView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.effects) private var effects

    @State private var look = PlayerLook()
    @State private var loaded = false
    @State private var showBack = false
    @State private var poseIndex = 0
    @State private var tap = 0

    private let poses: [PlayerAvatarView.Pose] = [.wave, .cheer, .dance, .kick, .idle]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    preview
                    group("Skin") { swatches(PlayerLook.skinTones, selection: $look.skin) }
                    group("Face") {
                        Picker("Face", selection: $look.face) {
                            ForEach(PlayerLook.FaceShape.allCases) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    group("Hair") {
                        chips(PlayerLook.HairStyle.allCases, label: \.label, selection: $look.hairStyle)
                        swatches(PlayerLook.hairColors, selection: $look.hairColor)
                    }
                    group("Eyes") {
                        swatches(PlayerLook.eyeColors, selection: $look.eyeColor)
                        HStack {
                            Toggle("Freckles", isOn: $look.freckles)
                            Toggle("Glasses", isOn: $look.glasses)
                        }
                        .toggleStyle(.button)
                        .font(.headline)
                    }
                    group("Clothes") {
                        chips(PlayerLook.Outfit.allCases, label: \.label, selection: $look.outfit)
                        chips(PlayerLook.Hat.allCases, label: \.label, selection: $look.hat)
                    }
                    group("Footy jumper") {
                        Text("Main colour").font(.subheadline).foregroundStyle(.secondary)
                        swatches(PlayerLook.jerseyColors, selection: $look.jerseyMain)
                        Text("Chevron colour").font(.subheadline).foregroundStyle(.secondary)
                        swatches(PlayerLook.jerseyColors, selection: $look.jerseyTrim)
                        Text("Band colour").font(.subheadline).foregroundStyle(.secondary)
                        swatches(PlayerLook.jerseyColors, selection: $look.jerseyAccent)
                        Stepper("Number \(look.number)", value: $look.number, in: 1...99)
                            .font(.headline)
                        TextField("Name on the back", text: Binding(
                            get: { look.backName },
                            set: { look.backName = String($0.uppercased().prefix(12)) }
                        ))
                        .textFieldStyle(.roundedBorder)
                        .font(.title3.weight(.bold))
                        .onSubmit { showBack = true }
                    }
                    group("Gear") { gear }
                }
                .padding()
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.pageBackground)
            .navigationTitle("Make your player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var s = store.settings
                        s.avatar = look
                        store.updateSettings(s)
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                if !loaded {
                    if let saved = store.settings.avatar {
                        look = saved
                    } else {
                        look.backName = String(store.settings.childName.uppercased().prefix(12))
                    }
                    loaded = true
                }
            }
            .softHaptic(.impact(weight: .light), trigger: tap, enabled: effects.hapticsOn)
            .onChange(of: look) { _, _ in tap += 1 }
        }
    }

    // MARK: Preview

    private var preview: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [look.main.opacity(0.25), look.trim.opacity(0.25)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 260, height: 260)
                if showBack {
                    JerseyBackView(look: look, size: 200)
                        .transition(.scale.combined(with: .opacity))
                } else {
                    PlayerAvatarView(look: look.wearingOnlyUnlocked(starsEarned: store.starsEarned),
                                     size: 220, pose: poses[poseIndex])
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .onTapGesture {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    if showBack { showBack = false } else { poseIndex = (poseIndex + 1) % poses.count }
                }
            }
            .accessibilityHint("Tap to see another move")
            Picker("View", selection: $showBack.animation(.spring(response: 0.4, dampingFraction: 0.75))) {
                Text("Front").tag(false)
                Text("Back").tag(true)
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 260)
            Text("Tap your player to see a move.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Gear

    private var gear: some View {
        VStack(spacing: 10) {
            ForEach(PlayerLook.Gear.allCases) { item in
                let unlocked = store.starsEarned >= item.stars
                HStack(spacing: 12) {
                    Text(unlocked ? item.icon : "🔒").font(.title)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.label).font(.headline)
                        Text(unlocked ? "Unlocked!" : "Unlocks at \(item.stars) stars")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle(item.label, isOn: Binding(
                        get: { look.isWearing(item) && unlocked },
                        set: { look.setWearing(item, $0) }
                    ))
                    .labelsHidden()
                    .disabled(!unlocked)
                }
            }
        }
    }

    // MARK: Pieces

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.bold())
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func swatches(_ colors: [Color], selection: Binding<Int>) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 10)], spacing: 10) {
            ForEach(colors.indices, id: \.self) { index in
                let selected = selection.wrappedValue == index
                Button {
                    selection.wrappedValue = index
                } label: {
                    Circle()
                        .fill(colors[index])
                        .frame(width: 48, height: 48)
                        .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 1))
                        .overlay(Circle().stroke(Color.primary, lineWidth: selected ? 4 : 0).padding(-5))
                        .scaleEffect(selected ? 1.08 : 1)
                }
                .buttonStyle(SquishyButtonStyle())
                .accessibilityLabel("Colour \(index + 1)\(selected ? ", chosen" : "")")
            }
        }
    }

    private func chips<T: Hashable & Identifiable>(_ items: [T], label: KeyPath<T, String>, selection: Binding<T>) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
            ForEach(items) { item in
                let selected = selection.wrappedValue == item
                Button {
                    selection.wrappedValue = item
                } label: {
                    Text(item[keyPath: label])
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(selected ? Color.accentColor.opacity(0.2) : Color(.tertiarySystemFill),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(selected ? Color.accentColor : .clear, lineWidth: 2))
                }
                .buttonStyle(SquishyButtonStyle())
                .foregroundStyle(.primary)
            }
        }
    }
}

/// The back of the jersey, with the name and number.
struct JerseyBackView: View {
    let look: PlayerLook
    var size: CGFloat = 200

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                .fill(look.main)
                .frame(width: size * 0.8, height: size * 0.85)
            VStack(spacing: size * 0.02) {
                Text(look.backName.isEmpty ? " " : look.backName)
                    .font(.system(size: size * 0.11, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("\(look.number)")
                    .font(.system(size: size * 0.38, weight: .black, design: .rounded))
            }
            .foregroundStyle(look.trim == look.main ? .white : look.trim)
            .frame(width: size * 0.7)
        }
        .accessibilityLabel("Jersey back: \(look.backName), number \(look.number)")
    }
}

/// The "My player" card on My stars.
struct MyPlayerCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var editing = false

    var body: some View {
        HStack(spacing: 18) {
            PlayerFigure(mood: .wave, size: 110)
                .frame(width: 110, height: 120)
            VStack(alignment: .leading, spacing: 8) {
                Text("My player").font(.title2.bold())
                Text(store.settings.avatar == nil
                     ? "Make a player that looks like you. It stars in your celebrations."
                     : "Your player runs in for tries and wears the gear you unlock.")
                    .foregroundStyle(.secondary)
                Button {
                    editing = true
                } label: {
                    Label(store.settings.avatar == nil ? "Make my player" : "Change my player", systemImage: "paintbrush.fill")
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .fullScreenCover(isPresented: $editing) {
            PlayerMakerView()
                .environmentObject(store)
                .environment(\.palette, palette)
                .environment(\.effects, effects)
        }
    }
}
