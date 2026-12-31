import SwiftUI

// MARK: - Tomorrow preview at bedtime

/// Tomorrow's plan in pictures, shown at bedtime so there are no surprises.
struct TomorrowPreviewCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette

    var body: some View {
        let key = DateKey.tomorrow
        let items = store.items(for: key)
        // Events are shown on their own just below, so they are not repeated as changes.
        let changes = items.filter { $0.isChange && !store.isEventItem($0, on: key) }
        let board = store.board(for: key)
        let events = store.events(on: key)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Tomorrow is \(DateKey.dayName(for: key))", systemImage: "moon.stars.fill")
                    .font(.title2.bold())
                Spacer()
                ReadAloudButton(text: { ReadAloudText.tomorrow(store) }, compact: true)
            }
            Label("It's a \(board.dayName).", systemImage: board.icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(PlannerView.color(for: board))
            ForEach(events) { event in
                HStack(spacing: 12) {
                    IconView(icon: event.icon, size: 30)
                        .frame(width: 48, height: 48)
                        .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
                    Text(event.spokenText)
                        .font(.title3.weight(.semibold))
                }
            }
            ForEach(store.kitLists(on: key)) { list in
                Label("Pack your \(list.name.lowercased()) tonight: \(list.items.joined(separator: ", ")).", systemImage: "bag.fill")
                    .font(.headline)
                    .foregroundStyle(.orange)
            }
            if changes.isEmpty {
                Text("It is a normal \(DateKey.dayName(for: key)).")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(changes) { item in
                    Label("\(item.title): \(item.changeNote.isEmpty ? "this is different tomorrow" : item.changeNote)",
                          systemImage: "exclamationmark.bubble.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.change)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { item in
                        VStack(spacing: 6) {
                            IconView(icon: item.icon, size: 40, color: palette.color(for: item.kind))
                                .frame(width: 70, height: 70)
                                .background(palette.color(for: item.kind).opacity(0.14), in: RoundedRectangle(cornerRadius: 18))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18)
                                        .stroke(item.isChange ? Theme.change : .clear, lineWidth: 3)
                                )
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                            Text(item.timeText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 96)
                    }
                }
            }
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Brave try

struct BraveTryButton: View {
    @State private var show = false
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    var body: some View {
        Button {
            show = true
        } label: {
            Label("I tried something brave", systemImage: "medal.fill")
                .font(.headline)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.orange.opacity(0.2), in: Capsule())
        }
        .buttonStyle(SquishyButtonStyle())
        .foregroundStyle(.primary)
        .sheet(isPresented: $show) {
            BraveTrySheet()
                .environmentObject(store)
                .environment(\.effects, effects)
                .environment(\.palette, palette)
        }
    }
}

