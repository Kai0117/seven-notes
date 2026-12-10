import Foundation
import Testing
import UIKit

@testable import SevenNotes

/// 書き換えを当てた結果の中身と、選ぶ範囲
private func applied(_ change: NoteFormat.Change?, to text: String) -> (text: String, selection: NSRange)? {
    guard let change else { return nil }
    let result = (text as NSString).replacingCharacters(in: change.range, with: change.replacement)
    return (result, change.selection)
}

private func caret(_ location: Int) -> NSRange { NSRange(location: location, length: 0) }

private func length(_ text: String) -> Int { (text as NSString).length }

struct NoteFormatTests {
    // MARK: 改行で箇条書きを続ける

    @Test func 箇条書きの行で改行すると次の行にも記号が付く() {
        let text = "買うもの\n・牛乳"
        #expect(NoteFormat.returnKey(in: text as NSString, range: caret(length(text))) == .insert("\n・"))
    }

    @Test func 番号は1つ進める() {
        let text = "手順\n1. 洗う"
        #expect(NoteFormat.returnKey(in: text as NSString, range: caret(length(text))) == .insert("\n2. "))
        let ten = "手順\n9) 干す"
        #expect(NoteFormat.returnKey(in: ten as NSString, range: caret(length(ten))) == .insert("\n10) "))
    }

    @Test func 字下げと記号のあとの空白も引き継ぐ() {
        let text = "題\n  - 中の項目"
        #expect(NoteFormat.returnKey(in: text as NSString, range: caret(length(text))) == .insert("\n  - "))
    }

    @Test func 記号だけの行で改行すると箇条書きを終える() {
        let text = "買うもの\n・牛乳\n・"
        #expect(
            NoteFormat.returnKey(in: text as NSString, range: caret(length(text)))
                == .removePrefix(NSRange(location: 9, length: 1)))
    }

    @Test func 箇条書きでない行とタイトルではふつうに改行する() {
        let text = "・タイトル\n本文の行"
        #expect(NoteFormat.returnKey(in: text as NSString, range: caret(3)) == .none)
        #expect(NoteFormat.returnKey(in: text as NSString, range: caret(length(text))) == .none)
    }

    @Test func 記号に見えても箇条書きでないものは拾わない() {
        for line in ["-5度", "1.5kg", "*注意"] {
            let text = "題\n" + line
            #expect(NoteFormat.returnKey(in: text as NSString, range: caret(length(text))) == .none)
        }
    }

    @Test func 記号より前にカーソルがあればふつうに改行する() {
        let text = "題\n・牛乳"
        #expect(NoteFormat.returnKey(in: text as NSString, range: caret(2)) == .none)
    }

    // MARK: 箇条書きを付ける・外す

    @Test func 本文の行に記号を付けてカーソルも進める() {
        let text = "買うもの\n牛乳"
        let result = applied(NoteFormat.toggleBullet(in: text as NSString, selection: caret(7)), to: text)
        #expect(result?.text == "買うもの\n・牛乳")
        #expect(result?.selection == caret(8))
    }

    @Test func 箇条書きの行なら記号を外す() {
        let text = "買うもの\n・牛乳"
        let result = applied(NoteFormat.toggleBullet(in: text as NSString, selection: caret(8)), to: text)
        #expect(result?.text == "買うもの\n牛乳")
        #expect(result?.selection == caret(7))
    }

    @Test func 空の行にも記号を付けられる() {
        let text = "買うもの\n"
        let result = applied(NoteFormat.toggleBullet(in: text as NSString, selection: caret(5)), to: text)
        #expect(result?.text == "買うもの\n・")
        #expect(result?.selection == caret(6))
    }

    @Test func 複数行を選ぶと空でない行にまとめて付ける() {
        let text = "題\n牛乳\n\n・卵\nパン"
        let result = applied(
            NoteFormat.toggleBullet(in: text as NSString, selection: NSRange(location: 2, length: length(text) - 2)),
            to: text)
        #expect(result?.text == "題\n・牛乳\n\n・卵\n・パン")
    }

    @Test func 選んだ行がみな箇条書きならまとめて外す() {
        let text = "題\n・牛乳\n- 卵\n1. パン"
        let result = applied(
            NoteFormat.toggleBullet(in: text as NSString, selection: NSRange(location: 2, length: length(text) - 2)),
            to: text)
        #expect(result?.text == "題\n牛乳\n卵\nパン")
    }

    @Test func タイトルの中では付けない() {
        #expect(NoteFormat.toggleBullet(in: "題" as NSString, selection: caret(1)) == nil)
        #expect(NoteFormat.toggleBullet(in: "題\n本文" as NSString, selection: caret(0)) == nil)
    }

    @Test func タイトルからまたいで選ぶと本文の行だけに付ける() {
        let text = "題\n牛乳"
        let result = applied(
            NoteFormat.toggleBullet(in: text as NSString, selection: NSRange(location: 0, length: length(text))),
            to: text)
        #expect(result?.text == "題\n・牛乳")
    }

    // MARK: マーカー

    @Test func 二つの印で挟んだところがマーカー() {
        let text = "題\n大事なのは==店名が読める==こと" as NSString
        let all = NoteFormat.highlights(in: text)
        #expect(all.count == 1)
        #expect(text.substring(with: all[0].content) == "店名が読める")
    }

    @Test func 行をまたいだ印は組にしない() {
        let text = "題\n==ここから\nここまで==\n==ここ==" as NSString
        let all = NoteFormat.highlights(in: text)
        #expect(all.map { text.substring(with: $0.content) } == ["ここ"])
    }

    @Test func 印を取り除いた中身() {
        #expect(NoteFormat.plain("題\n==大事==なことと==もう1つ==") == "題\n大事なことともう1つ")
        #expect(NoteFormat.plain("片方だけ==のこる") == "片方だけ==のこる")
    }

    @Test func 選んだところにマーカーを引いて中身を選んだままにする() {
        let text = "題\n店名が読める"
        let result = applied(
            NoteFormat.toggleHighlight(in: text as NSString, selection: NSRange(location: 2, length: 2)), to: text)
        #expect(result?.text == "題\n==店名==が読める")
        #expect(result?.selection == NSRange(location: 4, length: 2))
    }

    @Test func マーカーの中を選ぶと外す() {
        let text = "題\n==店名==が読める"
        let result = applied(
            NoteFormat.toggleHighlight(in: text as NSString, selection: NSRange(location: 4, length: 2)), to: text)
        #expect(result?.text == "題\n店名が読める")
        #expect(result?.selection == NSRange(location: 2, length: 2))
    }

    @Test func 何も選ばずに押すと印を入れてあいだに立つ() {
        let text = "題\n"
        let result = applied(NoteFormat.toggleHighlight(in: text as NSString, selection: caret(2)), to: text)
        #expect(result?.text == "題\n====")
        #expect(result?.selection == caret(4))
    }

    @Test func 中身の終わりで押すとマーカーの外へ出る() {
        let text = "題\n==店名=="
        let result = applied(NoteFormat.toggleHighlight(in: text as NSString, selection: caret(6)), to: text)
        #expect(result?.text == text)
        #expect(result?.selection == caret(8))
    }

    @Test func 中身の途中で押すとマーカーを外す() {
        let text = "題\n==店名=="
        let result = applied(NoteFormat.toggleHighlight(in: text as NSString, selection: caret(5)), to: text)
        #expect(result?.text == "題\n店名")
        #expect(result?.selection == caret(3))
    }

    @Test func 複数行を選ぶと行ごとに挟む() {
        let text = "題\n牛乳\n\n卵"
        let result = applied(
            NoteFormat.toggleHighlight(in: text as NSString, selection: NSRange(location: 2, length: length(text) - 2)),
            to: text)
        #expect(result?.text == "題\n==牛乳==\n\n==卵==")
    }

    @Test func 絵文字があっても位置がずれない() {
        let text = "題\n😀==大事=="
        let all = NoteFormat.highlights(in: text as NSString)
        #expect((text as NSString).substring(with: all[0].content) == "大事")
        #expect(NoteFormat.plain(text) == "題\n😀大事")
    }

    // MARK: ほかの画面には印を出さない

    @Test func ウィジェットには印を出さない() {
        let preview = NotePreviewText(text: "==大事==なこと\n・==店名==が読める")
        #expect(preview.title == "大事なこと")
        #expect(preview.body == "・店名が読める")
    }
}

