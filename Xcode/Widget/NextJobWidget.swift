import SwiftUI
import UIKit
import WidgetKit

// The "Next job" widget for the Home Screen and Lock Screen.
// It reads the small copy of today's jobs that the app writes (WidgetSnapshot)
// and shows the next job in the part of the day it is now.

@main
struct LittleMissionsWidgets: WidgetBundle {
    var body: some Widget {
        NextJobWidget()
    }
}

struct NextJobEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?

    var status: WidgetSnapshot.Status? { snapshot?.status(at: date) }
}

struct NextJobProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextJobEntry {
        NextJobEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextJobEntry) -> Void) {
        let saved = WidgetSnapshot.load()
        completion(NextJobEntry(date: Date(), snapshot: context.isPreview ? (saved ?? .sample) : saved))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextJobEntry>) -> Void) {
        let saved = WidgetSnapshot.load()
        let now = Date()
        let entries = ([now] + WidgetSnapshot.changeTimes(after: now)).map { NextJobEntry(date: $0, snapshot: saved) }
        // The app asks for a redraw whenever a job is ticked; these entries cover the
        // moments the part of the day changes by itself.
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct NextJobWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextJob", provider: NextJobProvider()) { entry in
            NextJobView(entry: entry)
        }
        .configurationDisplayName("Next job")
        .description("Shows the next job and how many are done.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}

// MARK: - Views

private let pitchTop = Color(red: 0.13, green: 0.55, blue: 0.30)
private let pitchBottom = Color(red: 0.06, green: 0.36, blue: 0.20)

struct NextJobView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NextJobEntry

    var body: some View {
        content
            .containerBackground(for: .widget) {
                LinearGradient(colors: [pitchTop, pitchBottom], startPoint: .top, endPoint: .bottom)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .systemMedium: medium
        default: small
        }
    }

    private var status: WidgetSnapshot.Status? { entry.status }

    // MARK: Lock Screen

    private var inline: some View {
        Group {
            if let status {
                if let next = status.next {
                    Text("Next: \(next.title)")
                } else {
                    Text(status.nextPartLabel.map { "\(status.partLabel) done. Next: \($0)" } ?? "All done today")
                }
            } else {
                Text("Open Little Missions")
            }
        }
    }

    private var circular: some View {
        Group {
            if let status, status.total > 0 {
                Gauge(value: Double(status.done), in: 0...Double(status.total)) {
                    Text(status.partLabel)
                } currentValueLabel: {
                    if let next = status.next {
                        JobIcon(icon: next.icon, size: 18)
                    } else {
                        Image(systemName: "checkmark")
                    }
                }
                .gaugeStyle(.accessoryCircularCapacity)
            } else {
                Image(systemName: "star.fill")
            }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let status {
                if let next = status.next {
                    Text(status.partLabel.uppercased())
                        .font(.caption2.weight(.semibold))
                        .widgetAccentable()
                    Text(next.title)
                        .font(.headline)
                        .lineLimit(2)
                    Text("\(status.done) of \(status.total) done")
                        .font(.caption)
                } else {
                    Text("\(status.partLabel) done!")
                        .font(.headline)
                        .widgetAccentable()
                    Text(status.nextPartLabel.map { "Next: \($0)" } ?? "All done today")
                        .font(.caption)
                }
            } else {
                Text("Little Missions").font(.headline)
                Text("Open the app to see today's jobs").font(.caption).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            Spacer(minLength: 0)
            if let status {
                if let next = status.next {
                    JobIcon(icon: next.icon, size: 34)
                    Text(next.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                } else {
                    doneMessage(status)
                }
                Spacer(minLength: 0)
                progress(status)
            } else {
                openAppMessage
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 14) {
            small
            if let status, status.next != nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Then")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    if status.later.isEmpty {
                        Label("Last one!", systemImage: "flag.checkered")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    } else {
                        ForEach(Array(status.later.prefix(3).enumerated()), id: \.offset) { _, job in
                            HStack(spacing: 8) {
                                JobIcon(icon: job.icon, size: 18)
                                Text(job.title)
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                        }
                        if status.later.count > 3 {
                            Text("and \(status.later.count - 3) more")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text(status?.partLabel ?? "Little Missions")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.85))
                .textCase(.uppercase)
            Spacer(minLength: 0)
            if let name = entry.snapshot?.childName, !name.isEmpty {
                Text(name)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }
        }
    }

    private func doneMessage(_ status: WidgetSnapshot.Status) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 30))
                .foregroundStyle(.yellow)
            Text(status.total == 0 ? "No jobs now" : "\(status.partLabel) done!")
                .font(.headline)
                .foregroundStyle(.white)
            Text(status.nextPartLabel.map { "Next: \($0)" } ?? "All done today")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
        }
    }

    private func progress(_ status: WidgetSnapshot.Status) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if status.total > 0 {
                ProgressView(value: status.fraction)
                    .tint(.yellow)
                Text("\(status.done) of \(status.total) done")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    private var openAppMessage: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "star.fill")
                .font(.system(size: 28))
                .foregroundStyle(.yellow)
            Text("Open Little Missions to see today's jobs")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(3)
        }
    }
}

/// A job's picture: an SF Symbol name or an emoji, like the app's IconView.
struct JobIcon: View {
    let icon: String
    let size: CGFloat

    var body: some View {
        if !icon.isEmpty, UIImage(systemName: icon) != nil {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
                .widgetAccentable()
        } else {
            Text(icon.isEmpty ? "⭐️" : icon)
                .font(.system(size: size))
        }
    }
}
