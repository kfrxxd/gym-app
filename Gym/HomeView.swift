import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var showReset = false
    @State private var showPlan = false

    var body: some View {
        NavigationStack(path: $store.homePath) {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header

                        if let next = store.nextWorkout {
                            NavigationLink(value: next.id) {
                                HeroCard(workout: next)
                            }
                            .buttonStyle(.plain)
                        } else if store.workouts.isEmpty {
                            emptyPlanCard
                        } else {
                            finishedCard
                        }

                        BlocksCard()

                        if !store.planNotes.isEmpty {
                            NotesCard(notes: store.planNotes)
                        }

                        Text("Программа")
                            .font(.system(size: 28, weight: .semibold))
                            .tracking(-0.8)
                            .foregroundColor(Theme.ink)
                            .padding(.top, 6)

                        ForEach(store.workouts) { w in
                            NavigationLink(value: w.id) {
                                WorkoutRow(workout: w, isNext: w.id == store.nextWorkout?.id)
                            }
                            .buttonStyle(.plain)
                        }

                        ContactCard()
                            .padding(.top, 6)

                        Button("Сбросить программу", role: .destructive) {
                            showReset = true
                        }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 120)
                }
            }
            .navigationDestination(for: UUID.self) { id in
                WorkoutView(workoutID: id)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showPlan) {
                PlanSheet()
                    .environmentObject(store)
            }
            .confirmationDialog("Сбросить отметки и веса во всех тренировках?",
                                isPresented: $showReset,
                                titleVisibility: .visible) {
                Button("Сбросить", role: .destructive) { store.resetProgram() }
                Button("Отмена", role: .cancel) {}
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("SPORTWITH")
                    .font(.system(size: 13, weight: .heavy))
                    .tracking(3)
                    .foregroundColor(Theme.orange)
                Spacer()
                Button {
                    showPlan = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13, weight: .bold))
                        Text("Мой план")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Capsule().fill(Theme.ink))
                }
                .buttonStyle(.plain)
            }
            Text(store.planName)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.muted)
                .lineLimit(1)
            HStack(alignment: .top, spacing: 6) {
                Text(russianDayTitle())
                    .font(.system(size: 40, weight: .semibold))
                    .tracking(-1.4)
                    .foregroundColor(Theme.ink)
                Text("\(store.doneCount)/\(store.workouts.count)")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.muted)
                    .padding(.top, 6)
                Spacer()
            }
        }
        .padding(.top, 14)
    }

    private var emptyPlanCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Theme.gradient)
            Text("План пуст")
                .font(.system(size: 32, weight: .semibold))
                .tracking(-1)
                .foregroundColor(.white)
            Text("Добавь тренировки или загрузи готовый план в разделе «Мой план».")
                .foregroundColor(.white.opacity(0.55))
            Button("Открыть «Мой план»") { showPlan = true }
                .buttonStyle(PrimaryButton())
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    private var finishedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 30))
                .foregroundStyle(Theme.gradient)
            Text("Блок пройден")
                .font(.system(size: 32, weight: .semibold))
                .tracking(-1)
                .foregroundColor(.white)
            Text("Загляни во вкладку «Прогресс».")
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }
}

struct HeroCard: View {
    let workout: Workout

    private var filled: Int {
        guard workout.totalSets > 0 else { return 0 }
        return Int((12.0 * Double(workout.doneSets) / Double(workout.totalSets)).rounded())
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Text(String(format: "ТРЕНИРОВКА %02ld", workout.number))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundColor(Theme.orange)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.bg))
                }
                Text(workout.title)
                    .font(.system(size: 38, weight: .semibold))
                    .tracking(-1.2)
                    .foregroundColor(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(workout.subtitle) / \(workout.exercises.count) упр.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.55))
                Spacer(minLength: 70)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)

            BlockColumns(heights: [1, 3, 2, 4, 2], filled: filled, size: 26)
                .padding(.trailing, 18)
                .offset(y: 8)
        }
        .frame(minHeight: 240)
        .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Theme.ink))
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 20, y: 10)
    }
}

struct BlocksCard: View {
    @EnvironmentObject var store: Store

    private func color(_ w: Workout) -> Color {
        if w.doneSets == 0 { return Color.black.opacity(0.06) }
        return w.legDay ? Theme.orange : Theme.ink
    }

    var body: some View {
        let totalDone = store.workouts.reduce(0) { $0 + $1.doneSets }
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(totalDone)")
                    .font(.system(size: 44, weight: .semibold))
                    .tracking(-1.5)
                    .foregroundColor(Theme.ink)
                Text("подходов")
                    .font(.system(size: 30, weight: .regular))
                    .tracking(-1)
                    .foregroundColor(Theme.muted)
                Spacer()
            }
            Text(totalDone == 0 ? "Начни первую тренировку блока" : "Закрыто в этом блоке. Так держать!")
                .font(.footnote)
                .foregroundColor(Theme.muted)

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(store.workouts) { w in
                    VStack(spacing: 4) {
                        let n = max(1, Int((Double(w.doneSets) / 4.0).rounded(.up)))
                        ForEach(0..<min(n, 7), id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(color(w))
                                .frame(height: 18)
                        }
                        Text(String(format: "%02ld", w.number))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(Theme.muted)
                            .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 180, alignment: .bottom)

            HStack(spacing: 14) {
                legend(Theme.orange, "Ноги + жим")
                legend(Theme.ink, "Верх")
            }
        }
        .lightCard()
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10)
            Text(t).font(.caption).foregroundColor(Theme.muted)
        }
    }
}

struct WorkoutRow: View {
    let workout: Workout
    let isNext: Bool

    private var done: Bool { workout.completedAt != nil }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(String(format: "%02ld", workout.number))
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(isNext ? Theme.orange : Color.white.opacity(0.4))
                    if isNext {
                        Text("ДАЛЕЕ")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(1)
                            .foregroundColor(.black)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Theme.gradient))
                    }
                    if let date = workout.completedAt {
                        Text(date.formatted(.dateTime.day().month(.abbreviated)))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(Color.white.opacity(0.4))
                    }
                }
                Text(workout.title)
                    .font(.system(size: 24, weight: .semibold))
                    .tracking(-0.7)
                    .foregroundColor(done ? Color.white.opacity(0.5) : .white)
                Text(workout.subtitle)
                    .font(.system(size: 13))
                    .foregroundColor(Color.white.opacity(0.45))
            }
            Spacer()
            CheckBox(done: done, dark: true)
        }
        .darkCard(radius: 26)
    }
}

struct ContactCard: View {
    var body: some View {
        Link(destination: URL(string: "https://t.me/kojnn")!) {
            HStack(spacing: 14) {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(Theme.gradient))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Написать")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(Theme.ink)
                    Text("Telegram · @kojnn")
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.ink)
            }
            .lightCard()
        }
    }
}
