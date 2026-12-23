import SwiftUI

/// Today tab: each child's day at a glance, and what has happened so far.
struct ParentTodayView: View {
    let family: FamilySnapshot
    var openInbox: () -> Void

    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.palette) private var palette
    @State private var setupTarget: SetupTarget?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide)))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        SyncStatusLine()
                    }
                    .padding(.horizontal, 4)

                    if family.waitingCount > 0 {
                        Button(action: openInbox) {
                            HStack(spacing: 12) {
                                Image(systemName: "tray.full.fill")
                                    .font(.title3)
                                    .frame(width: 40, height: 40)
                                    .background(.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(.orange)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(family.waitingCount) thing\(family.waitingCount == 1 ? "" : "s") waiting for you")
                                        .font(.headline)
                                    Text(waitingDetail).font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                            }
                            .padding(14)
                            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(family.children.filter { $0.needsSetup && !store.isSetupDone(for: $0.id) }) { child in
                        SetupPromptCard(name: child.name,
                                        start: { setupTarget = SetupTarget(mode: .child(child.id)) },
                                        hide: { withAnimation { store.hideSetupCard(for: child.id) } })
                    }

                    ForEach(family.children) { child in
                        NavigationLink(value: child.id) {
                            ChildTodayCard(child: child)
                        }
                        .buttonStyle(.plain)
                    }

                    if store.settings.extras.profiles {
                        Button {
                            setupTarget = SetupTarget(mode: .newChild)
                        } label: {
                            Label("Add a child", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }

                    activityFeed
                }
                .padding()
            }
            .background(Theme.pageBackground)
            .navigationTitle(greeting)
            .navigationDestination(for: String.self) { id in
                ParentChildView(childID: id)
            }
            .refreshable { sync.syncNow() }
            .sheet(item: $setupTarget) { target in
                ChildSetupFlow(mode: target.mode).environmentObject(store)
            }
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "Good morning" }
        if hour < 17 { return "Good afternoon" }
        return "Good evening"
    }

    private var waitingDetail: String {
        var parts: [String] = []
        if !family.approvals.isEmpty { parts.append("\(family.approvals.count) reward\(family.approvals.count == 1 ? "" : "s") to say yes to") }
        if !family.toGive.isEmpty { parts.append("\(family.toGive.count) to give") }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder
    private var activityFeed: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Today so far")
                .font(.title3.bold())
                .padding(.horizontal, 4)
                .padding(.top, 6)
            if family.activity.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles").foregroundStyle(palette.highlight)
                    Text("Nothing yet. Ticks, stars and rewards show up here as they happen.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(family.activity.prefix(30).enumerated()), id: \.element.id) { index, item in
                        ActivityRow(item: item)
                        if index < min(family.activity.count, 30) - 1 {
                            Divider().padding(.leading, 52)
                        }
                    }
                }
                .padding(.vertical, 6)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }
}

/// One child's day: their face, a ring, and each part of the day.
struct ChildTodayCard: View {
    let child: ChildDaySummary
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                ChildFace(look: child.look, icon: child.icon, size: 58)
                VStack(alignment: .leading, spacing: 3) {
                    Text(child.name).font(.title2.bold())
                    Text(child.headline).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                ZStack {
                    ProgressRing(progress: child.progress, lineWidth: 7, color: child.progress >= 1 ? .green : palette.primary)
                    VStack(spacing: 0) {
                        Text("\(child.done)").font(.headline.monospacedDigit())
                        Text("of \(child.total)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 58, height: 58)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(child.done) of \(child.total) jobs done")
            }

            if !child.parts.isEmpty {
                HStack(spacing: 8) {
                    ForEach(child.parts) { part in
                        PartProgressPill(part: part)
                    }
                }
            }

            HStack(spacing: 8) {
                ParentChip(text: "\(child.starsToday) today", symbol: "star.fill", color: Theme.star.blended(with: .orange))
                ParentChip(text: "\(child.starTotal) in the jar", symbol: "star.circle.fill", color: palette.primary)
                if let streak = child.morningStreak, streak > 1 {
                    ParentChip(text: "\(streak) mornings", symbol: "flame.fill", color: .orange)
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .padding(16)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if child.waiting > 0 {
                Text("\(child.waiting)")
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(minWidth: 22, minHeight: 22)
                    .background(.orange, in: Circle())
                    .offset(x: 6, y: -6)
                    .accessibilityLabel("\(child.waiting) waiting for you")
            }
        }
        .contentShape(Rectangle())
    }
}

/// Morning, after school or bedtime, with how many are done.
struct PartProgressPill: View {
    let part: ChildDaySummary.Part
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: part.isDone ? "checkmark.circle.fill" : part.part.icon)
                    .foregroundStyle(part.isDone ? .green : palette.primary)
                Text(part.label).lineLimit(1).minimumScaleFactor(0.75)
            }
            .font(.caption.weight(.semibold))
            ProgressView(value: Double(part.done), total: Double(max(part.total, 1)))
                .tint(part.isDone ? .green : palette.primary)
            Text("\(part.done) of \(part.total)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(part.label): \(part.done) of \(part.total) done")
    }
}

/// One line in the Today so far feed.
struct ActivityRow: View {
    let item: ParentActivity
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.symbol)
                .font(.subheadline)
                .foregroundStyle(color)
                .frame(width: 30, height: 30)
                .background(color.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(item.text).font(.subheadline)
                Text(item.date.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if item.stars > 0 {
                Text("+\(item.stars)")
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(Theme.star.blended(with: .orange))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var color: Color {
        switch item.kind {
        case .star: return Theme.star.blended(with: .orange)
        case .reward: return .pink
        case .brave: return .purple
        case .cheer: return .red
        case .photo: return palette.secondary
        }
    }
}

extension Color {
    /// Half way between two colours, so stars stay readable on white.
    func blended(with other: Color) -> Color {
        let a = UIColor(self), b = UIColor(other)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return Color(red: (r1 + r2) / 2, green: (g1 + g2) / 2, blue: (b1 + b2) / 2)
    }
}
