import Foundation

/// 1枚のメモの中身（プレーンテキスト）の扱い方。
///
/// 1行目がタイトル、2行目から下が本文。保存する形は今までどおり1つの文字列なので、
/// 前からあるメモは1行目がそのままタイトルになり、全文をコピーしても形は変わらない。
/// 分け方は Web 版の web/note.js と同じ。
enum NoteText {
    // MARK: タイトルと本文

    /// 中身をタイトルと本文に分ける
    static func split(_ text: String) -> (title: String, body: String) {
        guard let newline = text.firstIndex(of: "\n") else { return (text, "") }
        return (String(text[..<newline]), String(text[text.index(after: newline)...]))
    }

    /// タイトルと本文を1つの中身にまとめる（本文が空ならタイトルだけ）
    static func join(title: String, body: String) -> String {
        body.isEmpty ? title : "\(title)\n\(body)"
    }

    /// タイトルの終わりの位置（最初の改行の位置。改行がなければ全体の長さ）。UTF-16 で数える。
    static func titleEnd(in text: NSString) -> Int {
        let newline = text.range(of: "\n")
        return newline.location == NSNotFound ? text.length : newline.location
    }

    /// タイトルの段落（タイトルと、そのあとの改行1つ）の範囲。字の大きさを分けるのに使う。
    static func titleParagraph(in text: NSString) -> NSRange {
        let end = titleEnd(in: text)
        return NSRange(location: 0, length: min(end + 1, text.length))
    }

    // MARK: タイトルでの改行と、本文の頭での Backspace

    enum Edit: Equatable {
        /// ふつうに書き換える
        case allow
        /// 書き換えずに、カーソルだけその位置へ動かす
        case moveCursor(to: Int)
        /// 中身の最後に改行を足して、本文の頭へ移る
        case appendNewline
    }

    /// 書き換えを、タイトルと本文の行き来に読み替えるかどうか決める。
    ///
    /// - タイトルで改行すると、タイトルを割らずに本文の頭へ移る（Web 版と同じ）。
    /// - 本文の頭で Backspace を押すと、改行を消さずにタイトルの終わりへ戻る。
    ///   ただし本文が空なら改行ごと消す（タイトルだけのメモに戻る）。
    ///
    /// 変換中（未確定の文字があるとき）は呼ばないこと。変換を確定する Enter はここを通らない。
    static func edit(in text: NSString, range: NSRange, replacement: String) -> Edit {
        let end = titleEnd(in: text)
        let hasBody = end < text.length

        if replacement == "\n" && NSMaxRange(range) <= end {
            if hasBody { return .moveCursor(to: end + 1) }
            // タイトルの最後で改行したときは、そのまま改行を入れれば本文の頭になる
            return range == NSRange(location: end, length: 0) ? .allow : .appendNewline
        }

        if replacement.isEmpty && hasBody && range == NSRange(location: end, length: 1) {
            let bodyIsEmpty = end + 1 == text.length
            return bodyIsEmpty ? .allow : .moveCursor(to: end)
        }

        return .allow
    }

    // MARK: 2台で同じ枚を書き換えたとき

    /// 2台で同じ枚を書き換えたときに残す中身を決める。中身が消えることはない。
    ///
    /// - Parameters:
    ///   - local: この端末の中身
    ///   - base: 最後に iCloud とそろっていたときの中身（まだ一度もそろっていなければ nil）
    ///   - server: iCloud にある中身（もう1台が書いたもの）
    ///
    /// 1. 片方しか変えていなければ、変えたほうを残す。
    /// 2. 片方が空なら、空でないほうを残す。
    /// 3. 片方がもう片方をまるごと含むなら（書き足しただけなら）、長いほうを残す。
    /// 4. どれでもなければ両方を残す：この端末の中身の下に、区切りの行と、もう1台の中身を足す。
    static func merge(local: String, base: String?, server: String) -> String {
        if local == server { return local }
        if let base {
            if local == base { return server }
            if server == base { return local }
        }
        if local.isEmpty { return server }
        if server.isEmpty { return local }
        if local.contains(server) { return local }
        if server.contains(local) { return server }
        return "\(local)\n\n\(conflictSeparator)\n\(server)"
    }

    /// 両方を残したときに、2つのあいだに入れる行
    static let conflictSeparator = "――― もう1台で書いた中身 ―――"
}
