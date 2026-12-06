import SwiftUI

// MARK: - Справочник упражнений (free-exercise-db, общественное достояние)

struct LibExercise: Identifiable, Codable, Hashable {
    let id: String
    let n: String          // название (англ.)
    let r: String          // название (рус.)
    let p: [String]        // основные мышцы
    let s: [String]        // вспомогательные мышцы
    let e: String          // оборудование
    let l: String          // уровень
    let c: String          // категория
    let i: [String]        // инструкция (англ.)
    let img: [String]      // фото

    var imageURLs: [URL] {
        img.compactMap { URL(string: "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/" + $0) }
    }
}

enum Library {
    static let all: [LibExercise] = {
        guard let url = Bundle.main.url(forResource: "exercises_lib", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([LibExercise].self, from: data) else { return [] }
        return list
    }()

    static let muscleRu: [String: String] = [
        "abdominals": "Пресс", "abductors": "Отводящие бедра", "adductors": "Приводящие бедра",
        "biceps": "Бицепс", "calves": "Икры", "chest": "Грудь", "forearms": "Предплечья",
        "glutes": "Ягодицы", "hamstrings": "Бицепс бедра", "lats": "Широчайшие",
        "lower back": "Поясница", "middle back": "Середина спины", "neck": "Шея",
        "quadriceps": "Квадрицепс", "shoulders": "Плечи", "traps": "Трапеции", "triceps": "Трицепс"
    ]
    static let equipmentRu: [String: String] = [
        "barbell": "Штанга", "dumbbell": "Гантели", "other": "Другое", "body only": "Свой вес",
        "cable": "Блок", "machine": "Тренажёр", "kettlebells": "Гири", "bands": "Резинки",
        "medicine ball": "Медбол", "exercise ball": "Фитбол", "foam roll": "Ролик", "e-z curl bar": "EZ-гриф"
    ]
    static let levelRu: [String: String] = ["beginner": "Новичок", "intermediate": "Средний", "expert": "Опытный"]
    static let categoryRu: [String: String] = [
        "strength": "Сила", "stretching": "Растяжка", "plyometrics": "Плиометрика",
        "powerlifting": "Пауэрлифтинг", "olympic weightlifting": "Тяжёлая атлетика",
        "strongman": "Стронгмен", "cardio": "Кардио"
    ]

    struct Group: Identifiable, Hashable {
        let id: String
        let title: String
        let muscles: [String]
    }

    static let groups: [Group] = [
        Group(id: "all", title: "Все", muscles: []),
        Group(id: "chest", title: "Грудь", muscles: ["chest"]),
        Group(id: "back", title: "Спина", muscles: ["lats", "middle back", "lower back", "traps"]),
        Group(id: "shoulders", title: "Плечи", muscles: ["shoulders"]),
        Group(id: "arms", title: "Руки", muscles: ["biceps", "triceps", "forearms"]),
        Group(id: "legs", title: "Ноги", muscles: ["quadriceps", "hamstrings", "calves", "glutes", "adductors", "abductors"]),
        Group(id: "abs", title: "Пресс", muscles: ["abdominals"]),
        Group(id: "stretch", title: "Растяжка", muscles: [])
    ]

    static func muscles(_ list: [String]) -> String {
        list.map { muscleRu[$0] ?? $0 }.joined(separator: ", ")
    }

    /// Поисковая строка из названия упражнения в программе
    static func query(from name: String) -> String {
        let stop: Set<String> = ["с", "на", "в", "к", "и", "лёжа", "лежа", "сидя", "стоя", "—", "-"]
        let words = name.lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 1 && !stop.contains($0) }
        return words.prefix(2).joined(separator: " ")
    }

    static func matches(_ e: LibExercise, _ q: String) -> Bool {
        let words = q.lowercased().replacingOccurrences(of: "ё", with: "е")
            .split(separator: " ").map(String.init).filter { !$0.isEmpty }
        guard !words.isEmpty else { return true }
        let hay = (e.r + " " + e.n).lowercased().replacingOccurrences(of: "ё", with: "е")
        return words.allSatisfy { hay.contains($0) }
    }
}

struct LibraryView: View {
    @EnvironmentObject var store: Store
    var initialQuery: String = ""
    var showsClose = false

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var group = "all"
    @State private var selected: LibExercise?
    @State private var loaded = false