struct BraveTrySheet: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.effects) private var effects
    @State private var custom = ""
    @State private var done: String?

    private let ideas = [
        ("🥦", "A new food"),
        ("🏫", "Something hard at school"),
        ("🙋", "Asking for help"),
        ("🎮", "A new game"),
        ("🧍", "Doing something on my own"),
        ("👋", "Talking to someone new"),
        ("⚽️", "A new skill in sport"),
        ("📖", "Reading out loud")
    ]

    var body: some View {
        VStack(spacing: 20) {
            if let done {
                Spacer()
                ZStack {
                    if effects.showsConfetti { ConfettiBurst(pieceCount: 80) }
                    VStack(spacing: 16) {
                        Text("🏅").font(.system(size: 110))
                            .gentleWobble()
                        Text("Brave try badge!")
                            .font(.largeTitle.bold())
                        Text("You tried: \(done). Trying something new is brave, even if it does not go right.")
                            .font(.title3)
                            .multilineTextAlignment(.center)
                        Label("You earned 2 stars.", systemImage: "star.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button("Back") { dismiss() }
                    .buttonStyle(BigButtonStyle())
            } else {
                Text("What did you try?")
                    .font(.largeTitle.bold())
                    .padding(.top)
                Text("It does not matter if it went well. Trying is what counts.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        ForEach(ideas, id: \.1) { idea in
                            Button { record(idea.1) } label: {
                                VStack(spacing: 8) {
                                    Text(idea.0).font(.system(size: 44))
                                    Text(idea.1)
                                        .font(.headline)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity, minHeight: 120)
                                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(SquishyButtonStyle())
                            .foregroundStyle(.primary)
                        }
                    }
                    HStack {
                        TextField("Something else", text: $custom)
                            .textFieldStyle(.roundedBorder)
                            .font(.title3)
                        Button("Add") { record(custom) }
                            .buttonStyle(.borderedProminent)
                            .disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(.top)
                }
                Button("Close") { dismiss() }
                    .font(.title3)
            }
        }
        .padding(24)
        .background(Theme.pageBackground)
        .softHaptic(.success, trigger: done, enabled: effects.hapticsOn)
    }

    private func record(_ what: String) {
        let clean = what.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        store.recordBraveTry(clean)
        SoundCue.finish.play(effects)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { done = clean }
    }
}

// MARK: - Calm corner

/// How do you feel? Then breathe, go jump, or rest.
struct CalmCornerView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.effects) private var effects

    enum Step: Equatable {
        case feelings
        case choose(Feeling)
        case breathe
        case jump
    }

    @State private var step: Step = .feelings

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.calm.opacity(0.3), Color.blue.opacity(0.12)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            switch step {
            case .feelings:
                feelings.transition(.opacity)
            case .choose(let feeling):
                choices(for: feeling).transition(.move(edge: .trailing).combined(with: .opacity))
            case .breathe:
                CalmSpaceView(minutes: store.settings.calmPassMinutes) {}
                    .transition(.opacity)
            case .jump:
                GoJumpView { dismiss() }
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: step)
    }

    private var feelings: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Button("Close") { dismiss() }.font(.headline)
            }
            Text("Calm corner").font(.largeTitle.bold())
            Text("How do you feel right now?").font(.title)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 16)], spacing: 16) {
                ForEach(Feeling.allCases) { feeling in
                    Button {
                        store.recordFeeling(feeling)
                        step = .choose(feeling)
                    } label: {
                        VStack(spacing: 8) {
                            Text(feeling.face).font(.system(size: 64))
                            Text(feeling.label).font(.title3.bold())
                        }
                        .frame(maxWidth: .infinity, minHeight: 140)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    }
                    .buttonStyle(SquishyButtonStyle())
                    .foregroundStyle(.primary)
                }
            }
            .frame(maxWidth: 640)
            Spacer()
        }
        .padding(30)
    }

    private func choices(for feeling: Feeling) -> some View {
        VStack(spacing: 22) {
            Text(feeling.face).font(.system(size: 90))
            Text(message(for: feeling))
                .font(.title2)
                .multilineTextAlignment(.center)
            Button { step = .breathe } label: {
                Label("Breathe with me", systemImage: "wind")
            }
            .buttonStyle(BigButtonStyle(color: Theme.calm, height: 72))
            Button { step = .jump } label: {
                Label("Go jump", systemImage: "figure.jumprope")
            }
            .buttonStyle(BigButtonStyle(color: .orange, height: 72))
            Button("Back to my plan") { dismiss() }
                .font(.title3)
                .padding(.top)
        }
        .frame(maxWidth: 520)
        .padding(30)
    }

    private func message(for feeling: Feeling) -> String {
        switch feeling {
        case .happy: return "Great! You can still take a calm break if you want one."
        case .okay: return "Thanks for telling me. A short break can help you keep going."
        case .worried: return "Thanks for telling me. Slow breathing can help worried feelings get smaller."
        case .cross: return "It is OK to feel cross. Moving your body or slow breathing can help."
        case .tired: return "Your body needs a rest. Breathing slowly and resting is a good idea."
        case .sad: return "Thanks for telling me. You can also talk to a grown-up you trust."
        }
    }
}

/// A movement break: jump, stretch and shake, with a short timer.
struct GoJumpView: View {
    let close: () -> Void
    @Environment(\.effects) private var effects
    @EnvironmentObject private var store: MissionStore

    @State private var index = 0
    @State private var count = 0
    private let moves = [
        ("figure.jumprope", "Jump 10 times", 10),
        ("figure.arms.open", "Stretch up tall 5 times", 5),
        ("figure.dance", "Shake your arms and legs 10 times", 10),
        ("figure.walk", "March on the spot 20 steps", 20)
    ]