@MainActor
struct FormatEditorTests {
    private func makeEditor(_ text: String) -> (EditorController, NoteEditorView, NoteStore) {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = NoteStore(directory: dir, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.setText(text, for: 0)
        let controller = EditorController(store: store)
        let textView = NoteEditorView()
        controller.attach(textView)
        return (controller, textView, store)
    }

    @Test func キーボードの上に箇条書きとマーカーのボタンがある() {
        let (_, textView, _) = makeEditor("題\n本文")
        let labels = (textView.inputAccessoryView as? UIToolbar)?.items?.compactMap(\.accessibilityLabel)
        #expect(labels == ["箇条書き", "マーカー"])
    }

    @Test func ボタンで付けた記号は保存する中身に入る() {
        let (controller, textView, store) = makeEditor("買うもの\n牛乳")
        textView.selectedRange = NSRange(location: 7, length: 0)
        controller.toggleBullet()
        #expect(store.texts[0] == "買うもの\n・牛乳")
        #expect(textView.selectedRange == NSRange(location: 8, length: 0))
    }

    @Test func 箇条書きの行で改行すると次の行にも記号が付く() {
        let (controller, textView, store) = makeEditor("買うもの\n・牛乳")
        textView.selectedRange = NSRange(location: 8, length: 0)
        let allowed = controller.textView(textView, shouldChangeTextIn: textView.selectedRange, replacementText: "\n")
        #expect(!allowed)
        #expect(store.texts[0] == "買うもの\n・牛乳\n・")
    }

    @Test func マーカーの中身にはその枚の色を敷く() {
        let (_, textView, _) = makeEditor("題\n==大事==")
        let color = textView.textStorage.attribute(.backgroundColor, at: 4, effectiveRange: nil) as? UIColor
        #expect(color != nil)
        #expect(textView.textStorage.attribute(.backgroundColor, at: 2, effectiveRange: nil) == nil)
    }

    @Test func 字を選ぶとメニューの先頭にマーカーが出る() {
        let (controller, textView, _) = makeEditor("題\n大事")
        let menu = controller.textView(textView, editMenuForTextIn: NSRange(location: 2, length: 2), suggestedActions: [])
        #expect((menu?.children.first as? UIAction)?.title == "マーカー")
        #expect(controller.textView(textView, editMenuForTextIn: NSRange(location: 2, length: 0), suggestedActions: []) == nil)
    }

    @Test func タイトルの中では箇条書きのボタンを押せない() {
        let (controller, textView, _) = makeEditor("題\n本文")
        textView.selectedRange = NSRange(location: 1, length: 0)
        controller.textViewDidChangeSelection(textView)  // 画面の外では UIKit が呼ばないので、ここで呼ぶ
        let item = (textView.inputAccessoryView as? UIToolbar)?.items?.first { $0.accessibilityLabel == "箇条書き" }
        #expect(item?.isEnabled == false)
        textView.selectedRange = NSRange(location: 3, length: 0)
        controller.textViewDidChangeSelection(textView)
        #expect(item?.isEnabled == true)
    }
}
