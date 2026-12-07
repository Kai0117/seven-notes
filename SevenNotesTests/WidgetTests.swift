import Foundation
import Testing

@testable import SevenNotes

@MainActor
struct WidgetTests {
    private func temporary() -> (dir: URL, snapshot: URL, defaults: UserDefaults) {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return (dir.appending(path: "Notes"), dir.appending(path: "widget-snapshot.json"),
                UserDefaults(suiteName: UUID().uuidString)!)
    }

    // MARK: 写し

    @Test func 写しは書いて読み戻せる() throws {
        let (_, url, _) = temporary()
        let snapshot = NoteSnapshot(texts: ["問い\nなぜ続かないのか？", "", "", "", "", "", "7枚目"], selected: 6)
        try snapshot.write(to: url)
        #expect(NoteSnapshot.read(from: url) == snapshot)
    }

    @Test func 写しがなければ読めない() {
        let (_, url, _) = temporary()
        #expect(NoteSnapshot.read(from: url) == nil)
    }

    @Test func 数が合わなくても7枚として扱う() {
        let snapshot = NoteSnapshot(texts: ["1枚目"], selected: 9)
        #expect(snapshot.texts.count == 7)
        #expect(snapshot.texts[0] == "1枚目")
        #expect(snapshot.selected == 0)
    }

    @Test func 選ばなければ今開いている枚を出す() {
        let snapshot = NoteSnapshot(texts: Array(repeating: "", count: 7), selected: 4)
        #expect(snapshot.index(for: nil) == 4)
        #expect(snapshot.index(for: 1) == 1)
        #expect(snapshot.index(for: 12) == 4)
    }

    // MARK: 出す文字

    @Test func 一行目がタイトルで空行は詰める() {
        let preview = NotePreviewText(text: "迷っていること\n今の仕事で役割を変えるか。\n\n外に出るか。")
        #expect(preview.title == "迷っていること")
        #expect(preview.body == "今の仕事で役割を変えるか。\n外に出るか。")
    }

    @Test func 本文は頭だけ出す() {
        let preview = NotePreviewText(text: "題\n" + String(repeating: "あ", count: 500), bodyLimit: 200)
        #expect(preview.body.count == 200)
    }

    @Test func 空のメモは空として出す() {
        #expect(NotePreviewText(text: "").isEmpty)
        #expect(!NotePreviewText(text: "1行だけ").isEmpty)
    }

    // MARK: 押したときのアドレス

    @Test func アドレスと枚は行き来できる() {
        for index in 0..<7 {
            #expect(NoteLink.index(from: NoteLink.url(for: index)) == index)
        }
        #expect(NoteLink.url(for: 2).absoluteString == "nanamai://note/3")
    }

    @Test func 形の違うアドレスは無視する() {
        #expect(NoteLink.index(from: URL(string: "nanamai://note/0")!) == nil)
        #expect(NoteLink.index(from: URL(string: "nanamai://note/8")!) == nil)
        #expect(NoteLink.index(from: URL(string: "nanamai://other/3")!) == nil)
        #expect(NoteLink.index(from: URL(string: "https://note/3")!) == nil)
    }

    // MARK: アプリからウィジェットへ

    @Test func 保存するとウィジェットに写しを渡して描き直す() async throws {
        let (dir, url, defaults) = temporary()
        var reloads = 0
        let store = NoteStore(directory: dir, defaults: defaults)
        store.mirror = WidgetMirror(url: url) { reloads += 1 }
        let afterSetup = reloads

        store.setText("今週いちばん大事なこと", for: 0)
        // 保存前（打っている途中）は渡さない
        #expect(NoteSnapshot.read(from: url)?.texts[0] == "")
        store.save(0)
        #expect(NoteSnapshot.read(from: url)?.texts[0] == "今週いちばん大事なこと")
        #expect(reloads == afterSetup + 1)
    }

    @Test func 開く枚を変えるとウィジェットにも伝わる() {
        let (dir, url, defaults) = temporary()
        let store = NoteStore(directory: dir, defaults: defaults)
        store.mirror = WidgetMirror(url: url) {}
        store.selected = 3
        #expect(NoteSnapshot.read(from: url)?.selected == 3)
    }

    @Test func 中身が同じなら描き直さない() {
        let (_, url, _) = temporary()
        var reloads = 0
        let mirror = WidgetMirror(url: url) { reloads += 1 }
        mirror.update(texts: ["a"], selected: 0)
        mirror.update(texts: ["a"], selected: 0)
        #expect(reloads == 1)
    }

    @Test func もう1台から届いた中身もウィジェットに渡す() {
        let (dir, url, defaults) = temporary()
        let store = NoteStore(directory: dir, defaults: defaults)
        store.mirror = WidgetMirror(url: url) {}
        store.applyRemote("もう1台で書いた", to: 2)
        #expect(NoteSnapshot.read(from: url)?.texts[2] == "もう1台で書いた")
    }

    @Test func 前の版のメモはそのまま残りウィジェットにも出る() throws {
        // 前の版と同じ場所（Documents/Notes にあたる）に、すでにメモがある
        let (dir, url, defaults) = temporary()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try "前から書いていたメモ".write(
            to: NoteStore.fileURL(for: 0, in: dir), atomically: true, encoding: .utf8)

        let store = NoteStore(directory: dir, defaults: defaults)
        store.mirror = WidgetMirror(url: url) {}

        #expect(store.texts[0] == "前から書いていたメモ")
        #expect(NoteSnapshot.read(from: url)?.texts[0] == "前から書いていたメモ")
        // 正本のファイルは動かさない
        let onDisk = try String(contentsOf: NoteStore.fileURL(for: 0, in: dir), encoding: .utf8)
        #expect(onDisk == "前から書いていたメモ")
    }
}
