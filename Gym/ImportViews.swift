import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ImportPreview: Identifiable {
    let id = UUID()
    let result: ImportResult

    var workouts: [Workout] { result.workouts }

    var summary: String {
        let ex = workouts.reduce(0) { $0 + $1.exercises.count }
        let titles = workouts.prefix(4).map { "• \($0.title)" }.joined(separator: "\n")
        let more = workouts.count > 4 ? "\n…" : ""
        var head = ""
        if let n = result.name { head += "«\(n)»\n" }
        if result.notes != nil { head += "С примечаниями и подсказками\n" }
        return "\(head)Тренировок: \(workouts.count), упражнений: \(ex)\n\(titles)\(more)"
    }
}

struct ImportExportCard: View {
    @EnvironmentObject var store: Store
    @State private var showPicker = false
    @State private var showText = false
    @State private var preview: ImportPreview?
    @State private var errorText: String?
    @State private var sharing: ShareItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TechLabel("Загрузить план")
            Text("Из файла .sportwith (от друга или резервной копии), Word (.docx), PDF или текста — с примечаниями и подсказками. Можно заменить текущий план или добавить к нему.")
                .font(.footnote)
                .foregroundColor(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                actionButton("Файл / Word / PDF", icon: "doc.fill") { showPicker = true }
                actionButton("Текст", icon: "text.alignleft") { showText = true }
            }

        }
        .lightCard()
        .fileImporter(isPresented: $showPicker,
                      allowedContentTypes: [.pdf, .json, .plainText, .data, UTType(filenameExtension: "docx") ?? .data],
                      allowsMultipleSelection: false) { result in
            handlePicked(result)
        }
        .sheet(isPresented: $showText) {
            TextImportSheet { result in
                show(result)
            }
        }
        .sheet(item: $sharing) { item in
            ActivityView(items: [item.url])
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("Найдена программа",
                            isPresented: Binding(get: { preview != nil },
                                                 set: { if !$0 { preview = nil } }),
                            titleVisibility: .visible,
                            presenting: preview) { p in
            Button("Заменить программу", role: .destructive) { store.applyImport(p.result, replace: true) }
            Button("Добавить к программе") { store.applyImport(p.result, replace: false) }
            Button("Отмена", role: .cancel) {}
        } message: { p in
            Text(p.summary)
        }
        .alert("Импорт", isPresented: Binding(get: { errorText != nil },
                                              set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
    }

    private func actionButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .foregroundColor(Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 70)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.black.opacity(0.05)))
        }
        .buttonStyle(.plain)
    }

    private func show(_ result: ImportResult) {
        let list = result.workouts
        // даём закрыться окну выбора, потом показываем вопрос
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            if list.isEmpty {
                errorText = "Не нашёл тренировок. Проверь формат: «Название вес подходыxповторы», например «Жим лёжа 60 5x3»."
            } else {
                preview = ImportPreview(result: result)
            }
        }
    }

    private func handlePicked(_ result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            show(ImportResult(workouts: []))
            return
        }
        show(ImportExport.importData(data))
    }
}

struct TextImportSheet: View {
    var onParsed: (ImportResult) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var failed = false

    private let example = """
    Тренировка 1: Ноги + Жим
    Приседания со штангой 62,5 4x5
    Жим лёжа 50 5x3
    Гиперэкстензия 3x12
    Пресс 2x макс

    Тренировка 2: Верх
    Жим лёжа 55 5x3
    Махи гантелями 6 3x12
    """

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TechLabel("Импорт из текста", color: Theme.orange)
                        .padding(.top, 24)
                    Text("Вставь программу")
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(-0.8)
                        .foregroundColor(Theme.ink)
                    Text("Каждое упражнение — отдельной строкой: название, вес, подходы×повторы. Новая тренировка начинается со строки «Тренировка 2» или «II». Пример:")
                        .font(.footnote)
                        .foregroundColor(Theme.muted)
                    Text(example)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(Theme.ink.opacity(0.7))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.6)))

                    TextEditor(text: $text)
                        .font(.system(size: 15))
                        .frame(minHeight: 220)
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))

                    HStack {
                        Button("Вставить из буфера") {
                            if let s = UIPasteboard.general.string { text = s }
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.orange)
                        Spacer()
                        Button("Пример") { text = example }
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }

                    if failed {
                        Text("Не нашёл упражнений — проверь формат.")
                            .font(.footnote)
                            .foregroundColor(.red)
                    }

                    Button("Распознать") {
                        let list = ImportExport.parsePlan(text)
                        if list.workouts.isEmpty {
                            failed = true
                        } else {
                            onParsed(list)
                            dismiss()
                        }
                    }
                    .buttonStyle(InkButton())
                    .padding(.bottom, 30)
                }
                .padding(.horizontal, 20)
            }
        }
    }
}
