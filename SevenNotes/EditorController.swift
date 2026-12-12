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
    /// 最後に書式を付けたときの中身（同じなら付け直さない）
    private var styledText: String?
    /// キーボードの上の「箇条書き」（タイトルの中では押せない）
    private lazy var bulletButton = makeButton(symbol: "list.bullet", label: "箇条書き") { [weak self] in
        self?.toggleBullet()
    }
    private lazy var highlightButton = makeButton(symbol: "highlighter", label: "マーカー") { [weak self] in
        self?.toggleHighlight()
    }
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

    /// 中身に、タイトルと本文の字の大きさ、箇条書きの字下げ、マーカーを付ける
    static func styled(_ text: String, index: Int = 0) -> NSAttributedString {
        let result = NSMutableAttributedString(string: text)
        applyStyle(to: result, index: index)
        return result
    }

    /// 書式を付け直す。字は変えないので、カーソルや取り消しの履歴はそのまま。
    static func applyStyle(to storage: NSMutableAttributedString, index: Int) {
        let text = storage.string as NSString
        let title = NoteText.titleParagraph(in: text)
        storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        storage.setAttributes(titleAttributes, range: title)

        // 箇条書き：折り返した2行目からを、記号のあとにそろえる
        var location = NSMaxRange(title)
        while location < text.length {
            let line = NoteFormat.lineRange(in: text, at: location)
            if let prefix = NoteFormat.listPrefix(in: text, line: line) {
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineSpacing = lineSpacing
                paragraph.headIndent = ceil(
                    text.substring(with: prefix.range).size(withAttributes: [.font: font]).width)
                let end = min(NSMaxRange(line) + 1, text.length)
                storage.addAttribute(
                    .paragraphStyle, value: paragraph, range: NSRange(location: line.location, length: end - line.location))
            }
            location = NSMaxRange(line) + 1
        }

        // マーカー：中身にその枚の紐の色を敷き、「==」は薄くする
        for highlight in NoteFormat.highlights(in: text) {
            storage.addAttribute(.backgroundColor, value: NoteColors.highlight(index), range: highlight.content)
            for mark in [highlight.open, highlight.close] {
                storage.addAttribute(.foregroundColor, value: markColor, range: mark)
            }
        }
    }

    /// マーカーの「==」の色（字として残すが、目立たせない）
    static let markColor = (UIColor(named: "Ink") ?? .label).withAlphaComponent(0.3)

    // MARK: つなぐ

    func attach(_ textView: UITextView) {
        self.textView = textView
        textView.delegate = self
        (textView as? NoteEditorView)?.onUpArrow = { [weak self] in self?.upArrow() ?? false }
        textView.inputAccessoryView = makeAccessory()
        show(store.selected)
    }

    // MARK: 箇条書きとマーカー

    /// キーボードの上の帯。箇条書きとマーカーの2つだけ
    private func makeAccessory() -> UIView {
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        bar.items = [bulletButton, .fixedSpace(8), highlightButton, .flexibleSpace()]
        bar.tintColor = UIColor(named: "Ink") ?? .label
        // 帯は透明にして、書く面の色を透かす（ボタンだけが浮かぶように）
        let appearance = UIToolbarAppearance()
        appearance.configureWithTransparentBackground()
        bar.standardAppearance = appearance
        bar.compactAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.sizeToFit()
        return bar
    }

    private func makeButton(symbol: String, label: String, action: @escaping () -> Void) -> UIBarButtonItem {
        let item = UIBarButtonItem(image: UIImage(systemName: symbol), primaryAction: UIAction { _ in action() })
        item.accessibilityLabel = label
        return item
    }

    /// カーソルのある行（選んでいる行）に「・」を付ける、または外す
    func toggleBullet() {
        guard let textView else { return }
        commitComposition()
        guard let change = NoteFormat.toggleBullet(in: textView.text as NSString, selection: textView.selectedRange)
        else { return }
        apply(change, to: textView)
    }

    /// 選んだところにマーカーを引く、または外す
    func toggleHighlight() {
        guard let textView else { return }
        commitComposition()
        apply(NoteFormat.toggleHighlight(in: textView.text as NSString, selection: textView.selectedRange), to: textView)
    }

    /// 書き換えを、取り消しできる形で当てる
    private func apply(_ change: NoteFormat.Change, to textView: UITextView) {
        if change.range.length > 0 || !change.replacement.isEmpty,
            let start = textView.position(from: textView.beginningOfDocument, offset: change.range.location),
            let end = textView.position(from: start, offset: change.range.length),
            let range = textView.textRange(from: start, to: end)
        {
            textView.replace(range, withText: change.replacement)
        }
        textView.selectedRange = change.selection
        textView.scrollRangeToVisible(change.selection)
        textDidChange(textView)
        updateTypingAttributes(textView)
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

    /// 初回ガイドで選んだ型を1枚目に入れ、書きはじめるところ（タイトルの「〇〇」）を選んでおく。
    /// 書く画面を作る前に呼ぶ（作ったときに、そこへカーソルが立つ）。
    func begin(with template: FirstNoteTemplate) {
        let index = 0
        store.selected = index
        store.setText(template.text, for: index)
        store.save(index)
        selections[index] = template.selection
        if textView != nil { show(index) }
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
        textView.attributedText = Self.styled(text, index: index)
        styledText = text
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
        textView.attributedText = Self.styled(text, index: index)
        styledText = text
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
        let text = textView.text as NSString
        let end = NoteText.titleEnd(in: text)
        let caret = location ?? textView.selectedRange.location
        let inTitle = caret <= end
        var typing = inTitle ? Self.titleAttributes : Self.attributes
        // マーカーの中で打つ字にも、色を敷いておく（打ったあとに付け直すまでのあいだ）
        if NoteFormat.highlights(in: text).contains(where: {
            caret > $0.content.location && caret <= NSMaxRange($0.content)
        }) {
            typing[.backgroundColor] = NoteColors.highlight(store.selected)
        }
        textView.typingAttributes = typing
        bulletButton.isEnabled = NSMaxRange(textView.selectedRange) > end
    }

    /// 中身が変わったら、書式を付け直す（タイトルと本文の境目・箇条書き・マーカー）。変換中は触らない。
    private func restyleIfNeeded(_ textView: UITextView) {
        guard textView.markedTextRange == nil, textView.text != styledText else { return }
        let storage = textView.textStorage
        storage.beginEditing()
        Self.applyStyle(to: storage, index: store.selected)
        storage.endEditing()
        styledText = textView.text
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
            // 箇条書きの行での改行：次の行にも記号を付ける。記号だけの行なら箇条書きを終える
            if text == "\n" {
                switch NoteFormat.returnKey(in: textView.text as NSString, range: range) {
                case .none:
                    break
                case .insert(let continuation):
                    textView.insertText(continuation)
                    textView.scrollRangeToVisible(textView.selectedRange)
                    return false
                case .removePrefix(let prefix):
                    apply(
                        NoteFormat.Change(
                            range: prefix, replacement: "", selection: NSRange(location: prefix.location, length: 0)),
                        to: textView)
                    return false
                }
            }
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
        textDidChange(textView)
    }

    private func textDidChange(_ textView: UITextView) {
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

    /// 選んだときに出るメニューに「マーカー」を足す
    func textView(
        _ textView: UITextView, editMenuForTextIn range: NSRange, suggestedActions: [UIMenuElement]
    ) -> UIMenu? {
        guard range.length > 0 else { return nil }
        let highlight = UIAction(title: "マーカー", image: UIImage(systemName: "highlighter")) { [weak self] _ in
            self?.toggleHighlight()
        }
        return UIMenu(children: [highlight] + suggestedActions)
    }
}
