import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @State private var showReset = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header

                        if let next = store.nextWorkout {
                            NavigationLink(value: next.id) {
                                NextCard(workout: next)
                            }
                            .buttonStyle(.plain)
                        } else {
                            finishedCard
                        }

                        TechLabel("Все тренировки").padding(.top, 8)

                        ForEach(store.workouts) { w in
                            NavigationLink(value: w.id) {
                                WorkoutRow(workout: w, isNext: w.id == store.nextWorkout?.id)
                            }
                            .buttonStyle(.plain)
                        }

                        Button("Сбросить программу", role: .destructive) {
                            showReset = true
                        }
                        .font(.footnote)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 12)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 40)
                }
            }
            .navigationDestination(for: UUID.self) { id in
                WorkoutView(workoutID: id)
            }
            .toolbar(.hidden, for: .navigationBar)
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
            TechLabel("Блок 02 · Акцент на верх", color: Theme.orange)
            HStack(alignment: .center) {
                Text("СИЛА")
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                Spacer()
                ProgressRing(progress: store.progress,
                             label: "\(store.doneCount)/\(store.workouts.count)")
            }
            Text("Старт: жим 60×4 · присед 72,5×4")
                .font(.subheadline)
                .foregroundColor(Theme.dim)
        }
        .padding(.top, 16)
    }

    private var finishedCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 34))
                .foregroundStyle(Theme.gradient)
            Text("Блок пройден")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
            Text("Посмотри прогресс на второй вкладке.")
                .foregroundColor(Theme.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

struct NextCard: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("СЛЕДУЮЩАЯ")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(2)
                Spacer()
                Text(String(format: "#%02ld", workout.number))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
            }
            .foregroundColor(.black.opacity(0.7))

            Text(workout.title)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundColor(.black)

            Text(workout.subtitle)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.black.opacity(0.7))

            HStack(spacing: 8) {
                Chip(text: "\(workout.exercises.count) упр.")
                Chip(text: "\(workout.totalSets) подх.")
                if workout.legDay {
                    Chip(text: "Ноги")
                }
                Spacer()
                Image(systemName: "arrow.right.circle.fill")
                    .font(.system(size: 36))
                    .foregroundColor(.black)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Theme.gradient)
        )
        .shadow(color: Theme.orange.opacity(0.45), radius: 24, y: 10)
    }
}

struct WorkoutRow: View {
    let workout: Workout
    let isNext: Bool

    var body: some View {
        HStack(spacing: 14) {
            Text(String(format: "%02ld", workout.number))
                .font(.system(size: 22, weight: .bold, design: .monospaced))
                .foregroundColor(workout.completedAt != nil ? Theme.orange : .white)
                .frame(width: 40, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                Text(workout.title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text(workout.subtitle)
                    .font(.footnote)
                    .foregroundColor(Theme.dim)
            }

            Spacer()

            if let date = workout.completedAt {
                VStack(alignment: .trailing, spacing: 2) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.gradient)
                    Text(date.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(Theme.dim)
                }
            } else if isNext {
                Chip(text: "Далее", dark: false)
            } else {
                Image(systemName: "chevron.right")
                    .foregroundColor(Theme.dim)
            }
        }
        .glassCard(radius: 18)
        .opacity(workout.completedAt != nil ? 0.75 : 1)
    }
}
