import Foundation

/// 箇条書き。
///
/// 保存する形は今までどおりプレーンテキストのまま。書式は字そのものに書く。
/// - 箇条書き：行の頭の「・」。「•」「- 」「* 」「1. 」で始まる行も箇条書きとして扱う。
///
/// こうしておけば、iCloud の同期・全文コピー・前の版のアプリで、中身の形が変わらない。
/// 書式は本文だけ（1行目のタイトルには箇条書きを付けない）。位置はすべて UTF-16 で数える。
nonisolated enum NoteFormat {
    /// 箇条書きの記号
    static let bullet = "・"

    /// 書き換えを1つの置き換えとして表す（取り消し1回で元に戻るように）
    struct Change: Equatable {
        let range: NSRange
        let replacement: String
        /// 書き換えたあとに選ぶ範囲
        let selection: NSRange
    }

    // MARK: 行

    /// タイトルの終わり（最初の改行の位置。改行がなければ全体の長さ）
    static func titleEnd(in text: NSString) -> Int {
        let newline = text.range(of: "\n")
        return newline.location == NSNotFound ? text.length : newline.location
    }

    /// location を含む行の範囲（行の終わりの改行は含めない）
    static func lineRange(in text: NSString, at location: Int) -> NSRange {
        let location = min(max(location, 0), text.length)
        let before = text.range(of: "\n", options: .backwards, range: NSRange(location: 0, length: location))
        let start = before.location == NSNotFound ? 0 : NSMaxRange(before)
        let after = text.range(of: "\n", range: NSRange(location: location, length: text.length - location))
        let end = after.location == NSNotFound ? text.length : after.location
        return NSRange(location: start, length: end - start)
    }

    // MARK: 箇条書き

    /// 行の頭の、箇条書きの記号
    struct ListPrefix: Equatable {
        /// 字下げも含めた、記号の範囲（記号のあとの空白まで）
        let range: NSRange
        /// 記号の範囲（字下げを除く）。外すときはここだけを消す
        let marker: NSRange
        /// 改行したときに、次の行の頭に付ける記号（番号なら1つ進める）
        let next: String
    }

    // 「・」「•」は空白なしでもよい。「-」「*」「+」と番号は、うしろに空白が要る（「-5度」「1.5kg」を拾わないため）
    private static let prefixPattern = try! NSRegularExpression(
        pattern: #"^([ \t\x{3000}]*)(?:[・•][ \t\x{3000}]*|[-*+][ \t]+|(\d{1,3})[.．)][ \t]+)"#)

    /// その行の頭にある箇条書きの記号（なければ nil）
    static func listPrefix(in text: NSString, line: NSRange) -> ListPrefix? {
        guard let match = prefixPattern.firstMatch(in: text as String, range: line) else { return nil }
        let indent = match.range(at: 1)
        let range = match.range
        let marker = NSRange(location: NSMaxRange(indent), length: NSMaxRange(range) - NSMaxRange(indent))
        var next = text.substring(with: range)
        let number = match.range(at: 2)
        if number.location != NSNotFound, let value = Int(text.substring(with: number)) {
            let head = text.substring(with: NSRange(location: range.location, length: number.location - range.location))
            let tail = text.substring(with: NSRange(location: NSMaxRange(number), length: NSMaxRange(range) - NSMaxRange(number)))
            next = head + String(value + 1) + tail
        }
        return ListPrefix(range: range, marker: marker, next: next)
    }

    /// 改行したときに、箇条書きをどう続けるか
    enum Return: Equatable {
        /// ふつうに改行する
        case none
        /// 改行と次の記号を入れる
        case insert(String)
        /// 中身のない行の記号を外して、箇条書きを終える
        case removePrefix(NSRange)
    }

    /// 本文の箇条書きの行で改行したときの動き（Apple のメモと同じ）
    /// - 中身のある行：次の行にも記号を付ける（番号なら1つ進める）
    /// - 記号だけの行：記号を外して、箇条書きを終える
    static func returnKey(in text: NSString, range: NSRange) -> Return {
        guard range.length == 0, range.location > titleEnd(in: text) else { return .none }
        let line = lineRange(in: text, at: range.location)
        guard let prefix = listPrefix(in: text, line: line), range.location >= NSMaxRange(prefix.range)
        else { return .none }
        if NSMaxRange(prefix.range) == NSMaxRange(line) { return .removePrefix(prefix.range) }
        return .insert("\n" + prefix.next)
    }

    /// 選んでいる行（本文だけ）に「・」を付ける、または外す。タイトルの中なら nil。
    /// - 選んだ行がみな箇条書きなら外す。そうでなければ、記号のない行に付ける。
    /// - 2行以上選んでいるときは、空の行には付けない。
    static func toggleBullet(in text: NSString, selection: NSRange) -> Change? {
        let bodyStart = titleEnd(in: text) + 1
        guard bodyStart <= text.length, NSMaxRange(selection) >= bodyStart else { return nil }
        var last = NSMaxRange(selection)
        // 行の頭までを選んでいるときは、その行を含めない
        if selection.length > 0, last > bodyStart, text.character(at: last - 1) == 0x0A { last -= 1 }
        let first = lineRange(in: text, at: max(selection.location, bodyStart)).location
        let block = NSRange(location: first, length: NSMaxRange(lineRange(in: text, at: last)) - first)

        // 行ごとに、範囲と記号を調べる
        var lines: [(range: NSRange, prefix: ListPrefix?)] = []
        var location = block.location
        while true {
            let line = lineRange(in: text, at: location)
            lines.append((line, listPrefix(in: text, line: line)))
            if NSMaxRange(line) >= NSMaxRange(block) { break }
            location = NSMaxRange(line) + 1
        }
        let targets = lines.count == 1
            ? lines
            : lines.filter { !text.substring(with: $0.range).trimmingCharacters(in: .whitespaces).isEmpty }
        guard !targets.isEmpty else { return nil }
        let removing = targets.allSatisfy { $0.prefix != nil }

        // 後ろの行から書き換える（前の位置がずれないように）
        let result = NSMutableString(string: text.substring(with: block))
        var caret = selection.location
        for line in targets.reversed() {
            let local = line.range.location - block.location
            if removing, let marker = line.prefix?.marker {
                result.deleteCharacters(in: NSRange(location: marker.location - block.location, length: marker.length))
                if caret >= NSMaxRange(marker) {
                    caret -= marker.length
                } else if caret > marker.location {
                    caret = marker.location
                }
            } else if !removing, line.prefix == nil {
                // 字下げのあとに付ける
                let lineText = text.substring(with: line.range)
                let indent = lineText.prefix { $0 == " " || $0 == "\t" || $0 == "\u{3000}" }.utf16.count
                result.insert(bullet, at: local + indent)
                if caret >= line.range.location + indent { caret += (bullet as NSString).length }
            }
        }
        let newBlock = NSRange(location: block.location, length: result.length)
        let newSelection = selection.length == 0 && lines.count == 1
            ? NSRange(location: caret, length: 0)
            : newBlock
        return Change(range: block, replacement: result as String, selection: newSelection)
    }
}
