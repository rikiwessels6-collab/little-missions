import SwiftUI
import AVFoundation
import AudioToolbox

/// Parent settings for the wake-up alarm and the spoken morning briefing.
struct MorningSettingsView: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var alarm = WakeAlarm.shared
    @ObservedObject private var sync = CloudSync.shared
    @State private var settings = AppSettings()
    @State private var loaded = false
    @State private var player: AVAudioPlayer?

    var body: some View {
        Form {
            if sync.role == .parent {
                Section {
                    Label("The alarm rings on your child's iPad. You can change the times here, and they reach the iPad when it syncs.",
                          systemImage: "info.circle")
                }
            }

            Section {
                Toggle("Wake-up alarm", isOn: $settings.alarmOn)
                    .onChange(of: settings.alarmOn) { _, on in
                        if on { Task { await alarm.requestPermission() } }
                    }
                if alarm.permissionDenied && settings.alarmOn {
                    Label("Alarms are turned off for Little Missions. Turn them on in the Settings app under Little Missions.",
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                ForEach(TileBoard.allCases) { board in
                    DatePicker(selection: Binding(
                        get: { TimeFormat.date(from: settings.wakeMinute(for: board)) },
                        set: { settings.wakeMinutes[board.rawValue] = TimeFormat.minuteOfDay(from: $0) }
                    ), displayedComponents: .hourAndMinute) {
                        Label(board.label, systemImage: board.icon)
                    }
                }
                Picker("Sound", selection: $settings.wakeSound) {
                    ForEach(WakeSound.allCases) { Text($0.label).tag($0) }
                }
                Button {
                    preview(settings.wakeSound)
                } label: {
                    Label("Play the sound", systemImage: "play.circle")
                }
            } header: {
                Text("Wake-up alarm")
            } footer: {
                Text(alarmFooter)
            }

            Section {
                Picker("Morning briefing", selection: $settings.briefingMode) {
                    ForEach(BriefingMode.allCases) { Text($0.label).tag($0) }
                }
                Button {
                    save()
                    MorningBriefing.shared.show()
                } label: {
                    Label("Hear it now", systemImage: "megaphone.fill")
                }
                .disabled(sync.role == .parent)
            } header: {
                Text("Morning briefing")
            } footer: {
                Text("A short game plan read out loud, with pictures: the day, school or holiday, the morning jobs, events like footy training, and any new cheer from home. \"Plays in the morning\" starts it by itself once, around wake-up time. There is always a big Today's game plan button on the morning board.")
            }
        }
        .navigationTitle("Morning")
        .onAppear {
            if !loaded {
                settings = store.settings
                loaded = true
            }
        }
        .onDisappear {
            player?.stop()
            save()
        }
    }

    private var alarmFooter: String {
        if WakeAlarm.supportsRealAlarms {
            return "The iPad picks the time for each morning from the planner. It rings like a real alarm, even when the iPad is on silent or in a Focus. Keep the iPad charged and the volume up."
        }
        return "The iPad picks the time for each morning from the planner. On this version of iPadOS it is a notification with a sound, so it stays quiet on silent or in a Focus, and plays the sound once. Updating to iPadOS 26 makes it ring like a real alarm."
    }

    private func save() {
        guard loaded else { return }
        if settings != store.settings {
            store.updateSettings(settings)
            WakeAlarm.shared.reschedule(store)
        }
    }

    private func preview(_ sound: WakeSound) {
        guard let url = Bundle.main.url(forResource: sound.fileName, withExtension: nil) else {
            AudioServicesPlaySystemSound(1005)
            return
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
    }
}
