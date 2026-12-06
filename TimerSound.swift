import SwiftUI
import AVFoundation
import AudioToolbox
import UserNotifications

/// Будильник отдыха.
/// Пока идёт отдых, тихий звук держит приложение активным в фоне,
/// поэтому сигнал звучит вовремя и громко даже при выключенном экране.
enum TimerSound {
    private static var keepAlive: AVAudioPlayer?
    private static var alarm: AVAudioPlayer?
    private static var vibrateTimer: Timer?
    private static var ringWork: DispatchWorkItem?

    /// Вызывается, когда сигнал начал звучать (в том числе в фоне)
    static var onRing: (() -> Void)?

    private static func activateSession(duck: Bool) {
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions = duck ? [.mixWithOthers, .duckOthers] : [.mixWithOthers]
        try? session.setCategory(.playback, mode: .default, options: options)
        try? session.setActive(true)
    }

    /// Запустить вместе с таймером: сигнал прозвучит через `seconds`
    static func arm(after seconds: TimeInterval) {
        stop()
        activateSession(duck: false)
        if let u = Bundle.main.url(forResource: "silence", withExtension: "wav"),
           let p = try? AVAudioPlayer(contentsOf: u) {
            p.numberOfLoops = -1
            p.volume = 0.01
            p.play()
            keepAlive = p
        }
        if let u = Bundle.main.url(forResource: "timer_sound", withExtension: "wav"),
           let a = try? AVAudioPlayer(contentsOf: u) {
            a.numberOfLoops = 3
            a.volume = 1
            a.prepareToPlay()
            a.play(atTime: a.deviceCurrentTime + max(0.1, seconds))
            alarm = a
        }
        let work = DispatchWorkItem { ring() }
        ringWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.1, seconds), execute: work)
    }

    /// Сигнал начался: приглушить музыку, вибрировать
    private static func ring() {
        activateSession(duck: true)
        if alarm?.isPlaying != true { alarm?.play() }
        var count = 0
        vibrateTimer?.invalidate()
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        vibrateTimer = Timer.scheduledTimer(withTimeInterval: 1.3, repeats: true) { t in
            count += 1
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            if count >= 20 {
                t.invalidate()
                stop()
            }
        }
        onRing?()
    }

    /// Сыграть сразу (например, если время уже вышло)
    static func play() {
        arm(after: 0.1)
    }

    static func stop() {
        ringWork?.cancel()
        ringWork = nil
        vibrateTimer?.invalidate()
        vibrateTimer = nil
        alarm?.stop()
        alarm = nil
        keepAlive?.stop()
        keepAlive = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Кнопка «Стоп» в уведомлении и нажатие на уведомление
final class NotificationHandler: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationHandler()
    static let stopNotice = Notification.Name("sportwith.stopAlarm")

    func register() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let stop = UNNotificationAction(identifier: "STOP", title: "Стоп", options: [.destructive])
        let cat = UNNotificationCategory(identifier: "REST", actions: [stop], intentIdentifiers: [], options: [])
        center.setNotificationCategories([cat])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async {
            TimerSound.stop()
            NotificationCenter.default.post(name: NotificationHandler.stopNotice, object: nil)
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        // Приложение открыто — показываем свой большой «СТОП» вместо баннера
        completionHandler([])
    }
}

/// Большая кнопка «СТОП» поверх всего экрана
struct AlarmOverlay: View {
    @EnvironmentObject var store: Store

    var body: some View {
        ZStack {
            Color.black.opacity(0.88).ignoresSafeArea()
            VStack(spacing: 26) {
                Text("Отдых окончен")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundColor(.white)
                if !store.restName.isEmpty {
                    Text("Следующий подход: \(store.restName)")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                }
                Button {
                    store.stopAlarm()
                } label: {
                    Text("СТОП")
                        .font(.system(size: 34, weight: .heavy))
                        .foregroundColor(.black)
                        .frame(width: 190, height: 190)
                        .background(Circle().fill(Theme.gradient))
                        .shadow(color: Theme.orange.opacity(0.6), radius: 30)
                }
                .buttonStyle(.plain)
                Text("Нажми в любом месте")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(30)
        }
        .contentShape(Rectangle())
        .onTapGesture { store.stopAlarm() }
        .transition(.opacity)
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
