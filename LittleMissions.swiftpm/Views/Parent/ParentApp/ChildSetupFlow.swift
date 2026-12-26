import SwiftUI

/// Guided setup: a child's board in six short steps, on a phone or the iPad.
/// Works for a new child or to tidy up a child who already has a board.
struct ChildSetupFlow: View {
    enum Mode: Equatable {
        case child(String)
        case newChild
    }

    enum Step: Int, CaseIterable {
        case who, world, jobs, rewards, week, ready

        var title: String {
            switch self {
            case .who: return "Who's it for?"
            case .world: return "Pick their world"
            case .jobs: return "Choose the jobs"
            case .rewards: return "Set up rewards"
            case .week: return "How the week works"
            case .ready: return "Ready to go"
            }
        }
    }

    let mode: Mode
    /// Only the screenshot check starts part way through.
    var startAt: Step = .who
    /// On a fresh child's device: offer to link a parent's phone at the end.
    var linkAfter = false
    /// Called once the setup is saved.
    var onFinish: (() -> Void)? = nil

    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State private var step: Step = .who
    @State private var plan = ChildSetupPlan.fresh(age: .middle)
    @State private var loaded = false
    @State private var finished = false
    @State private var goingBack = false

    private var palette: Palette {
        Palette(theme: plan.colors, celebration: plan.sport.isFooty ? .footy : .stars, sport: plan.sport)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !finished {
                    progressHeader
                }
                ScrollView {
                    Group {
                        if finished {
                            SetupDoneView(plan: plan, linkAfter: linkAfter, close: { dismiss() })
                        } else {
                            switch step {
                            case .who: SetupWhoStep(plan: $plan, isNew: mode == .newChild)
                            case .world: SetupWorldStep(plan: $plan)
                            case .jobs: SetupJobsStep(plan: $plan)
                            case .rewards: SetupRewardsStep(plan: $plan)
                            case .week: SetupWeekStep(plan: $plan)
                            case .ready: SetupReadyStep(plan: plan)
                            }
                        }
                    }
                    .padding(20)
                    .id(finished ? -1 : step.rawValue)
                    .transition(.asymmetric(insertion: .move(edge: goingBack ? .leading : .trailing).combined(with: .opacity),
                                            removal: .opacity))
                }
                .scrollDismissesKeyboard(.interactively)
                if !finished {
                    bottomBar
                }
            }
            .background(Theme.pageBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !finished {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
            }
        }
        .environment(\.palette, palette)
        .tint(palette.primary)
        .interactiveDismissDisabled(!finished)
        .onAppear(perform: load)
    }

    private var progressHeader: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Step \(step.rawValue + 1) of \(Step.allCases.count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(step.title).font(.title.bold())
            ProgressView(value: Double(step.rawValue + 1), total: Double(Step.allCases.count))
                .tint(palette.primary)
                .animation(.easeInOut, value: step)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            if step != .who {
                Button {
                    move(by: -1)
                } label: {
                    Text("Back").frame(maxWidth: 110)
                }
                .buttonStyle(.bordered)
            }
            Button {
                if step == .ready { finish() } else { move(by: 1) }
            } label: {
                Text(step == .ready ? "Finish" : "Next").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(step == .who && plan.name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .controlSize(.large)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func move(by offset: Int) {
        guard let next = Step(rawValue: step.rawValue + offset) else { return }
        goingBack = offset < 0
        withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { step = next }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        step = startAt
        if case .child(let id) = mode {
            store.focus(on: id)
            let icon = store.data.settings.childIcon ?? store.profiles.first { $0.id == id }?.icon ?? "🙂"
            plan = .from(store.data, icon: icon)
        }
    }

    private func finish() {
        if mode == .newChild {
            let id = store.addProfile(name: plan.name.trimmingCharacters(in: .whitespaces), icon: plan.icon)
            store.switchProfile(to: id)
            if !store.settings.extras.profiles {
                var s = store.settings
                s.extras.profiles = true
                store.updateSettings(s)
            }
        }
        store.applySetup(plan)
        CloudSync.shared.syncNow()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { finished = true }
        onFinish?()
    }
}

// MARK: - Steps

private struct SetupWhoStep: View {
    @Binding var plan: ChildSetupPlan
    let isNew: Bool
    @Environment(\.palette) private var palette
    private let icons = ["🙂", "😎", "🦁", "🐯", "🦊", "🐨", "🦄", "🐼", "🐸", "⚡️", "🌟", "🚀", "🦖", "🐬", "🏉", "⚽️"]

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            SetupCard {
                Text("Their name").font(.headline)
                TextField("First name", text: $plan.name)
                    .font(.title2.bold())
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .padding(12)
                    .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text("It shows on their board and in your alerts.").font(.caption).foregroundStyle(.secondary)
            }

            SetupCard {
                Text("A picture for them").font(.headline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                    ForEach(icons, id: \.self) { icon in
                        Button {
                            plan.icon = icon
                        } label: {
                            Text(icon).font(.system(size: 28))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(plan.icon == icon ? palette.primary.opacity(0.2) : .clear,
                                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(plan.icon == icon ? palette.primary : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(plan.icon == icon ? .isSelected : [])
                    }
                }
            }

            SetupCard {
                Text("How old?").font(.headline)
                HStack(spacing: 10) {
                    ForEach(AgeBand.allCases) { band in
                        let on = plan.age == band
                        Button {
                            plan.age = band
                            plan.retickForAge()
                        } label: {
                            VStack(spacing: 6) {
                                Text(band.emoji).font(.system(size: 30))
                                Text(band.label).font(.subheadline.bold())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(on ? palette.primary.opacity(0.15) : Color(.tertiarySystemGroupedBackground),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(on ? palette.primary : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(band.label) years")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                Text(isNew ? "This picks starter jobs and rewards to suit them. You can change any of it next."
                           : "Picking an age ticks suggested jobs and rewards. Jobs already on the board stay.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct SetupWorldStep: View {
    @Binding var plan: ChildSetupPlan
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            // A live preview in the chosen colours.
            HStack(spacing: 14) {
                Text(plan.sport.ball).font(.system(size: 44))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.name.isEmpty ? "Their board" : "\(plan.name)'s board").font(.title3.bold())
                    Text("\(plan.sport.label) world, \(plan.colors.label) colours").font(.subheadline)
                }
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(LinearGradient(colors: [palette.primary, palette.secondary], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .animation(.easeInOut, value: plan.colors)

            SetupCard {
                ThemeWorldPicker(selection: $plan.sport)
            }

            SetupCard {
                Text("Colours").font(.headline)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                    ForEach(plan.sport.suggestedColors + ColorTheme.allCases.filter { !plan.sport.suggestedColors.contains($0) }) { theme in
                        let on = plan.colors == theme
                        Button { withAnimation { plan.colors = theme } } label: {
                            VStack(spacing: 6) {
                                HStack(spacing: 0) {
                                    theme.primary
                                    theme.secondary
                                    theme.highlight
                                }
                                .frame(height: 30)
                                .clipShape(Capsule())
                                Text(theme.label).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            }
                            .padding(8)
                            .background(on ? palette.primary.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(on ? palette.primary : .clear, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(theme.label) colours")
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                Text("Your child can change these later in their own Stars screen.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .onChange(of: plan.sport) { _, sport in
            if !sport.suggestedColors.contains(plan.colors), let first = sport.suggestedColors.first {
                withAnimation { plan.colors = first }
            }
        }
    }
}

private struct SetupJobsStep: View {
    @Binding var plan: ChildSetupPlan
    @Environment(\.palette) private var palette
    @State private var newJob: [DayPart: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("\(plan.jobCount) jobs ticked. Four to six for each part of the day works well. Tap to tick or untick.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ForEach(DayPart.allCases) { part in
                let picks = plan.jobs[part] ?? []
                SetupCard {
                    HStack {
                        Label(part.label, systemImage: part.icon).font(.headline)
                        Spacer()
                        Text("\(picks.filter(\.on).count) ticked").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                        ForEach(picks) { pick in
                            SetupChip(icon: pick.icon, title: pick.title, on: pick.on,
                                      note: pick.tileID != nil ? "On the board" : (pick.schoolDaysOnly ? "School days" : nil)) {
                                toggle(pick, in: part)
                            }
                        }
                    }
                    HStack {
                        TextField("Add your own job", text: Binding(get: { newJob[part] ?? "" }, set: { newJob[part] = $0 }))
                            .submitLabel(.done)
                            .onSubmit { add(to: part) }
                        Button { add(to: part) } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                            .accessibilityLabel("Add job to \(part.label)")
                            .disabled((newJob[part] ?? "").trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(10)
                    .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            Text("This sets up the school board. Holiday and weekend boards keep their own jobs. Pictures, timers and photo proof can be added to any job later in Plan, Job board.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func toggle(_ pick: ChildSetupPlan.SetupPick, in part: DayPart) {
        guard let index = plan.jobs[part]?.firstIndex(where: { $0.id == pick.id }) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { plan.jobs[part]?[index].on.toggle() }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    private func add(to part: DayPart) {
        plan.addJob(newJob[part] ?? "", icon: "⭐️", part: part)
        newJob[part] = ""
    }
}

private struct SetupRewardsStep: View {
    @Binding var plan: ChildSetupPlan
    @Environment(\.palette) private var palette
    @State private var newReward = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Each job earns one star. Small treats at 5 to 15 stars keep it exciting, with one bigger goal to save for.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            SetupCard {
                ForEach($plan.rewards) { $pick in
                    HStack(spacing: 12) {
                        Button {
                            withAnimation { pick.on.toggle() }
                        } label: {
                            Image(systemName: pick.on ? "checkmark.circle.fill" : "circle")
                                .font(.title2)
                                .foregroundStyle(pick.on ? palette.primary : .secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(pick.title)
                        .accessibilityValue(pick.on ? "Ticked" : "Not ticked")
                        Text(pick.icon).font(.title2).accessibilityHidden(true)
                        Text(pick.title).font(.subheadline).foregroundStyle(pick.on ? .primary : .secondary)
                        Spacer(minLength: 4)
                        if pick.on {
                            Stepper(value: $pick.cost, in: 1...200, step: pick.cost < 20 ? 1 : 5) {
                                Label("\(pick.cost)", systemImage: "star.fill")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(Theme.star.blended(with: .orange))
                            }
                            .fixedSize()
                        }
                    }
                    .padding(.vertical, 2)
                    if pick.id != plan.rewards.last?.id { Divider() }
                }
            }
            HStack {
                TextField("Add your own reward", text: $newReward)
                    .submitLabel(.done)
                    .onSubmit(add)
                Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2) }
                    .accessibilityLabel("Add reward")
                    .disabled(newReward.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(12)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func add() {
        plan.addReward(newReward, icon: "🎁", cost: 15)
        newReward = ""
    }
}

private struct SetupWeekStep: View {
    @Binding var plan: ChildSetupPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            SetupCard {
                Toggle(isOn: $plan.autoWeekends) {
                    SetupToggleLabel(title: "Weekend board on Saturdays and Sundays",
                                     detail: "Fewer jobs, no school ones. Change any day in the planner.")
                }
            }
            SetupCard {
                Toggle(isOn: $plan.rewardApproval) {
                    SetupToggleLabel(title: "Rewards need my yes",
                                     detail: "You get an alert and say yes or not now before stars are swapped.")
                }
            }
            SetupCard {
                Toggle(isOn: Binding(get: { plan.centsPerStar > 0 }, set: { plan.centsPerStar = $0 ? 10 : 0 })) {
                    SetupToggleLabel(title: "Pocket money for stars",
                                     detail: "Stars also add up to pocket money you pay out.")
                }
                if plan.centsPerStar > 0 {
                    Stepper("Each star: \(Money.text(plan.centsPerStar))", value: $plan.centsPerStar, in: 5...200, step: 5)
                        .font(.subheadline.monospacedDigit())
                }
            }
        }
    }
}

private struct SetupReadyStep: View {
    let plan: ChildSetupPlan
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 18) {
            Text(plan.icon).font(.system(size: 64))
                .frame(width: 110, height: 110)
                .background(LinearGradient(colors: [palette.primary, palette.secondary], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: Circle())
            Text(plan.name.isEmpty ? "Their board" : "\(plan.name)'s board").font(.title.bold())
            SetupCard {
                ReadyLine(symbol: "globe.asia.australia.fill", text: "\(plan.sport.label) world in \(plan.colors.label) colours")
                ForEach(DayPart.allCases) { part in
                    let count = plan.jobs[part]?.filter(\.on).count ?? 0
                    ReadyLine(symbol: part.icon, text: "\(count) \(part.label.lowercased()) job\(count == 1 ? "" : "s")")
                }
                ReadyLine(symbol: "gift.fill", text: "\(plan.rewardCount) reward\(plan.rewardCount == 1 ? "" : "s") in the shop")
                ReadyLine(symbol: "calendar", text: plan.autoWeekends ? "Weekend board on weekends" : "School board every day")
                if plan.rewardApproval { ReadyLine(symbol: "hand.raised.fill", text: "Rewards wait for your yes") }
                if plan.centsPerStar > 0 { ReadyLine(symbol: "dollarsign.circle.fill", text: "\(Money.text(plan.centsPerStar)) pocket money a star") }
            }
            if plan.removedJobCount + plan.removedRewardCount > 0 {
                Label(removalText, systemImage: "minus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
            Text("Tap Finish to save. Stars, trophies and their player are kept.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    private var removalText: String {
        var parts: [String] = []
        let jobs = plan.removedJobCount, rewards = plan.removedRewardCount
        if jobs > 0 { parts.append("\(jobs) job\(jobs == 1 ? "" : "s")") }
        if rewards > 0 { parts.append("\(rewards) reward\(rewards == 1 ? "" : "s")") }
        return parts.joined(separator: " and ") + " you unticked will come off the board"
    }
}

private struct SetupDoneView: View {
    let plan: ChildSetupPlan
    var linkAfter = false
    var close: () -> Void
    @Environment(\.palette) private var palette
    @State private var pop = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 80))
                .foregroundStyle(.green)
                .scaleEffect(pop ? 1 : 0.4)
                .opacity(pop ? 1 : 0)
            Text(plan.name.isEmpty ? "The board is ready" : "\(plan.name)'s board is ready").font(.title.bold()).multilineTextAlignment(.center)
            Text(CloudSync.shared.role == .off
                 ? "It's on this device now."
                 : "It shows on the iPad and linked phones straight away.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if linkAfter {
                SetupCard {
                    Label("Next: link your phone", systemImage: "qrcode").font(.headline)
                    Text("Install Little Missions on your iPhone, choose I'm a parent, then scan the QR code this device shows. Your phone becomes the parent app.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    NavigationLink {
                        FamilySharingView()
                    } label: {
                        Text("Show the QR code").font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            Button(action: close) {
                Text(linkAfter ? "Link later, go to the board" : "Done").font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(linkAfter ? AnyPrimitiveButtonStyle(.bordered) : AnyPrimitiveButtonStyle(.borderedProminent))
            .controlSize(.large)
            .padding(.top, 10)
        }
        .padding(.top, 60)
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { pop = true } }
    }
}

// MARK: - Pieces

struct SetupCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct SetupChip: View {
    let icon: String
    let title: String
    let on: Bool
    var note: String? = nil
    var action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                IconView(icon: icon, size: 22).frame(width: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                    if let note { Text(note).font(.caption2).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 2)
                Image(systemName: on ? "checkmark.circle.fill" : "plus.circle")
                    .foregroundStyle(on ? palette.primary : .secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(on ? palette.primary.opacity(0.14) : Color(.tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(on ? palette.primary.opacity(0.7) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(on ? "Ticked" : "Not ticked")
    }
}

private struct SetupToggleLabel: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(detail).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ReadyLine: View {
    let symbol: String
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol).foregroundStyle(palette.primary)
        }
        .font(.subheadline)
    }
}

/// The card on Today that offers the guided setup until it's done or hidden.
struct SetupPromptCard: View {
    let name: String
    var start: () -> Void
    var hide: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "wand.and.stars")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(palette.primary.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(name == "Your child" ? "Set up your child's board" : "Set up \(name)'s board").font(.headline)
                    Text("Jobs, rewards and their world in six quick steps.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 10) {
                Button("Not now", action: hide).buttonStyle(.bordered)
                Button(action: start) { Text("Start").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.regular)
        }
        .padding(16)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Lets a sheet open the setup for a child, or for a new child.
struct SetupTarget: Identifiable, Equatable {
    let mode: ChildSetupFlow.Mode
    var id: String {
        switch mode {
        case .child(let id): return id
        case .newChild: return "new"
        }
    }
}

/// Lets one button switch between bordered styles.
struct AnyPrimitiveButtonStyle: PrimitiveButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: PrimitiveButtonStyle>(_ style: S) { make = { AnyView(style.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}
