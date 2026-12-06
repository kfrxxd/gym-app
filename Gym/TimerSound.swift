import SwiftUI
import AVFoundation

/// Звук окончания отдыха (играет поверх музыки)
enum TimerSound {
    private static var player: AVAudioPlayer?

    static func play() {
        guard let url = Bundle.main.url(forResource: "timer_sound", withExtension: "wav") else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, options: [.mixWithOthers, .duckOthers])
        try? session.setActive(true)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
    }

    static func stop() {
        guard player != nil else { return }
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Выбор точного времени отдыха: минуты и секунды
struct RestPickerSheet: View {
    let title: String
    let initial: Int
    var startLabel: String = "Сохранить и запустить"
    var onSave: (Int) -> Void
    var onStart: ((Int) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 0
    @State private var seconds = 0
    @State private var loaded = false

    private var total: Int { minutes * 60 + seconds }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    TechLabel("Таймер отдыха", color: Theme.orange)
                    Text(title)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(Theme.ink)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                .padding(.top, 22)

                Text(timeString(total))
                    .font(.system(size: 52, weight: .semibold).monospacedDigit())
                    .foregroundColor(Theme.ink)

                HStack(spacing: 0) {
                    Picker("Минуты", selection: $minutes) {
                        ForEach(0..<16, id: \.self) { m in
                            Text("\(m) мин").tag(m)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    Picker("Секунды", selection: $seconds) {
                        ForEach(0..<60, id: \.self) { s in
                            Text("\(s) сек").tag(s)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                    .clipped()
                }
                .frame(height: 150)

                HStack(spacing: 8) {
                    ForEach([60, 90, 120, 180, 300], id: \.self) { v in
                        Button(timeString(v)) {
                            minutes = v / 60
                            seconds = v % 60
                        }
                        .buttonStyle(PillButton(dark: false))
                    }
                }

                if let start = onStart {
                    Button(startLabel) {
                        start(total)
                        dismiss()
                    }
                    .buttonStyle(PrimaryButton())
                }
                Button("Сохранить") {
                    onSave(total)
                    dismiss()
                }
                .buttonStyle(InkButton())
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            if !loaded {
                minutes = min(15, initial / 60)
                seconds = initial % 60
                loaded = true
            }
        }
    }
}
