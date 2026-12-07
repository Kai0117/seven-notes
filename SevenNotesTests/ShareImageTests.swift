import Testing
import UIKit

@testable import SevenNotes

@MainActor
struct ShareImageTests {
    private let texts = [
        "今週いちばん大事なこと\n本文はここ。人に見せない。",
        "迷っていること\n外に出るか、中で変えるか。",
        "",
        "\nタイトルなしで本文だけ",
        "  前後に空白のあるタイトル  \n本文",
        "",
        "",
    ]

    @Test func 画像に入るのは1行目だけで本文は入らない() {
        let entries = ShareCard.entries(texts: texts, chosen: Set(0..<7), isOpen: { _ in true })
        #expect(entries.map(\.title) == ["今週いちばん大事なこと", "迷っていること", "前後に空白のあるタイトル"])
        for entry in entries {
            #expect(!entry.title.contains("本文"))
            #expect(!entry.title.contains("\n"))
        }
    }

    @Test func 白紙と1行目が空の枚は載せられない() {
        #expect(ShareCard.shareable(texts: texts, isOpen: { _ in true }) == [0, 1, 4])
    }

    @Test func 買う前の枚は載せられない() {
        var texts = self.texts
        texts[5] = "買う前の6枚目"
        #expect(ShareCard.shareable(texts: texts, isOpen: { Purchases.isOpen($0, unlocked: false) }) == [0, 1])
        #expect(ShareCard.shareable(texts: texts, isOpen: { Purchases.isOpen($0, unlocked: true) }) == [0, 1, 4, 5])
    }

    @Test func 選んだ枚だけを左からの順で並べる() {
        let entries = ShareCard.entries(texts: texts, chosen: [4, 0], isOpen: { _ in true })
        #expect(entries == [.init(index: 0, title: "今週いちばん大事なこと"), .init(index: 4, title: "前後に空白のあるタイトル")])
    }

    @Test func 縦長の1080かける1920で書き出す() throws {
        let entries = ShareCard.entries(texts: texts, chosen: Set(0..<7), isOpen: { _ in true })
        let image = try #require(ShareCard.render(entries))
        let pixels = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        #expect(pixels == CGSize(width: 1080, height: 1920))
    }
}
