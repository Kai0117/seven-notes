import Foundation
import Observation

/// 7枚のメモの中身を持ち、端末内のテキストファイルに自動保存する。
///
/// 1枚 = 1ファイル（UTF-8 のプレーンテキスト）。Documents/Notes/note-1.txt 〜 note-7.txt。
/// 枚数は最初から7で固定。増やす・減らす手段は持たない。
///
/// 正本はこのファイル。iCloud（CloudSync）はここに保存できた中身を受け取って送り、
/// もう1台から届いた中身は applyRemote で入れる。iCloud が使えなくても書ける。
@Observable
final class NoteStore {
    static let noteCount = 7
    /// 打つのを止めてから保存するまでの時間
    static let saveDelay: Duration = .milliseconds(500)

    private(set) var texts: [String]

    /// いま開いているメモの番号（0〜6）。次に起動したときもここから始まる。
    var selected: Int {
        didSet {
            defaults.set(selected, forKey: Self.selectedKey)
            updateMirror()
        }
    }

    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var pendingSaves: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var unsaved: Set<Int> = []

    /// 打った中身をファイルに保存できたときに呼ぶ（iCloud に送るため）
    @ObservationIgnored var didSave: ((Int) -> Void)?
    /// iCloud から届いた中身を入れたときに呼ぶ（開いている本文を入れ直すため）
    @ObservationIgnored var didReceive: ((Int) -> Void)?
    /// ウィジェット用の写し。保存できたときと、開く枚を変えたときに置き直す
    @ObservationIgnored var mirror: WidgetMirror? {
        didSet { updateMirror() }
    }

    private static let selectedKey = "selectedNote"

    static var defaultDirectory: URL {
        URL.documentsDirectory.appending(path: "Notes", directoryHint: .isDirectory)
    }

    static func fileURL(for index: Int, in directory: URL) -> URL {
        directory.appending(path: "note-\(index + 1).txt")
    }

    init(directory: URL = NoteStore.defaultDirectory, defaults: UserDefaults = .standard) {
        self.directory = directory
        self.defaults = defaults
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        texts = (0..<Self.noteCount).map { index in
            (try? String(contentsOf: Self.fileURL(for: index, in: directory), encoding: .utf8)) ?? ""
        }
        let saved = defaults.integer(forKey: Self.selectedKey)
        selected = (0..<Self.noteCount).contains(saved) ? saved : 0
    }

    /// 中身を書き換え、少し待ってから保存する（打っている間は保存を先送りする）。
    func setText(_ text: String, for index: Int) {
        guard texts[index] != text else { return }
        texts[index] = text
        unsaved.insert(index)
        pendingSaves[index]?.cancel()
        pendingSaves[index] = Task { [weak self] in
            try? await Task.sleep(for: Self.saveDelay)
            guard !Task.isCancelled else { return }
            self?.save(index)
        }
    }

    /// 待たずにすぐ保存する（切り替え・アプリを離れるとき）。
    func save(_ index: Int) {
        pendingSaves[index]?.cancel()
        pendingSaves[index] = nil
        guard unsaved.contains(index) else { return }
        if write(index) { didSave?(index) }
    }

    /// もう1台から（iCloud 経由で）届いた中身を入れて、すぐファイルに書く。
    /// iCloud へは送り返さない（didSave は呼ばない）。
    func applyRemote(_ text: String, to index: Int) {
        pendingSaves[index]?.cancel()
        pendingSaves[index] = nil
        texts[index] = text
        unsaved.insert(index)
        write(index)
        didReceive?(index)
    }

    @discardableResult
    private func write(_ index: Int) -> Bool {
        do {
            try texts[index].write(
                to: Self.fileURL(for: index, in: directory), atomically: true, encoding: .utf8)
            unsaved.remove(index)
            updateMirror()
            return true
        } catch {
            print("メモ\(index + 1)を保存できませんでした: \(error)")
            return false
        }
    }

    /// ウィジェットには、ファイルに書けた中身だけを渡す（まだ保存していない打ちかけは渡さない）
    private func updateMirror() {
        guard let mirror else { return }
        let saved = (0..<Self.noteCount).map { index in
            unsaved.contains(index) ? savedText(index) : texts[index]
        }
        mirror.update(texts: saved, selected: selected)
    }

    private func savedText(_ index: Int) -> String {
        (try? String(contentsOf: Self.fileURL(for: index, in: directory), encoding: .utf8)) ?? ""
    }

    func saveAll() {
        for index in 0..<Self.noteCount { save(index) }
    }
}
