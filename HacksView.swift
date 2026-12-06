import SwiftUI
import WebKit
import UIKit

struct WebPlayer: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.load(URLRequest(url: url))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

// MARK: - Вкладка «Лайфхаки»

struct HacksView: View {
    @EnvironmentObject var store: Store
    @State private var filter: String?
    @State private var showAdd = false
    @State private var playing: Hack?

    private var tags: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for h in store.hacks {
            if let e = h.exercise, !seen.contains(e) {
                seen.insert(e)
                result.append(e)
            }
        }
        return result
    }

    private var visible: [Hack] {
        guard let f = filter else { return store.hacks }
        return store.hacks.filter { $0.exercise == f }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header

                        if !tags.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    chip("Все", selected: filter == nil) { filter = nil }
                                    ForEach(tags, id: \.self) { t in
                                        chip(t, selected: filter == t) { filter = t }
                                    }
                                }
                            }
                        }

                        if visible.isEmpty {
                            emptyCard
                        } else {
                            ForEach(visible) { h in
                                HackCard(hack: h)
                                    .onTapGesture { playing = h }
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            store.deleteHack(h.id)
                                        } label: {
                                            Label("Удалить", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 120)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAdd) {
                AddHackSheet()
            }
            .sheet(item: $playing) { h in
                HackPlayerSheet(hack: h)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text("SPORTWITH")
                    .font(.system(size: 13, weight: .heavy))
                    .tracking(3)
                    .foregroundColor(Theme.orange)
                Text("Лайфхаки")
                    .font(.system(size: 40, weight: .semibold))
                    .tracking(-1.4)
                    .foregroundColor(Theme.ink)
            }
            Spacer()
            Button {
                showAdd = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(Theme.ink))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 14)
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "play.rectangle.on.rectangle.fill")
                .font(.system(size: 30))
                .foregroundStyle(Theme.gradient)
            Text("Пока пусто")
                .font(.system(size: 26, weight: .semibold))
                .tracking(-0.8)
                .foregroundColor(.white)
            Text("Нажми «+» и вставь ссылку на видео из YouTube или Instagram. Привяжи его к упражнению — оно появится и в карточке тренировки.")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .darkCard()
    }

    private func chip(_ text: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(selected ? .white : Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Capsule().fill(selected ? Theme.ink : Color.white))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Карточка видео

struct HackCard: View {
    let hack: Hack

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if let thumb = hack.thumbnail {
                    AsyncImage(url: thumb) { img in
                        img.resizable().scaledToFill()
                    } placeholder: {
                        Theme.ink
                    }
                } else {
                    LinearGradient(colors: [Theme.ink, Color(red: 0.35, green: 0.12, blue: 0.0), Theme.orange],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    VStack(spacing: 6) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 30, weight: .semibold))
                        Text(hack.isInstagram ? "Instagram" : "Видео")
                            .font(.system(size: 13, weight: .bold))
                            .tracking(1)
                    }
                    .foregroundColor(.white)
                }
                Image(systemName: "play.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.black)
                    .frame(width: 58, height: 58)
                    .background(Circle().fill(Theme.gradient))
                    .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
            }
            .frame(height: 190)
            .frame(maxWidth: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(hack.isInstagram ? "INSTAGRAM" : (hack.thumbnail != nil ? "YOUTUBE" : "ССЫЛКА"))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundColor(Theme.orange)
                    if let e = hack.exercise {
                        Text("· \(e)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.5))
                            .lineLimit(1)
                    }
                }
                Text(hack.title)
                    .font(.system(size: 19, weight: .semibold))
                    .tracking(-0.4)
                    .foregroundColor(.white)
                    .lineLimit(2)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.ink)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 14, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

// MARK: - Плеер

struct HackPlayerSheet: View {
    let hack: Hack
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    TechLabel(hack.exercise ?? "Лайфхак", color: Theme.orange)
                    Text(hack.title)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(PillButton())
            }
            .padding(16)

            if let url = hack.playerURL {
                WebPlayer(url: url)
            } else {
                Spacer()
                Text("Не удалось открыть ссылку")
                    .foregroundColor(.white.opacity(0.6))
                Spacer()
            }

            Button {
                if let u = hack.url { openURL(u) }
            } label: {
                Label(hack.isInstagram ? "Открыть в Instagram" : "Открыть в YouTube",
                      systemImage: "arrow.up.right.square")
            }
            .buttonStyle(PrimaryButton())
            .padding(16)
        }
        .background(Color.black.ignoresSafeArea())
        .presentationDetents([.large])
    }
}

// MARK: - Добавление

struct AddHackSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var presetExercise: String? = nil

    @State private var link = ""
    @State private var title = ""
    @State private var exercise: String?
    @State private var didPreset = false

    private var linkOK: Bool {
        let l = link.lowercased()
        return l.contains("youtu") || l.contains("instagram.com")
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TechLabel("Новый лайфхак", color: Theme.orange)
                        .padding(.top, 24)
                    Text("Видео из YouTube или Instagram")
                        .font(.system(size: 26, weight: .semibold))
                        .tracking(-0.8)
                        .foregroundColor(Theme.ink)

                    VStack(alignment: .leading, spacing: 8) {
                        TechLabel("Ссылка")
                        HStack {
                            TextField("https://…", text: $link)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Button("Вставить") {
                                if let s = UIPasteboard.general.string { link = s }
                            }
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.orange)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                        Text("В YouTube или Instagram: «Поделиться» → «Копировать ссылку».")
                            .font(.caption)
                            .foregroundColor(Theme.muted)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        TechLabel("Название")
                        TextField("Например: как не заваливать колени", text: $title)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        TechLabel("Упражнение")
                        Menu {
                            Button("Без привязки") { exercise = nil }
                            ForEach(store.allExerciseNames, id: \.self) { name in
                                Button(name) { exercise = name }
                            }
                        } label: {
                            HStack {
                                Text(exercise ?? "Без привязки")
                                    .foregroundColor(Theme.ink)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                                    .foregroundColor(Theme.muted)
                            }
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                        }
                    }

                    Button("Сохранить") {
                        store.addHack(title: title, link: link, exercise: exercise)
                        dismiss()
                    }
                    .buttonStyle(InkButton())
                    .disabled(!linkOK)
                    .opacity(linkOK ? 1 : 0.4)
                    .padding(.top, 6)
                }
                .padding(.horizontal, 20)
            }
        }
        .onAppear {
            if !didPreset {
                exercise = presetExercise
                didPreset = true
            }
        }
    }
}

// MARK: - Лайфхаки одного упражнения (из карточки тренировки)

struct ExerciseHacksSheet: View {
    @EnvironmentObject var store: Store
    let exerciseName: String
    @State private var playing: Hack?
    @State private var showAdd = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TechLabel("Лайфхаки", color: Theme.orange)
                        .padding(.top, 24)
                    Text(exerciseName)
                        .font(.system(size: 28, weight: .semibold))
                        .tracking(-0.8)
                        .foregroundColor(Theme.ink)

                    ForEach(store.hacks(for: exerciseName)) { h in
                        HackCard(hack: h)
                            .onTapGesture { playing = h }
                    }

                    Button {
                        showAdd = true
                    } label: {
                        Label("Добавить видео", systemImage: "plus")
                    }
                    .buttonStyle(InkButton())
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 30)
            }
        }
        .sheet(item: $playing) { h in
            HackPlayerSheet(hack: h)
        }
        .sheet(isPresented: $showAdd) {
            AddHackSheet(presetExercise: exerciseName)
        }
    }
}
