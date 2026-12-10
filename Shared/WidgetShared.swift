import Foundation

/// アプリとウィジェットの両方に入るもの。
///
/// メモの正本は、今までどおりアプリの中のファイル（Documents/Notes）。
/// ウィジェットはアプリの中を読めないので、アプリが保存するたびに
/// 7枚の写しと「いま開いている枚」を App Group（同じ端末の中だけで共有する場所）に置く。
/// 端末の外には出ない。保存場所は動かさないので、前の版のメモの移し替えは要らない。
nonisolated enum SharedStore {
    /// App Group の名前（アプリとウィジェットの entitlements と同じにする）
    static let appGroup = "group.dev.nanamai.SevenNotes"

    /// ウィジェット用の写しを置く場所。App Group が使えないときは nil
    static var snapshotURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: "widget-snapshot.json")
    }
}

/// ウィジェットに渡す、7枚の写し。
nonisolated struct NoteSnapshot: Codable, Equatable {
    static let noteCount = 7

    var texts: [String]
    /// いま開いている枚（0〜6）
    var selected: Int

    init(texts: [String], selected: Int) {
        // 数が合わないときも、7枚として扱う
        self.texts = (0..<Self.noteCount).map { $0 < texts.count ? texts[$0] : "" }
        self.selected = (0..<Self.noteCount).contains(selected) ? selected : 0
    }

    /// 出す枚を決める。choice が nil なら、いま開いている枚
    func index(for choice: Int?) -> Int {
        guard let choice, (0..<Self.noteCount).contains(choice) else { return selected }
        return choice
    }

    /// その枚の1行目（タイトル）と、2行目から先の頭
    func preview(of index: Int, bodyLimit: Int = 200) -> NotePreviewText {
        NotePreviewText(text: texts[index], bodyLimit: bodyLimit)
    }

    func write(to url: URL) throws {
        let data = try JSONEncoder().encode(self)
        try data.write(to: url, options: .atomic)
    }

    static func read(from url: URL) -> NoteSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(NoteSnapshot.self, from: data)
    }
}

/// ウィジェットに出す文字。1行目がタイトル、残りが本文。
nonisolated struct NotePreviewText: Equatable {
    let title: String
    let body: String

    var isEmpty: Bool { title.isEmpty && body.isEmpty }

    init(text: String, bodyLimit: Int = 200) {
        // マーカーの「==」は出さない
        let lines = NoteFormat.plain(text).split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        title = lines.first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
        let rest = lines.count > 1 ? String(lines[1]) : ""
        // 空行は詰めて、小さな枠でも中身が見えるようにする
        let compact = rest.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.joined(separator: "\n")
        body = String(compact.prefix(bodyLimit))
    }
}

/// ウィジェットを押したときに開くアドレス（nanamai://note/3 で3枚目）。
nonisolated enum NoteLink {
    static let scheme = "nanamai"

    static func url(for index: Int) -> URL {
        URL(string: "\(scheme)://note/\(index + 1)")!
    }

    /// アドレスから枚（0〜6）を読む。形が違えば nil
    static func index(from url: URL) -> Int? {
        guard url.scheme == scheme, url.host() == "note",
            let number = Int(url.lastPathComponent),
            (1...NoteSnapshot.noteCount).contains(number)
        else { return nil }
        return number - 1
    }
}
