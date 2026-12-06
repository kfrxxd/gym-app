import SwiftUI

@main
struct GymApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .tint(Theme.orange)
                .onAppear {
                    NotificationHandler.shared.register()
                    store.requestNotifications()
                }
        }
    }
}

enum AppTab {
    case program
    case hacks
    case library
    case stats
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab: AppTab = .program

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .program:
                    HomeView()
                case .hacks:
                    HacksView()
                case .library:
                    LibraryView()
                case .stats:
                    StatsView()
                }
            }

            if tab != .program || store.homePath.isEmpty {
                FloatingBar(tab: $tab)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay {
            if store.alarmRinging {
                AlarmOverlay()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.alarmRinging)
        .animation(.spring(response: 0.35), value: store.homePath.isEmpty)
    }
}

struct FloatingBar: View {
    @EnvironmentObject var store: Store
    @Binding var tab: AppTab

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                barButton(.program, icon: "house.fill", title: "Программа")
                barButton(.hacks, icon: "play.rectangle.fill", title: "Лайфхаки")
                barButton(.library, icon: "figure.strengthtraining.traditional", title: "База")
                barButton(.stats, icon: "chart.bar.fill", title: "Прогресс")
            }
            .padding(6)
            .background(Capsule().fill(Theme.ink))
            .shadow(color: .black.opacity(0.2), radius: 16, y: 8)

            Spacer()

            Button {
                if let next = store.nextWorkout {
                    tab = .program
                    store.homePath = [next.id]
                }
            } label: {
                Image(systemName: "play.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 60, height: 60)
                    .background(Circle().fill(Theme.gradient))
                    .shadow(color: Theme.orange.opacity(0.45), radius: 14, y: 6)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private func barButton(_ t: AppTab, icon: String, title: String) -> some View {
        let selected = tab == t
        Button {
            withAnimation(.spring(response: 0.35)) { tab = t }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                if selected {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .foregroundColor(selected ? Theme.ink : Color.white.opacity(0.7))
            .padding(.horizontal, selected ? 13 : 10)
            .frame(height: 46)
            .background(Capsule().fill(selected ? Theme.bg : Color.clear))
        }
        .buttonStyle(.plain)
    }
}
