import UIKit

/// 本文の UITextView と NoteStore のあいだを取り持つ。
///
/// 日本語入力で大事なこと：変換中の文字（下線付きの未確定文字）がある間は、
/// アプリ側から本文を書き換えない。本文を書き換えるのは「メモを切り替える」
/// 「中身を消す」「iCloud からもう1台の中身が届いた」ときだけで、その前に必ず
/// 変換を確定させるか、変換が終わるまで待つ。
///
/// タイトル：1行目をタイトルとして、本文より大きい太字で出す。欄は分けず、1つの
/// UITextView の中で1行目の字の大きさを変えているだけ（欄を行き来させると変換が切れるため）。
final class EditorController: NSObject, UITextViewDelegate {
    let store: NoteStore
    private weak var textView: UITextView?
    /// メモごとのカーソル位置（アプリを開いている間だけ覚える）
    private var selections: [Int: NSRange] = [:]
    /// 変換が終わったときに呼ぶ（iCloud から届いて待たせていた中身を入れるため）
    var onIdle: (() -> Void)?

    init(store: NoteStore) {
        self.store = store
        super.init()
        store.didReceive = { [weak self] index in self?.storeDidReceive(index) }
    }

    // MARK: 見た目

    /// 本文の字。欧文は San Francisco、和文はヒラギノ角ゴ。
    /// 和文フォントを明示しておくと、端末の言語設定に関係なく日本の字形で表示される。
    /// 太さは W4：iOS が本文（Regular）の日本語に使うのと同じ太さ。W3 だと細すぎる。
    static let font = makeFont(size: 17, weight: .regular, japanese: "HiraginoSans-W4", style: .body)
    /// タイトル（1行目）の字。本文より大きい太字（Web 版は 22px と 17px）
    static let titleFont = makeFont(
        size: 22, weight: .bold, japanese: "HiraginoSans-W6", style: .title2)

    static let lineSpacing: CGFloat = 8
    /// タイトルの下の空き（NoteTextView.topInset と足して 32。本文の位置を変えないため）
    static let titleSpacing: CGFloat = 24

    private static func makeFont(
        size: CGFloat, weight: UIFont.Weight, japanese: String, style: UIFont.TextStyle
    ) -> UIFont {
        let cascade = UIFontDescriptor(fontAttributes: [.name: japanese])
        let descriptor = UIFont.systemFont(ofSize: size, weight: weight).fontDescriptor
            .addingAttributes([.cascadeList: [cascade]])
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
    }

