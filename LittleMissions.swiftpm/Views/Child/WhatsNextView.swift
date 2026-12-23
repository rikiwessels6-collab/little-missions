import SwiftUI

/// "What's next": today's plan and tomorrow's, behind one button on the
/// job board, so the board itself can stay simple.
struct WhatsNextView: View {
    enum Page: String, CaseIterable, Identifiable {
        case today = "Today"
        case tomorrow = "Tomorrow"
        var id: String { rawValue }
    }

    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @State var page: Page
    let todayKey: String
    /// Asks for the spoken game plan once this sheet has closed.
    let playGamePlan: () -> Void
    /// Called when the child picks a part of the day to do its jobs.
    let openJobs: (DayPart) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Which day", selection: $page.animation(.spring(response: 0.4, dampingFraction: 0.8))) {
                    ForEach(Page.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .controlSize(.large)
                .padding(.horizontal)

                if page == .today {
                    GamePlanButton(action: {
                        playGamePlan()
                        dismiss()
                    })
                        .padding(.horizontal)
                }

                Group {
                    switch page {
                    case .today:
                        BoardView(dateKey: todayKey, isToday: true, showTomorrow: { page = .tomorrow }) { part in
                            openJobs(part)
                            dismiss()
                        }
                        .transition(.opacity)
                    case .tomorrow:
                        BoardView(dateKey: DateKey.tomorrow, isToday: false, showTomorrow: {})
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .padding(.top, 8)
            .background { ThemedPageBackground(part: DayPart.current()) }
            .navigationTitle(page == .today ? DateKey.dayName(for: todayKey) : DateKey.dayName(for: DateKey.tomorrow))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Back to my jobs") { dismiss() }
                        .font(.headline)
                }
            }
        }
    }
}

/// The three big buttons along the bottom of the job board.
struct JobsDock: View {
    let whatsNext: () -> Void
    let rest: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { buttons }
            VStack(spacing: 10) { buttons }
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    @ViewBuilder
    private var buttons: some View {
        Button(action: whatsNext) {
            Label("What's next", systemImage: "calendar")
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.cardBackground, in: Capsule())
        }
        .buttonStyle(SquishyButtonStyle())
        .foregroundStyle(.primary)
        RestButton(action: rest)
        BraveTryButton()
    }
}
