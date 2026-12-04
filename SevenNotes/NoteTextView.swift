import SwiftUI
import UIKit

/// 本文。日本語の変換を確実に扱うため、UIKit の UITextView をそのまま使う。
///
/// updateUIView では何もしない。SwiftUI の再描画のたびに本文を入れ直すと、
/// 変換中の文字が壊れる（「か」が「kあ」になる類いの不具合の原因）。
struct NoteTextView: UIViewRepresentable {
    let controller: EditorController

    func makeUIView(context: Context) -> UITextView {
        let textView = FocusOnLaunchTextView()
        textView.backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: 20, left: 18, bottom: 32, right: 18)
        textView.alwaysBounceVertical = true
        textView.keyboardDismissMode = .interactive
        // プレーンテキストとして扱う（AIへの指示文などで記号が勝手に変わらないように）
        textView.smartQuotesType = .no
        textView.smartDashesType = .no
        textView.smartInsertDeleteType = .no
        textView.allowsEditingTextAttributes = false
        textView.tintColor = UIColor(named: "AccentColor")
        textView.accessibilityIdentifier = "editor"
        textView.accessibilityLabel = "本文"
        controller.attach(textView)
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {}
}

/// 起動して画面に出た瞬間にカーソルを立て、すぐ書けるようにする。
private final class FocusOnLaunchTextView: UITextView {
    private var hasFocusedOnce = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, !hasFocusedOnce else { return }
        hasFocusedOnce = true
        DispatchQueue.main.async { [weak self] in
            self?.becomeFirstResponder()
        }
    }
}