    private var results: [LibExercise] {
        let g = Library.groups.first { $0.id == group }
        return Library.all.filter { e in
            if group == "stretch" {
                if e.c != "stretching" { return false }
            } else if let g = g, !g.muscles.isEmpty {
                if !e.p.contains(where: { g.muscles.contains($0) }) { return false }
            }
            return Library.matches(e, query)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("SPORTWITH")
                                    .font(.system(size: 13, weight: .heavy))
                                    .tracking(3)
                                    .foregroundColor(Theme.orange)
                                Text("Справочник")
                                    .font(.system(size: 40, weight: .semibold))
                                    .tracking(-1.4)
                                    .foregroundColor(Theme.ink)
                            }
                            Spacer()
                            if showsClose {
                                Button {
                                    dismiss()
                                } label: {
                                    Image(systemName: "xmark")
                                }
                                .buttonStyle(PillButton(dark: false))
                            }
                        }
                        .padding(.top, 14)

                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(Theme.muted)
                            TextField("Поиск: \(Library.all.count) упражнений", text: $query)
                                .autocorrectionDisabled()
                            if !query.isEmpty {
                                Button {
                                    query = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(Theme.muted)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 46)
                        .background(Capsule().fill(Color.white))

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Library.groups) { g in
                                    Button {
                                        group = g.id
                                    } label: {
                                        Text(g.title)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(group == g.id ? .white : Theme.ink)
                                            .padding(.horizontal, 14)
                                            .frame(height: 34)
                                            .background(Capsule().fill(group == g.id ? Theme.ink : Color.white))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        Text("Найдено: \(results.count)")
                            .font(.caption)
                            .foregroundColor(Theme.muted)

                        ForEach(results) { e in
                            Button {
                                selected = e
                            } label: {
                                LibRow(e: e)
                            }
                            .buttonStyle(.plain)
                        }

                        Text("Фото и описания: free-exercise-db (общественное достояние). Фото загружаются из интернета и сохраняются на телефоне.")
                            .font(.caption2)
                            .foregroundColor(Theme.muted)
                            .padding(.top, 8)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 120)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $selected) { e in
                LibDetail(e: e)
                    .environmentObject(store)
            }
            .onAppear {
                if !loaded {
                    query = initialQuery
                    loaded = true
                }
            }
        }
    }
}

struct LibRow: View {
    let e: LibExercise

    var body: some View {
        HStack(spacing: 12) {
            CachedImage(url: e.imageURLs.first, fill: true)
            .frame(width: 66, height: 48)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(e.r)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.ink)
                    .lineLimit(2)
                Text(Library.muscles(e.p) + (e.e.isEmpty ? "" : " · " + (Library.equipmentRu[e.e] ?? e.e)))
                    .font(.caption)
                    .foregroundColor(Theme.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Theme.muted)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
    }
}

/// Два фото, которые сменяют друг друга — получается движение
struct FlipImages: View {
    let urls: [URL]
    @State private var index = 0
    private let tick = Timer.publish(every: 0.9, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            ForEach(Array(urls.enumerated()), id: \.offset) { item in
                CachedImage(url: item.element)
                .opacity(item.offset == index ? 1 : 0)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: index)
        .onReceive(tick) { _ in
            if urls.count > 1 { index = (index + 1) % urls.count }
        }
    }
}

