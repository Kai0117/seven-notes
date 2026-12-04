import Foundation
import Testing

@testable import SevenNotes

@MainActor
struct NoteStoreTests {
    private func makeStore(_ dir: URL, _ defaults: UserDefaults) -> NoteStore {
        NoteStore(directory: dir, defaults: defaults)
    }

    private func temporary() -> (URL, UserDefaults) {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        return (dir, defaults)
    }

    @Test func 最初から7枚で中身は空() {
        let (dir, defaults) = temporary()
        let store = makeStore(dir, defaults)
        #expect(store.texts.count == 7)
        let allEmpty = store.texts.allSatisfy(\.isEmpty)
        #expect(allEmpty)
        #expect(store.selected == 0)
    }

    @Test func 作り直しても中身と開いていたメモが残る() {
        let (dir, defaults) = temporary()
        let store = makeStore(dir, defaults)
        store.setText("牛乳\n卵\n食パン", for: 0)
        store.setText("次の記事で書きたいこと", for: 6)
        store.selected = 6
        store.saveAll()

        let reopened = makeStore(dir, defaults)
        #expect(reopened.texts[0] == "牛乳\n卵\n食パン")
        #expect(reopened.texts[6] == "次の記事で書きたいこと")
        #expect(reopened.selected == 6)
    }

    @Test func 打つのを止めると少し後に自動で保存される() async throws {
        let (dir, defaults) = temporary()
        let store = makeStore(dir, defaults)
        store.setText("かな漢字まじり", for: 3)
        let file = NoteStore.fileURL(for: 3, in: dir)
        #expect(!FileManager.default.fileExists(atPath: file.path()))

        try await Task.sleep(for: .milliseconds(900))
        let saved = try String(contentsOf: file, encoding: .utf8)
        #expect(saved == "かな漢字まじり")
    }

    @Test func 保存はプレーンテキストのファイル() throws {
        let (dir, defaults) = temporary()
        let store = makeStore(dir, defaults)
        store.setText("一行目\n二行目", for: 1)
        store.save(1)
        let data = try Data(contentsOf: dir.appending(path: "note-2.txt"))
        #expect(String(decoding: data, as: UTF8.self) == "一行目\n二行目")
    }
}

struct SilhouetteTests {
    @Test func 空のメモは白紙() {
        #expect(Silhouette.rows(of: "").isEmpty)
        #expect(Silhouette.rows(of: "\n\n").isEmpty)
    }

    @Test func 全角は半角の2倍の長さ() {
        let rows = Silhouette.rows(of: "牛乳\nmilk", columns: 42)
        #expect(rows == [4.0 / 42, 4.0 / 42])
    }

    @Test func 空行はすき間として残る() {
        let rows = Silhouette.rows(of: "a\n\nb", columns: 10)
        #expect(rows == [0.1, nil, 0.1])
    }

    @Test func 長い行は折り返して数える() {
        let text = String(repeating: "あ", count: 25)  // 50 / 42
        let rows = Silhouette.rows(of: text, columns: 42)
        #expect(rows == [1, 8.0 / 42])
    }

    @Test func 描くのは上から9行まで() {
        let text = (1...30).map { "\($0)" }.joined(separator: "\n")
        #expect(Silhouette.rows(of: text).count == Silhouette.maxRows)
    }
}
