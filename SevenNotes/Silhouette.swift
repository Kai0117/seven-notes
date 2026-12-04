import Foundation

/// メモの「かたち」：各行がどれくらいの長さかを、0〜1 の割合で表したもの。
///
/// 棚に並ぶ小さな紙は、文字そのものではなくこのかたちを描く。
/// 買い物リストは短い線が並び、文章は長い線がぎっしり詰まる。
/// ラベルを付けなくても、位置とかたちで何のメモか思い出せるようにするため。
enum Silhouette {
    /// 本文1行に入る幅（半角1・全角2で数える）。iPhone の本文幅でおよそ全角20文字。
    static let columns = 40
    /// 小さな紙に描ける行数
    static let maxRows = 9

    /// 上から順に、各行の長さ（0〜1）。nil は空行。折り返しも1行として数える。
    static func rows(of text: String, columns: Int = columns, maxRows: Int = maxRows) -> [Double?] {
        var rows: [Double?] = []
        var width = 0

        func flushLine() {
            if width == 0 {
                rows.append(nil)
                return
            }
            while width > 0 && rows.count < maxRows {
                let part = min(width, columns)
                rows.append(Double(part) / Double(columns))
                width -= part
            }
            width = 0
        }

        for character in text {
            if rows.count >= maxRows { break }
            if character.isNewline {
                flushLine()
            } else {
                width += character.isWide ? 2 : 1
                // 折り返しが続く長い行は、その場で区切って先に進める
                while width > columns && rows.count < maxRows {
                    rows.append(1)
                    width -= columns
                }
            }
        }
        if rows.count < maxRows && width > 0 { flushLine() }

        // 末尾の空行は描かない
        while rows.count > maxRows { rows.removeLast() }
        while let last = rows.last, last == nil { rows.removeLast() }
        return rows
    }
}

extension Character {
    /// 全角（日本語の文字や絵文字など、半角2文字分の幅）かどうか
    var isWide: Bool {
        guard let scalar = unicodeScalars.first else { return false }
        if scalar.properties.isEmojiPresentation { return true }
        switch scalar.value {
        case 0x1100...0x115F,  // ハングル字母
             0x2E80...0xA4CF,  // CJK 部首・記号・かな・漢字など
             0xAC00...0xD7A3,  // ハングル音節
             0xF900...0xFAFF,  // CJK 互換漢字
             0xFE30...0xFE4F,  // CJK 互換形
             0xFF00...0xFF60,  // 全角英数・記号
             0xFFE0...0xFFE6,  // 全角記号
             0x20000...0x3FFFD:  // CJK 拡張
            return true
        default:
            return false
        }
    }
}