    var body: some View {
        let move = moves[index]
        VStack(spacing: 24) {
            Text("Go jump!").font(.largeTitle.bold())
            Image(systemName: move.0)
                .font(.system(size: 120))
                .foregroundStyle(.orange)
                .symbolEffect(.bounce, value: count)
            Text(move.1)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
            Text("Tap the button each time: \(count) of \(move.2)")
                .font(.title3)
                .contentTransition(.numericText())
            Button {
                count += 1
                if count >= move.2 { next() }
            } label: {
                Label("Count it", systemImage: "hand.tap.fill")
            }
            .buttonStyle(BigButtonStyle(color: .orange, height: 90))
            .frame(maxWidth: 420)
            HStack(spacing: 30) {
                Button("Next move") { next() }
                Button("I'm done") { close() }
            }
            .font(.title3)
        }
        .padding(30)
        .softHaptic(.impact(weight: .medium), trigger: count, enabled: effects.hapticsOn)
    }

    private func next() {
        withAnimation(.spring) {
            count = 0
            index = (index + 1) % moves.count
        }
    }
}

// MARK: - Science fact

struct FactSheet: View {
    let fact: ScienceFact
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: MissionStore
    @State private var pop = false

    var body: some View {
        VStack(spacing: 20) {
            Text(fact.isExperiment ? "New experiment unlocked!" : "New science fact unlocked!")
                .font(.title2.bold())
                .foregroundStyle(.secondary)
                .padding(.top, 24)
            Text(fact.icon)
                .font(.system(size: 110))
                .scaleEffect(pop ? 1 : 0.3)
                .rotationEffect(.degrees(pop ? 0 : -30))
            Text(fact.text)
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
            if fact.isExperiment {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Do this with a grown-up.", systemImage: "person.2.fill")
                        .font(.headline)
                        .foregroundStyle(.orange)
                    ForEach(Array(fact.steps.enumerated()), id: \.offset) { i, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(i + 1).").font(.title3.bold())
                            Text(step).font(.title3)
                        }
                    }
                }
                .padding()
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20))
            }
            ReadAloudButton(text: { ([fact.text] + fact.steps).joined(separator: " ") })
            Spacer()
            Button("Cool!") { dismiss() }
                .buttonStyle(BigButtonStyle())
        }
        .padding(24)
        .onAppear {
            withAnimation(.spring(response: 0.55, dampingFraction: 0.5)) { pop = true }
        }
    }
}

/// All the facts and experiments unlocked so far.
struct MyFactsView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var open: ScienceFact?

    var body: some View {
        let facts = store.unlockedFacts.compactMap { ScienceFacts.fact($0) }
        VStack(alignment: .leading, spacing: 12) {
            Text("My science facts").font(.title2.bold())
            Text("\(facts.count) of \(ScienceFacts.all.count) unlocked. Finish a part of the day to unlock a new one.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 70), spacing: 10)], spacing: 10) {
                ForEach(facts.reversed()) { fact in
                    Button { open = fact } label: {
                        Text(fact.icon)
                            .font(.system(size: 36))
                            .frame(width: 70, height: 70)
                            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(SquishyButtonStyle())
                }
            }
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .sheet(item: $open) { fact in
            FactSheet(fact: fact).environmentObject(store)
        }
    }
}

// MARK: - Cheers from home

/// A kind note from family, shown on the child's board.
struct CheerPopup: View {
    let cheer: CheerNote
    let close: () -> Void
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var shown = false

    private var isFairPlay: Bool { cheer.fairPlayStars > 0 }

    private var spoken: String {
        guard isFairPlay else { return "A cheer from \(cheer.from). \(cheer.text)" }
        let stars = "\(cheer.fairPlayStars) star\(cheer.fairPlayStars == 1 ? "" : "s")"
        return "Fair play award! \(cheer.text). \(stars)\(cheer.from.isEmpty ? "" : " from \(cheer.from)")."
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack(alignment: .bottom, spacing: 8) {
                    PlayerFigure(mood: shown ? .cheer : .idle, size: 100)
                    Text(isFairPlay ? "🏅" : "💌").font(.system(size: 60))
                        .rotationEffect(.degrees(shown ? -8 : 20))
                        .scaleEffect(shown ? 1 : 0.3)
                }
                Text(isFairPlay ? "Fair play award!" : "A cheer from \(cheer.from)")
                    .font(.title2.bold())
                    .foregroundStyle(palette.primary)
                Text(cheer.text)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                if isFairPlay {
                    Label("+\(cheer.fairPlayStars) star\(cheer.fairPlayStars == 1 ? "" : "s")\(cheer.from.isEmpty ? "" : " from \(cheer.from)")",
                          systemImage: "star.fill")
                        .font(.title3.bold())
                        .foregroundStyle(Theme.star.blended(with: .orange))
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(Theme.star.opacity(0.18), in: Capsule())
                        .scaleEffect(shown ? 1 : 0.5)
                }
                ReadAloudButton(text: { spoken })
                Button("Thanks!", action: close)
                    .buttonStyle(BigButtonStyle(height: 64))
                    .frame(maxWidth: 320)
            }
            .padding(32)
            .frame(maxWidth: 560)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            .padding(24)
            .scaleEffect(shown ? 1 : 0.85)
        }
        .onAppear {
            guard effects.animates else { shown = true; return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { shown = true }
        }
        .softHaptic(.success, trigger: shown, enabled: effects.hapticsOn)
    }
}

