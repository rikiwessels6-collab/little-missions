import SwiftUI

/// "Make your player": a game-style builder. The player stands in a little
/// stadium at the top and cheers each time something changes; big picture
/// tabs and big swatches underneath.
struct PlayerMakerView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    enum Tab: String, CaseIterable, Identifiable {
        case player, wardrobe, hair, face, eyes, clothes, jersey, gear
        var id: String { rawValue }
        var label: String {
            switch self {
            case .player: return "Player"
            case .wardrobe: return "Wardrobe"
            case .hair: return "Hair"
            case .face: return "Face"
            case .eyes: return "Eyes"
            case .clothes: return "Clothes"
            case .jersey: return "Jersey"
            case .gear: return "Gear"
            }
        }
        var icon: String {
            switch self {
            case .player: return "person.crop.circle.fill"
            case .wardrobe: return "hanger"
            case .hair: return "comb.fill"
            case .face: return "face.smiling.inverse"
            case .eyes: return "eye.fill"
            case .clothes: return "tshirt.fill"
            case .jersey: return "number"
            case .gear: return "star.circle.fill"
            }
        }
    }

    @State private var look = PlayerLook()
    @State private var loaded = false
    @State private var showBack = false
    @State private var tab: Tab = .player
    /// Turns the player round once when an outfit changes.
    @State private var spin = 0.0
    @State private var pose: PlayerAvatarView.Pose = .wave
    @State private var reactID = 0
    @State private var tap = 0
    /// Only for the screenshot check: who to show, without saving anything.
    private let demoCharacter: GameCharacter?

    init(startTab: Tab = .player, demoCharacter: GameCharacter? = nil) {
        _tab = State(initialValue: startTab)
        self.demoCharacter = demoCharacter
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                stage
                tabBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        tabContent
                    }
                    .padding(18)
                    .frame(maxWidth: 760, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .animation(.snappy, value: tab)
                }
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
                        SoundCue.finish.play(effects)
                        dismiss()
                    }
                    .bold()
                }
            }
            .onAppear {
                if !loaded {
                    if let demo = demoCharacter {
                        look.character = demo
                        look.wardrobe = tab == .wardrobe ? GameOutfit(top: .kitGreen, hat: .cap, cape: true) : GameOutfit()
                    } else if let saved = store.settings.avatar {
                        look = saved
                    } else {
                        look.backName = String(store.settings.trimmedName.uppercased().prefix(12))
                    }
                    loaded = true
                }
            }
            .softHaptic(.impact(weight: .light), trigger: tap, enabled: effects.hapticsOn)
            .onChange(of: look) { _, _ in react() }
        }
    }

    /// The player cheers for a moment after each change, then goes back to waving.
    private func react() {
        guard loaded else { return }
        tap += 1
        SoundCue.pop.play(effects)
        reactID += 1
        let id = reactID
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { pose = .cheer }
        if look.character != nil && effects.animates {
            withAnimation(.easeInOut(duration: 0.7)) { spin += 360 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            guard id == reactID else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { pose = .idle }
        }
    }

    // MARK: Stage

    private var stage: some View {
        ZStack(alignment: .bottom) {
            StadiumBackdrop(crowdFill: 0.85)
            PlayerAvatarView(look: look.wearingOnlyUnlocked(starsEarned: store.starsEarned),
                             size: 230, pose: pose, back: showBack)
                .rotation3DEffect(.degrees(spin), axis: (x: 0, y: 1, z: 0))
                .id(showBack)
                .transition(.asymmetric(insertion: .scale(scale: 0.6).combined(with: .opacity), removal: .opacity))
                .padding(.bottom, 6)
                .onTapGesture {
                    let moves: [PlayerAvatarView.Pose] = [.wave, .dance, .kick, .cheer, .highFive, .dive]
                    let next = moves[((moves.firstIndex(of: pose) ?? -1) + 1) % moves.count]
                    tap += 1
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { pose = next }
                }
                .accessibilityHint("Tap to see a move")
            HStack {
                Spacer()
                if look.character == nil {
                Button {
                    tap += 1
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { showBack.toggle() }
                } label: {
                    Label(showBack ? "Front" : "Back", systemImage: "arrow.triangle.2.circlepath")
                        .font(.headline)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(SquishyButtonStyle())
                .padding(12)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(height: 290)
        .clipped()
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(visibleTabs) { item in
                    let selected = tab == item
                    Button {
                        tap += 1
                        withAnimation(.snappy) {
                            tab = item
                            if item == .jersey { showBack = false }
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: item.icon).font(.title2)
                            Text(item.label).font(.subheadline.bold())
                        }
                        .frame(width: 84, height: 66)
                        .foregroundStyle(selected ? .white : .primary)
                        .background(selected ? palette.primary : Theme.cardBackground,
                                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .scaleEffect(selected ? 1.05 : 1)
                    }
                    .buttonStyle(SquishyButtonStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.bar)
    }

    /// Ready-made players dress up in the wardrobe; the build-your-own player has the full builder.
    private var visibleTabs: [Tab] {
        look.character == nil ? [.player, .hair, .face, .eyes, .clothes, .jersey, .gear] : [.player, .wardrobe]
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .player:
            section("Pick your player") { playerPicker }
        case .wardrobe:
            section("Tops") { wardrobeTops }
            section("Hats") { wardrobeHats }
            section("Extras") { wardrobeExtras }
            if store.settings.wardrobeUsesStars {
                Text("Earn stars to unlock more outfits.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        case .hair:
            section("Style") { chips(PlayerLook.HairStyle.allCases, label: \.label, selection: $look.hairStyle) }
            section("Colour") { swatches(PlayerLook.hairColors, selection: $look.hairColor) }
        case .face:
            section("Skin") { swatches(PlayerLook.skinTones, selection: $look.skin) }
            section("Face shape") { chips(PlayerLook.FaceShape.allCases, label: \.label, selection: $look.face) }
            section("Extras") {
                HStack(spacing: 12) {
                    bigToggle("Freckles", icon: "sparkles", isOn: $look.freckles)
                    bigToggle("Glasses", icon: "eyeglasses", isOn: $look.glasses)
                }
            }
        case .eyes:
            section("Eye colour") { swatches(PlayerLook.eyeColors, selection: $look.eyeColor) }
        case .clothes:
            section("Outfit") { chips(PlayerLook.Outfit.allCases, label: \.label, selection: $look.outfit) }
            section("Hat") {
                chips(PlayerLook.Hat.allCases, label: \.label, selection: Binding(
                    get: { look.hat },
                    set: { look.hat = $0; look.hatChosen = true }
                ))
            }
        case .jersey:
            section("Main colour") { swatches(PlayerLook.jerseyColors, selection: $look.jerseyMain) }
            section("Stripe colour") { swatches(PlayerLook.jerseyColors, selection: $look.jerseyTrim) }
            section("Band colour") { swatches(PlayerLook.jerseyColors, selection: $look.jerseyAccent) }
            section("Number") {
                HStack(spacing: 16) {
                    numberButton("minus", -1)
                    Text("\(look.number)")
                        .font(.system(size: 54, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 90)
                        .contentTransition(.numericText())
                    numberButton("plus", 1)
                }
                .frame(maxWidth: .infinity)
            }
            section("Name on the back") {
                TextField("Name", text: Binding(
                    get: { look.backName },
                    set: { look.backName = String($0.uppercased().prefix(12)) }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.title2.weight(.heavy))
                .onSubmit { withAnimation { showBack = true } }
            }
        case .gear:
            section("Unlock gear with your stars") { gear }
        }
    }

    private func numberButton(_ icon: String, _ change: Int) -> some View {
        Button {
            withAnimation(.snappy) { look.number = min(99, max(1, look.number + change)) }
        } label: {
            Image(systemName: icon)
                .font(.title.bold())
                .frame(width: 64, height: 64)
                .background(Theme.cardBackground, in: Circle())
        }
        .buttonStyle(SquishyButtonStyle())
        .accessibilityLabel(change > 0 ? "Number up" : "Number down")
    }

    // MARK: Player and wardrobe

    private var playerPicker: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            ForEach(GameCharacter.allCases) { character in
                pickCard(selected: look.character == character, label: character.label) {
                    GameKidView(character: character,
                                outfit: GameOutfit(top: look.wardrobe.top, hat: character.startingHat),
                                size: 130, animated: false)
                } action: {
                    guard look.character != character else { return }
                    look.character = character
                    look.wardrobe.hat = character.startingHat
                }
            }
            pickCard(selected: look.character == nil, label: "Build my own") {
                PlayerAvatarView(look: ownLook.wearingOnlyUnlocked(starsEarned: store.starsEarned), size: 130)
            } action: {
                look.character = nil
            }
        }
    }

    private var wardrobeTops: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
            ForEach(GameTop.allCases) { top in
                let locked = isLocked(stars: top.stars)
                pickCard(selected: look.wardrobe.top == top, label: top.label, lockedStars: locked ? top.stars : nil) {
                    GameKidView(character: look.character ?? .boy,
                                outfit: GameOutfit(top: top, hat: .none),
                                size: 110, animated: false)
                } action: {
                    guard !locked else { SoundCue.pop.play(effects); return }
                    look.wardrobe.top = top
                }
            }
        }
    }

    private var wardrobeHats: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
            ForEach(GameHat.allCases) { hat in
                let locked = isLocked(stars: hat.stars)
                pickCard(selected: look.wardrobe.hat == hat, label: hat.label, lockedStars: locked ? hat.stars : nil) {
                    GameKidView(character: look.character ?? .boy,
                                outfit: GameOutfit(top: look.wardrobe.top, hat: hat),
                                size: 110, animated: false)
                        .frame(height: 70, alignment: .top)
                        .clipped()
                } action: {
                    guard !locked else { SoundCue.pop.play(effects); return }
                    look.wardrobe.hat = hat
                }
            }
        }
    }

    private var wardrobeExtras: some View {
        let locked = isLocked(stars: GameOutfit.capeStars)
        return LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 12)], spacing: 12) {
            pickCard(selected: look.wardrobe.cape, label: look.wardrobe.cape ? "Super cape on" : "Super cape",
                     lockedStars: locked ? GameOutfit.capeStars : nil) {
                GameKidView(character: look.character ?? .boy,
                            outfit: GameOutfit(top: look.wardrobe.top, hat: look.wardrobe.hat, cape: true),
                            size: 110, animated: false)
            } action: {
                guard !locked else { SoundCue.pop.play(effects); return }
                look.wardrobe.cape.toggle()
            }
        }
    }

    /// The build-your-own player, as it was last made.
    private var ownLook: PlayerLook {
        var own = look
        own.character = nil
        return own
    }

    private func isLocked(stars: Int) -> Bool {
        store.settings.wardrobeUsesStars && store.starsEarned < stars
    }

    private func pickCard<Preview: View>(selected: Bool, label: String, lockedStars: Int? = nil,
                                         @ViewBuilder preview: () -> Preview,
                                         action: @escaping () -> Void) -> some View {
        let lockNote = lockedStars.map { ", locked until \($0) stars" } ?? ""
        return Button {
            withAnimation(.snappy) { action() }
        } label: {
            VStack(spacing: 6) {
                preview()
                    .opacity(lockedStars == nil ? 1 : 0.35)
                    .overlay {
                        if let stars = lockedStars {
                            Label("\(stars)", systemImage: "lock.fill")
                                .font(.headline)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                    }
                Text(label)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .padding(10)
            .frame(maxWidth: .infinity)
            .background(selected ? palette.primary.opacity(0.18) : Theme.cardBackground,
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(selected ? palette.primary : .clear, lineWidth: 3))
        }
        .buttonStyle(SquishyButtonStyle())
        .foregroundStyle(.primary)
        .accessibilityLabel(label + lockNote + (selected ? ", chosen" : ""))
    }

    // MARK: Gear

    private var gear: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
            ForEach(PlayerLook.Gear.allCases) { item in
                let unlocked = store.starsEarned >= item.stars
                let wearing = look.isWearing(item) && unlocked
                Button {
                    guard unlocked else { return }
                    look.setWearing(item, !wearing)
                } label: {
                    VStack(spacing: 6) {
                        Text(unlocked ? item.icon : "🔒").font(.system(size: 40))
                        Text(item.label).font(.headline).multilineTextAlignment(.center)
                        Text(unlocked ? (wearing ? "Wearing" : "Tap to wear") : "\(item.stars) stars")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 130)
                    .background(wearing ? palette.primary.opacity(0.18) : Theme.cardBackground,
                                in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(wearing ? palette.primary : .clear, lineWidth: 3))
                    .opacity(unlocked ? 1 : 0.55)
                }
                .buttonStyle(SquishyButtonStyle())
                .foregroundStyle(.primary)
                .accessibilityLabel("\(item.label), \(unlocked ? (wearing ? "wearing" : "unlocked") : "locked")")
            }
        }
    }

    // MARK: Pieces

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.title3.bold())
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func bigToggle(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Label(title, systemImage: icon)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 60)
                .foregroundStyle(isOn.wrappedValue ? .white : .primary)
                .background(isOn.wrappedValue ? palette.primary : Theme.cardBackground,
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(SquishyButtonStyle())
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
    }

    private func swatches(_ colors: [Color], selection: Binding<Int>) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 70), spacing: 14)], spacing: 14) {
            ForEach(colors.indices, id: \.self) { index in
                let selected = selection.wrappedValue == index
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { selection.wrappedValue = index }
                } label: {
                    Circle()
                        .fill(colors[index].gradient)
                        .frame(width: 62, height: 62)
                        .overlay(Circle().stroke(Color.primary.opacity(0.18), lineWidth: 1))
                        .overlay {
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.title2.weight(.black))
                                    .foregroundStyle(.white)
                                    .shadow(color: .black.opacity(0.6), radius: 2)
                            }
                        }
                        .overlay(Circle().stroke(palette.primary, lineWidth: selected ? 4 : 0).padding(-6))
                        .scaleEffect(selected ? 1.1 : 1)
                }
                .buttonStyle(SquishyButtonStyle())
                .accessibilityLabel("Colour \(index + 1)\(selected ? ", chosen" : "")")
            }
        }
    }

    private func chips<T: Hashable & Identifiable>(_ items: [T], label: KeyPath<T, String>, selection: Binding<T>) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 12)], spacing: 12) {
            ForEach(items) { item in
                let selected = selection.wrappedValue == item
                Button {
                    withAnimation(.snappy) { selection.wrappedValue = item }
                } label: {
                    Text(item[keyPath: label])
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .foregroundStyle(selected ? .white : .primary)
                        .background(selected ? palette.primary : Theme.cardBackground,
                                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(SquishyButtonStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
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
