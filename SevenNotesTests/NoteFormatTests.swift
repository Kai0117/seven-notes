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

    @Test func キーボードの上に箇条書きと画面の明るさのボタンがある() {
        let (_, textView, _) = makeEditor("題\n本文")
        let items = (textView.inputAccessoryView as? UIToolbar)?.items
        #expect(items?.compactMap(\.accessibilityLabel) == ["箇条書き", "画面の明るさ"])
        // 明るさのボタンは、押すとメニューが出る
        #expect(items?.first { $0.accessibilityLabel == "画面の明るさ" }?.menu != nil)
    }

    @Test func カーソルは明るいときその枚の色で暗いときは白() {
        let (_, textView, _) = makeEditor("題\n本文")
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        let light = UITraitCollection(userInterfaceStyle: .light)
        #expect(textView.tintColor.resolvedColor(with: dark) == UIColor.white.resolvedColor(with: dark))
        #expect(textView.tintColor.resolvedColor(with: light) == NoteColors.ribbon(0).resolvedColor(with: light))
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


struct WelcomeTests {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return c
    }()

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    @Test func 二日以上あいたらおかえりなさい() {
        #expect(Welcome.isReturning(last: date(7, 23), now: date(9, 1), calendar: calendar))
        #expect(Welcome.isReturning(last: date(1, 12), now: date(11, 12), calendar: calendar))
    }

    @Test func 翌日までは出さない() {
        #expect(!Welcome.isReturning(last: date(8, 9), now: date(8, 22), calendar: calendar))
        #expect(!Welcome.isReturning(last: date(8, 1), now: date(9, 23), calendar: calendar))
    }

    @Test func 初めて開いたときは出さない() {
        #expect(!Welcome.isReturning(last: nil, now: date(9, 9), calendar: calendar))
    }

    @Test func 開いた日を覚えて次は出さない() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set(date(1, 9), forKey: Welcome.key)
        #expect(Welcome.check(defaults: defaults, now: date(5, 9)))
        #expect(!Welcome.check(defaults: defaults, now: date(5, 10)))
    }
}
