import SwiftUI

/// Вкладки программ на главном экране
struct PlanTabsBar: View {
    @EnvironmentObject var store: Store
    var onImport: () -> Void

    @State private var renameID: UUID?
    @State private var renameText = ""
    @State private var showRename = false
    @State private var deleteID: UUID?
    @State private var deleteName = ""
    @State private var showDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.planTabs) { t in
                        Button {
                            withAnimation(.spring(response: 0.35)) { store.switchTab(t.id) }
                        } label: {
                            Text(t.name)
                                .font(.system(size: 14, weight: .semibold))
                                .lineLimit(1)
                                .foregroundColor(t.isCurrent ? .white : Theme.ink)
                                .padding(.horizontal, 14)
                                .frame(height: 36)
                                .background(
                                    Capsule().fill(t.isCurrent ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(Color.white))
                                )
                                .overlay(
                                    Capsule().stroke(t.isCurrent ? Theme.orange : Color.clear, lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                renameID = t.id
                                renameText = t.name
                                showRename = true
                            } label: {
                                Label("Переименовать", systemImage: "pencil")
                            }
                            Button {
                                store.moveTab(t.id, by: -1)
                            } label: {
                                Label("Левее", systemImage: "arrow.left")
                            }
                            Button {
                                store.moveTab(t.id, by: 1)
                            } label: {
                                Label("Правее", systemImage: "arrow.right")
                            }
                            Button(role: .destructive) {
                                deleteID = t.id
                                deleteName = t.name
                                showDelete = true
                            } label: {
                                Label("Удалить вкладку", systemImage: "trash")
                            }
                        }
                    }

                    Menu {
                        Button {
                            store.newEmptyPlan()
                        } label: {
                            Label("Пустой план", systemImage: "square.and.pencil")
                        }
                        Button {
                            store.resetProgram()
                        } label: {
                            Label("Стандартный план", systemImage: "list.bullet.rectangle")
                        }
                        Button {
                            onImport()
                        } label: {
                            Label("Импорт (файл, Word, PDF, текст)", systemImage: "tray.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.black)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Theme.gradient))
                    }
                }
                .padding(.vertical, 2)
            }
            if store.planTabs.count > 1 {
                Text("Удерживай вкладку — переименовать, переставить или удалить")
                    .font(.caption2)
                    .foregroundColor(Theme.muted)
            }
        }
        .alert("Название вкладки", isPresented: $showRename) {
            TextField("Название", text: $renameText)
            Button("Сохранить") {
                if let id = renameID { store.renameTab(id, name: renameText) }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Удалить «\(deleteName)»?", isPresented: $showDelete) {
            Button("Удалить", role: .destructive) {
                if let id = deleteID { store.deleteTab(id) }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("План и отметки в нём удалятся. Прогресс (максимумы) сохранится.")
        }
    }
}

/// Подтверждение полного сброса
struct FullResetModifier: ViewModifier {
    @EnvironmentObject var store: Store
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.alert("Полный сброс?", isPresented: $isPresented) {
            Button("Удалить всё", role: .destructive) { store.fullReset() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Удалятся ВСЕ программы и вкладки, отметки, прогресс и максимумы, цели, вес тела и лайфхаки. Отменить нельзя. Если нужно — сначала сделай «Резервную копию» в «Мой план».")
        }
    }
}

extension View {
    func fullResetAlert(_ isPresented: Binding<Bool>) -> some View {
        modifier(FullResetModifier(isPresented: isPresented))
    }
}