/// Where a parent writes a cheer. Used on parents' phones and in parent mode.
struct SendCheerView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State private var from = ""
    @State private var text = ""
    @State private var sent = false

    private let quick = [
        "Proud of you, mate!",
        "You're doing great today.",
        "Have a go. You can do it!",
        "Can't wait to see you after school.",
        "Love you heaps!",
        "Great effort on your jobs!"
    ]

    var body: some View {
        Form {
            if store.cheerSenders.isEmpty {
                Text("Add who can send cheers in Family sharing first.")
            } else {
                Section("From") {
                    Picker("From", selection: $from) {
                        ForEach(store.cheerSenders, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    TextField("Your cheer", text: $text, axis: .vertical)
                        .lineLimit(2...4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(quick, id: \.self) { q in
                                Button(q) { text = q }
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                            }
                        }
                    }
                } header: {
                    Text("Message")
                } footer: {
                    Text("Up to 140 letters. It pops up on \(store.settings.nameInSentence)'s board.")
                }
                Section {
                    Button(sent ? "Sent!" : "Send cheer") {
                        store.sendCheer(from: from, text: text)
                        CloudSync.shared.syncNow()
                        sent = true
                        text = ""
                    }
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty || from.isEmpty)
                }
                if !store.recentCheers.isEmpty {
                    Section("Sent before") {
                        ForEach(store.recentCheers.prefix(10)) { cheer in
                            VStack(alignment: .leading) {
                                Text(cheer.text)
                                Text("\(cheer.from) · \(cheer.date.formatted(date: .abbreviated, time: .shortened)) · \(cheer.seen ? "Seen" : "Not seen yet")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Send a cheer")
        .onAppear {
            if from.isEmpty {
                // A parent phone remembers who it belongs to.
                let mine = UserDefaults.standard.string(forKey: "parent.senderName") ?? ""
                from = store.cheerSenders.contains(mine) ? mine : (store.cheerSenders.first ?? "")
            }
        }
        .onChange(of: text) { _, _ in sent = false }
    }
}

/// Parent mode: choose which names can send cheers.
struct CheerSendersEditor: View {
    @EnvironmentObject private var store: MissionStore
    @State private var newName = ""

    var body: some View {
        Section {
            ForEach(store.cheerSenders, id: \.self) { Text($0) }
                .onDelete { offsets in
                    var names = store.cheerSenders
                    names.remove(atOffsets: offsets)
                    store.setCheerSenders(names)
                }
            HStack {
                TextField("Add a name, for example Gracie", text: $newName)
                Button("Add") {
                    let name = newName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty, !store.cheerSenders.contains(name) {
                        store.setCheerSenders(store.cheerSenders + [name])
                    }
                    newName = ""
                }
                .buttonStyle(.borderless)
            }
        } header: {
            Text("Who can send cheers")
        } footer: {
            Text("Only these names can be picked when sending a cheer from a linked phone.")
        }
    }
}
