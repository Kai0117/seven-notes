import Foundation
import WidgetKit

/// 保存できた7枚の写しを App Group に置き、ウィジェットに描き直してもらう。
/// 中身が前と同じなら何もしない（打つたびに描き直さない。保存は打つのを止めて0.5秒後）。
final class WidgetMirror {
    private let url: URL?
    private let reload: () -> Void
    private var last: NoteSnapshot?

    init(
        url: URL? = SharedStore.snapshotURL,
        reload: @escaping () -> Void = { WidgetCenter.shared.reloadAllTimelines() }
    ) {
        self.url = url
        self.reload = reload
    }

    func update(texts: [String], selected: Int) {
        let snapshot = NoteSnapshot(texts: texts, selected: selected)
        guard snapshot != last, let url else { return }
        do {
            try snapshot.write(to: url)
            last = snapshot
            reload()
        } catch {
            print("ウィジェット用の写しを置けませんでした: \(error)")
        }
    }
}
