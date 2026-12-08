import SwiftUI
import UIKit

/// 本文。日本語の変換を確実に扱うため、UIKit の UITextView をそのまま使う。
///
/// updateUIView では何もしない。SwiftUI の再描画のたびに本文を入れ直すと、
/// 変換中の文字が壊れる（「か」が「kあ」になる類いの不具合の原因）。
struct NoteTextView: UIViewRepresentable {
    let controller: EditorController

    /// 紐の下からタイトルまでの空き。詰めた分はタイトルの下の空き（EditorController.titleSpacing）に回し、
    /// 本文の位置は変えない（2つを足して 32）
    static let topInset: CGFloat = 8

    func makeUIView(context: Context) -> UITextView {
        let textView = NoteEditorView()
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: Self.topInset, left: 18, bottom: 32, right: 18)
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        // プレーンテキストとして扱う（AIへの指示文などで記号が勝手に変わらないように）
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.smartInsertDeleteType = .no
        textView.allowsEditingTextAttributes = false
        textView.accessibilityIdentifier = "editor"
        textView.accessibilityLabel = "本文"
        controller.attach(textView)
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {}
}

/// 本文の欄。
/// - 起動して画面に出た瞬間にカーソルを立て、すぐ書けるようにする。
/// - タイトル（1行目）が空のときは、そこに薄く「タイトル」と出す。
/// - 外付けキーボードの ↑ を、先に onUpArrow に渡す（本文の頭からタイトルの終わりへ戻るため）。
final class NoteEditorView: UITextView {
    var onUpArrow: (() -> Bool)?

    var showsPlaceholder = false {
        didSet { placeholder.isHidden = !showsPlaceholder }
    }

    private var hasFocusedOnce = false

    private let placeholder: UILabel = {
        let label = UILabel()
        label.text = "タイトル"
        label.font = EditorController.titleFont
        label.textColor = (UIColor(named: "Ink") ?? .label).withAlphaComponent(0.28)
        label.isHidden = true
        label.isAccessibilityElement = false
        return label
    }()

    init() {
        super.init(frame: .zero, textContainer: nil)
        insertSubview(placeholder, at: 0)  // カーソルより下に
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let left = textContainerInset.left + textContainer.lineFragmentPadding
        let right = textContainerInset.right + textContainer.lineFragmentPadding
        let size = placeholder.sizeThatFits(CGSize(width: bounds.width - left - right, height: .greatestFiniteMagnitude))
        placeholder.frame = CGRect(x: left, y: textContainerInset.top, width: size.width, height: size.height)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, !hasFocusedOnce else { return }
        hasFocusedOnce = true
        DispatchQueue.main.async { [weak self] in
            self?.becomeFirstResponder()
        }
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        if presses.count == 1, let key = presses.first?.key, key.keyCode == .keyboardUpArrow,
            key.modifierFlags.isDisjoint(with: [.shift, .command, .alternate, .control]),
            onUpArrow?() == true
        {
            return
        }
        super.pressesBegan(presses, with: event)
    }
}
