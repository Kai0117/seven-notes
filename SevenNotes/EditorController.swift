import UIKit

/// 本文の UITextView と NoteStore のあいだを取り持つ。
///
/// 日本語入力で大事なこと：変換中の文字（下線付きの未確定文字）がある間は、
/// アプリ側から本文を書き換えない。本文を書き換えるのは「メモを切り替える」
/// 「中身を消す」ときだけで、その前に必ず変換を確定させる。
final class EditorController: NSObject, UITextViewDelegate {
    let store: NoteStore
    private weak var textView: UITextView?
    /// メモごとのカーソル位置（アプリを開いている間だけ覚える）
    private var selections: [Int: NSRange] = [:]

    init(store: NoteStore) {
        self.store = store
    }

    // MARK: 見た目

    /// 欧文は San Francisco、和文はヒラギノ角ゴ。
    /// 和文フォントを明示しておくと、端末の言語設定に関係なく日本の字形で表示される。
    static let font: UIFont = {
        let size: CGFloat = 17
        let japanese = UIFontDescriptor(fontAttributes: [.name: "HiraginoSans-W3"])
        let descriptor = UIFont.systemFont(ofSize: size).fontDescriptor
            .addingAttributes([.cascadeList: [japanese]])
        return UIFontMetrics(forTextStyle: .body)
            .scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }()

    static let lineSpacing: CGFloat = 8

    static var attributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        return [
            .font: font,
            .foregroundColor: UIColor(named: "Ink") ?? .label,
            .paragraphStyle: paragraph,
        ]
    }

    // MARK: つなぐ

    func attach(_ textView: UITextView) {
        self.textView = textView
        textView.delegate = self
        show(store.selected)
    }

    func focus() {
        textView?.becomeFirstResponder()
    }

    // MARK: 操作

    /// メモを切り替える。同じメモをタップしたときは、書き始められるようにする。
    func select(_ index: Int) {
        guard index != store.selected else {
            focus()
            return
        }
        commitComposition()
        if let textView { selections[store.selected] = textView.selectedRange }
        store.save(store.selected)
        store.selected = index
        show(index)
    }

    /// 全文を返す（開いているメモなら、変換中の文字も確定させてから）。
    func fullText(of index: Int) -> String {
        if index == store.selected { commitComposition() }
        return store.texts[index]
    }

    /// 中身を空にする。元に戻せるように、消す前の中身を返す。
    func clear(_ index: Int) -> String {
        if index == store.selected { commitComposition() }
        let old = store.texts[index]
        replace(index, with: "")
        selections[index] = nil
        return old
    }

    func restore(_ text: String, to index: Int) {
        replace(index, with: text)
    }

    /// アプリを離れるときなどに、いま見えている本文をそのまま保存する。
    /// 変換は確定させない（通知センターを引き出しただけで変換が切れないように）。
    func saveVisibleText() {
        if let textView { store.setText(textView.text, for: store.selected) }
        store.saveAll()
    }

    // MARK: 内部

    /// 変換中の文字を確定させ、その結果を保存する。
    private func commitComposition() {
        guard let textView else { return }
        if textView.markedTextRange != nil {
            textView.unmarkText()
        }
        store.setText(textView.text, for: store.selected)
    }

    private func replace(_ index: Int, with text: String) {
        store.setText(text, for: index)
        store.save(index)
        if index == store.selected { show(index) }
    }

    private func show(_ index: Int) {
        guard let textView else { return }
        let text = store.texts[index]
        textView.attributedText = NSAttributedString(string: text, attributes: Self.attributes)
        textView.typingAttributes = Self.attributes
        // 別のメモでの編集を「取り消し」で持ち込まないように
        textView.undoManager?.removeAllActions()

        let length = (text as NSString).length
        var range = selections[index] ?? NSRange(location: length, length: 0)
        if NSMaxRange(range) > length { range = NSRange(location: length, length: 0) }
        textView.selectedRange = range
        DispatchQueue.main.async { textView.scrollRangeToVisible(range) }
    }

    // MARK: UITextViewDelegate

    func textViewDidChange(_ textView: UITextView) {
        store.setText(textView.text, for: store.selected)
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        // 変換の確定では textViewDidChange が呼ばれないことがあるので、ここでも拾う。
        // 変換中は何もしない。
        guard textView.markedTextRange == nil else { return }
        store.setText(textView.text, for: store.selected)
        if textView.text.isEmpty {
            // 全部消したあとも、行間とフォントを保つ
            textView.typingAttributes = Self.attributes
        }
    }
}