struct LibDetail: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let e: LibExercise
    @State private var showAdd = false
    @State private var ru: [String]?
    @State private var showOriginal = false
    @State private var translating = false

    private var steps: [String] { (showOriginal ? nil : ru) ?? e.i }


    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(e.r)
                                .font(.system(size: 26, weight: .semibold))
                                .tracking(-0.6)
                                .foregroundColor(Theme.ink)
                            Text(e.n)
                                .font(.footnote)
                                .foregroundColor(Theme.muted)
                        }
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .buttonStyle(PillButton(dark: false))
                    }
                    .padding(.top, 20)

                    FlipImages(urls: e.imageURLs)
                        .frame(maxWidth: .infinity)
                        .frame(height: 230)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            if let l = Library.levelRu[e.l] { tag(l) }
                            if !e.e.isEmpty { tag(Library.equipmentRu[e.e] ?? e.e) }
                            if let c = Library.categoryRu[e.c] { tag(c) }
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        TechLabel("Мышцы")
                        MuscleMap(primary: Set(e.p), secondary: Set(e.s))
                            .frame(height: 220)
                        HStack(spacing: 14) {
                            legend(Theme.orange, "Основные: " + Library.muscles(e.p))
                        }
                        if !e.s.isEmpty {
                            legend(Theme.amber.opacity(0.55), "Помогают: " + Library.muscles(e.s))
                        }
                    }
                    .lightCard()

                    HStack(spacing: 8) {
                        Button {
                            showAdd = true
                        } label: {
                            Label("В тренировку", systemImage: "plus")
                        }
                        .buttonStyle(PrimaryButton())
                        Button {
                            var c = URLComponents(string: "https://www.youtube.com/results")
                            c?.queryItems = [URLQueryItem(name: "search_query", value: e.r + " техника")]
                            if let u = c?.url { openURL(u) }
                        } label: {
                            Label("Видео", systemImage: "play.rectangle.fill")
                        }
                        .buttonStyle(InkButton())
                    }

                    if !e.i.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                TechLabel(ru != nil && !showOriginal ? "Как делать" : "Как делать (англ.)")
                                Spacer()
                                if translating {
                                    ProgressView().scaleEffect(0.7)
                                } else if ru != nil {
                                    Button(showOriginal ? "По-русски" : "Оригинал") {
                                        showOriginal.toggle()
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.orange)
                                } else {
                                    Button("Перевести") {
                                        Task { await loadRu() }
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Theme.orange)
                                }
                            }
                            ForEach(Array(steps.enumerated()), id: \.offset) { item in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("\(item.offset + 1)")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(Theme.orange)
                                        .frame(width: 18, alignment: .leading)
                                    Text(item.element)
                                        .font(.system(size: 14))
                                        .foregroundColor(Theme.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .lightCard()
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
        }
        .task {
            if ru == nil { await loadRu() }
        }
        .confirmationDialog("Добавить «\(e.r)» в тренировку", isPresented: $showAdd, titleVisibility: .visible) {
            ForEach(store.workouts) { w in
                Button(String(format: "%02ld · ", w.number) + w.title) {
                    store.addExercise(w.id, name: e.r)
                }
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func loadRu() async {
        guard !e.i.isEmpty else { return }
        if let c = AutoTranslator.cached(e.id), c.count == e.i.count {
            ru = c
            return
        }
        translating = true
        ru = await AutoTranslator.translate(id: e.id, lines: e.i)
        translating = false
    }

    private func tag(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.white))
    }

    private func legend(_ c: Color, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 10, height: 10).padding(.top, 3)
            Text(t)
                .font(.caption)
                .foregroundColor(Theme.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Схема мышц (спереди и сзади)

struct MuscleMap: View {
    let primary: Set<String>
    let secondary: Set<String>

    /// Овал мышцы на силуэте 100×200: центр, радиусы
    private struct Spot {
        let muscle: String
        let x: CGFloat, y: CGFloat, rx: CGFloat, ry: CGFloat
    }

    private static func pair(_ m: String, _ dx: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> [Spot] {
        [Spot(muscle: m, x: 50 - dx, y: y, rx: rx, ry: ry), Spot(muscle: m, x: 50 + dx, y: y, rx: rx, ry: ry)]
    }

    private static let front: [Spot] = {
        var a: [Spot] = []
        a.append(Spot(muscle: "neck", x: 50, y: 25, rx: 4, ry: 4))
        a.append(Spot(muscle: "traps", x: 50, y: 30, rx: 10, ry: 3))
        a += pair("shoulders", 17, 36, 7, 6)
        a += pair("chest", 8, 43, 8, 6.5)
        a += pair("biceps", 23, 54, 4.5, 9)
        a += pair("forearms", 26, 76, 4, 11)
        a.append(Spot(muscle: "abdominals", x: 50, y: 66, rx: 8, ry: 15))
        a += pair("abductors", 15, 96, 3.5, 7)
        a += pair("adductors", 4, 108, 3, 11)
        a += pair("quadriceps", 9, 118, 6, 19)
        a += pair("calves", 9, 160, 4.5, 14)
        return a
    }()

    private static let back: [Spot] = {
        var a: [Spot] = []
        a.append(Spot(muscle: "neck", x: 50, y: 25, rx: 4, ry: 4))
        a.append(Spot(muscle: "traps", x: 50, y: 34, rx: 13, ry: 8))
        a.append(Spot(muscle: "middle back", x: 50, y: 50, rx: 6, ry: 8))
        a.append(Spot(muscle: "lower back", x: 50, y: 74, rx: 7, ry: 7))
        a += pair("shoulders", 17, 36, 7, 6)
        a += pair("lats", 11, 56, 6.5, 13)
        a += pair("triceps", 23, 54, 4.5, 9)
        a += pair("forearms", 26, 76, 4, 11)
        a += pair("glutes", 8, 93, 8, 8)
        a += pair("hamstrings", 9, 122, 6, 17)
        a += pair("calves", 9, 158, 5, 13)
        return a
    }()

    private func color(_ m: String) -> Color {
        if primary.contains(m) { return Theme.orange }
        if secondary.contains(m) { return Theme.amber.opacity(0.55) }
        return Color.black.opacity(0.07)
    }

    private func figure(_ spots: [Spot], title: String) -> some View {
        VStack(spacing: 4) {
            Canvas { ctx, size in
                let sx = size.width / 100
                let sy = size.height / 200
                func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                    CGRect(x: x * sx, y: y * sy, width: w * sx, height: h * sy)
                }
                let body = Color.black.opacity(0.05)
                // силуэт
                ctx.fill(Path(ellipseIn: r(41, 2, 18, 20)), with: .color(body))
                ctx.fill(Path(roundedRect: r(31, 28, 38, 66), cornerRadius: 10 * sx), with: .color(body))
                ctx.fill(Path(roundedRect: r(16, 30, 11, 62), cornerRadius: 5 * sx), with: .color(body))
                ctx.fill(Path(roundedRect: r(73, 30, 11, 62), cornerRadius: 5 * sx), with: .color(body))
                ctx.fill(Path(roundedRect: r(33, 90, 16, 104), cornerRadius: 6 * sx), with: .color(body))
                ctx.fill(Path(roundedRect: r(51, 90, 16, 104), cornerRadius: 6 * sx), with: .color(body))
                // мышцы
                for s in spots {
                    let rect = r(s.x - s.rx, s.y - s.ry, s.rx * 2, s.ry * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(color(s.muscle)))
                }
            }
            .aspectRatio(0.5, contentMode: .fit)
            Text(title)
                .font(.caption2)
                .foregroundColor(Theme.muted)
        }
    }

    var body: some View {
        HStack(spacing: 24) {
            figure(MuscleMap.front, title: "Спереди")
            figure(MuscleMap.back, title: "Сзади")
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Фото с сохранением на телефоне (работает без интернета после первого показа)

final class ImageDiskCache {
    static let shared = ImageDiskCache()
    private let memory = NSCache<NSURL, UIImage>()
    private let dir: URL = {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("exercise-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    private func file(_ url: URL) -> URL {
        dir.appendingPathComponent(url.pathComponents.suffix(2).joined(separator: "_"))
    }

    func cached(_ url: URL) -> UIImage? {
        if let img = memory.object(forKey: url as NSURL) { return img }
        if let data = try? Data(contentsOf: file(url)), let img = UIImage(data: data) {
            memory.setObject(img, forKey: url as NSURL)
            return img
        }
        return nil
    }

    func load(_ url: URL) async -> UIImage? {
        if let img = cached(url) { return img }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let img = UIImage(data: data) else { return nil }
        try? data.write(to: file(url))
        memory.setObject(img, forKey: url as NSURL)
        return img
    }
}

struct CachedImage: View {
    let url: URL?
    var fill = false
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        Group {
            if let image = image {
                if fill {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(uiImage: image).resizable().scaledToFit()
                }
            } else if failed {
                Image(systemName: "wifi.slash")
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.opacity(0.04))
            } else {
                Color.black.opacity(0.05)
                    .overlay(ProgressView().scaleEffect(0.7))
            }
        }
        .task(id: url) {
            guard let url = url else { failed = true; return }
            if let img = ImageDiskCache.shared.cached(url) {
                image = img
                return
            }
            if let img = await ImageDiskCache.shared.load(url) {
                image = img
            } else {
                failed = true
            }
        }
    }
}

// MARK: - Автоперевод инструкций на русский (сохраняется на телефоне)

enum AutoTranslator {
    private static let dir: URL = {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("exercise-ru", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()

    static func cached(_ id: String) -> [String]? {
        guard let data = try? Data(contentsOf: dir.appendingPathComponent(id + ".json")),
              let list = try? JSONDecoder().decode([String].self, from: data) else { return nil }
        return list
    }

    static func translate(id: String, lines: [String]) async -> [String]? {
        if let c = cached(id), c.count == lines.count { return c }
        var out: [String] = []
        for line in lines {
            guard let t = await translateOne(line) else { return nil }
            out.append(t)
        }
        if let data = try? JSONEncoder().encode(out) {
            try? data.write(to: dir.appendingPathComponent(id + ".json"))
        }
        return out
    }

    private static func translateOne(_ text: String) async -> String? {
        var c = URLComponents(string: "https://translate.googleapis.com/translate_a/single")
        c?.queryItems = [
            URLQueryItem(name: "client", value: "gtx"),
            URLQueryItem(name: "sl", value: "en"),
            URLQueryItem(name: "tl", value: "ru"),
            URLQueryItem(name: "dt", value: "t"),
            URLQueryItem(name: "q", value: text)
        ]
        guard let url = c?.url,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [Any],
              let parts = json.first as? [Any] else { return nil }
        let result = parts.compactMap { ($0 as? [Any])?.first as? String }.joined()
        return result.isEmpty ? nil : result
    }
}