    static var attributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        return [
            .font: font,
            .foregroundColor: UIColor(named: "Ink") ?? .label,
            .paragraphStyle: paragraph,
        ]
    }

    static var titleAttributes: [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        paragraph.paragraphSpacing = titleSpacing
        return [
            .font: titleFont,
            .foregroundColor: UIColor(named: "Ink") ?? .label,
            .paragraphStyle: paragraph,
        ]
    }

    /// 中身に、タイトルと本文の字の大きさを付ける
    static func styled(_ text: String) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text, attributes: attributes)
        result.setAttributes(titleAttributes, range: NoteText.titleParagraph(in: text as NSString))
        return result
    }

    // MARK: つなぐ

    func attach(_ textView: UITextView) {
        self.textView = textView
        textView.delegate = self
        (textView as? NoteEditorView)?.onUpArrow = { [weak self] in self?.upArrow() ?? false }
        show(store.selected)
    }

    func focus() {
        textView?.becomeFirstResponder()
    }

    /// その枚が変換中かどうか
    func isComposing(in index: Int) -> Bool {
        index == store.selected && textView?.markedTextRange != nil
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
        textView.attributedText = Self.styled(text)
        textView.tintColor = NoteColors.ribbon(index)  // カーソルはその枚の紐の色
        // 別のメモでの編集を「取り消し」で持ち込まないように
        textView.undoManager?.removeAllActions()

        let length = (text as NSString).length
        var range = selections[index] ?? NSRange(location: length, length: 0)
        if NSMaxRange(range) > length { range = NSRange(location: length, length: 0) }
        textView.selectedRange = range
        updateTypingAttributes(textView)
        updatePlaceholder(textView)
        DispatchQueue.main.async { textView.scrollRangeToVisible(range) }
    }

    /// iCloud からもう1台の中身が届いた。開いている枚なら、カーソルの位置を保って入れ直す。
    /// （CloudSync は、変換中のあいだは届いた中身を待たせるので、ここで変換が壊れることはない）
    private func storeDidReceive(_ index: Int) {
        guard index == store.selected, let textView, textView.markedTextRange == nil else { return }
        let text = store.texts[index]
        guard textView.text != text else { return }
        var range = textView.selectedRange
        textView.attributedText = Self.styled(text)
        textView.tintColor = NoteColors.ribbon(index)  // カーソルはその枚の紐の色
        textView.undoManager?.removeAllActions()
        let length = (text as NSString).length
        if NSMaxRange(range) > length { range = NSRange(location: length, length: 0) }
        textView.selectedRange = range
        updateTypingAttributes(textView)
        updatePlaceholder(textView)
    }

    /// これから打つ字を、カーソルがタイトルにあればタイトルの大きさ、本文にあれば本文の大きさにする
    private func updateTypingAttributes(_ textView: UITextView, at location: Int? = nil) {
        let end = NoteText.titleEnd(in: textView.text as NSString)
        let inTitle = (location ?? textView.selectedRange.location) <= end
        textView.typingAttributes = inTitle ? Self.titleAttributes : Self.attributes
    }

    /// 改行を入れたり消したりして、タイトルと本文の境目が動いたときに、字の大きさを付け直す。
    /// 変換中は触らない。
    private func restyleIfNeeded(_ textView: UITextView) {
        guard textView.markedTextRange == nil else { return }
        let storage = textView.textStorage
        let title = NoteText.titleParagraph(in: storage.string as NSString)
        let body = NSRange(location: NSMaxRange(title), length: storage.length - NSMaxRange(title))
        guard
            Self.hasWrongSize(storage, in: title, expected: Self.titleFont)
                || Self.hasWrongSize(storage, in: body, expected: Self.font)
        else { return }
        storage.beginEditing()
        storage.setAttributes(Self.attributes, range: body)
        storage.setAttributes(Self.titleAttributes, range: title)
        storage.endEditing()
    }

    /// 範囲の中に、決めた大きさでない字があるか（絵文字は別のフォントに置き換わるので、大きさだけで見る）
    private static func hasWrongSize(_ storage: NSTextStorage, in range: NSRange, expected: UIFont) -> Bool {
        guard range.length > 0 else { return false }
        var wrong = false
        storage.enumerateAttribute(.font, in: range) { value, _, stop in
            if (value as? UIFont)?.pointSize != expected.pointSize {
                wrong = true
                stop.pointee = true
            }
        }
        return wrong
    }

    private func updatePlaceholder(_ textView: UITextView) {
        let titleIsEmpty = NoteText.titleEnd(in: textView.text as NSString) == 0
        (textView as? NoteEditorView)?.showsPlaceholder = titleIsEmpty
    }

    /// 本文の頭で ↑ を押したら、タイトルの終わりへ戻る（外付けキーボード）
    private func upArrow() -> Bool {
        guard let textView, textView.markedTextRange == nil else { return false }
        let text = textView.text as NSString
        let end = NoteText.titleEnd(in: text)
        guard end < text.length, textView.selectedRange == NSRange(location: end + 1, length: 0)
        else { return false }
        textView.selectedRange = NSRange(location: end, length: 0)
        return true
    }

    // MARK: UITextViewDelegate

    func textView(
        _ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String
    ) -> Bool {
        // 変換中は何もしない（変換を確定する Enter もここで素通りさせる）
        guard textView.markedTextRange == nil else { return true }
        switch NoteText.edit(in: textView.text as NSString, range: range, replacement: text) {
        case .allow:
            // 打つ直前に、字の大きさを決め直す。タイトルのすぐ下の行の頭では、UIKit が
            // 直前の字（タイトルの改行）の大きさを引き継ぐので、変換中の字がタイトルの字で出てしまう
            updateTypingAttributes(textView, at: range.location)
            return true
        case .moveCursor(let location):
            let cursor = NSRange(location: location, length: 0)
            textView.selectedRange = cursor
            textView.scrollRangeToVisible(cursor)
            return false
        case .appendNewline:
            // タイトルの途中で改行：タイトルは割らずに、最後に改行を足して本文の頭へ。
            // カーソルを最後に置いてから打つので、ここへはもう一度 .allow で戻ってくる
            textView.selectedRange = NSRange(location: (textView.text as NSString).length, length: 0)
            textView.insertText("\n")
            return false
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        store.setText(textView.text, for: store.selected)
        restyleIfNeeded(textView)
        updatePlaceholder(textView)
        if textView.markedTextRange == nil { onIdle?() }
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        // 変換の確定では textViewDidChange が呼ばれないことがあるので、ここでも拾う。
        // 変換中は何もしない。
        guard textView.markedTextRange == nil else { return }
        store.setText(textView.text, for: store.selected)
        restyleIfNeeded(textView)
        updateTypingAttributes(textView)
        updatePlaceholder(textView)
        onIdle?()
    }
}
