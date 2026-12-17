import CoreText
import CloudKit
import StoreKitTest
import SwiftUI
import Foundation
import Testing
import UIKit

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

// MARK: - 購入

struct PurchasesTests {
    @Test func 一から三枚目は無料で四枚目から鍵() {
        #expect((0..<3).allSatisfy { Purchases.isOpen($0, unlocked: false) })
        #expect((3..<7).allSatisfy { !Purchases.isOpen($0, unlocked: false) })
        #expect((0..<7).allSatisfy { Purchases.isOpen($0, unlocked: true) })
    }

    @Test func 買ったことは端末に覚えていて確かめる前は閉じない() {
        let defaults = UserDefaults(suiteName: "purchases-\(UUID())")!
        defaults.set(true, forKey: "allNotesUnlocked")
        let purchases = Purchases(defaults: defaults, startsListening: false)
        #expect(purchases.isOpen(6))
        #expect(!purchases.isConfirmedLocked(6))

        let fresh = Purchases(defaults: UserDefaults(suiteName: "purchases-\(UUID())")!, startsListening: false)
        #expect(!fresh.isOpen(3))
        #expect(!fresh.isConfirmedLocked(3))  // App Store に確かめるまでは、開いている枚を閉じない
    }
}

/// テスト用の App Store（SevenNotes.storekit）で、本当に買って・返金して・復元する
@Suite(.serialized, .timeLimit(.minutes(1)))
struct PurchaseFlowTests {
    @Test func 三百九十円で買うと四枚目から開き返金で閉じ復元で戻る() async throws {
        let session = try SKTestSession(configurationFileNamed: "SevenNotes")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()

        let purchases = Purchases(
            defaults: UserDefaults(suiteName: "flow-\(UUID())")!, startsListening: false)
        await purchases.loadProduct()
        let product = try #require(purchases.product)
        #expect(product.displayPrice.contains("390"))
        #expect(product.type == .nonConsumable)

        await purchases.refresh()
        #expect(!purchases.isUnlocked)
        #expect(purchases.isConfirmedLocked(3))

        // 買ったことにする（単体テストには購入の確認画面を出す場所がないため、テスト用 App Store 側で起こす）
        _ = try await session.buyProduct(identifier: Purchases.productID)
        await refresh(purchases, until: true)
        #expect(purchases.isUnlocked)
        #expect(purchases.isOpen(6))

        // 入れ直した端末（端末の記録なし）でも、復元で開く
        let reinstalled = Purchases(
            defaults: UserDefaults(suiteName: "flow-\(UUID())")!, startsListening: false)
        #expect(!reinstalled.isUnlocked)
        await reinstalled.restore()
        #expect(reinstalled.isUnlocked)

        // 返金されたら閉じる
        let transaction = try #require(session.allTransactions().first)
        try session.refundTransaction(identifier: UInt(transaction.identifier))
        await refresh(purchases, until: false)
        #expect(!purchases.isUnlocked)
        #expect(purchases.isConfirmedLocked(3))
    }

    /// テスト用 App Store の購入の記録は、少し遅れて反映される。変わるまで（最長5秒）数え直す
    private func refresh(_ purchases: Purchases, until unlocked: Bool) async {
        for _ in 0..<50 {
            await purchases.refresh()
            if purchases.isUnlocked == unlocked { return }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }
}

// MARK: - 初めて開いたときの問いとガイド

@MainActor
struct OnboardingTests {
    @Test func 初めてで白紙なら出し見たあとや書いてあれば出さない() {
        let empty = Array(repeating: "", count: 7)
        #expect(Onboarding.shouldShow(hasSeen: false, texts: empty))
        #expect(!Onboarding.shouldShow(hasSeen: true, texts: empty))
        var written = empty
        written[4] = "前の版で書いたメモ"
        #expect(!Onboarding.shouldShow(hasSeen: false, texts: written))
    }

    @Test func ガイドの枚数と見出しと文がそろっている() {
        #expect(Onboarding.pageCount == 6)
        #expect(Copy.titles.count == Onboarding.pageCount)
        #expect(Copy.bodies.count == Onboarding.pageCount)
        #expect(!Copy.lead.isEmpty)
        #expect(Copy.leadPage < Onboarding.pageCount)
    }

    @Test func 問いは1つだけで_見本のメモは型と同じ3種類ある() {
        #expect(Copy.question.filter { $0 == "？" }.count == 1)
        #expect(Copy.samples.map(\.kind) == FirstNoteTemplate.all.map(\.kind))
        // 見本のメモは紐の色（7色）で塗るので、7枚を超えない
        #expect(Copy.samples.count <= NoteStore.noteCount)
    }

    @Test func 最初の1枚の型は3つあり_札に見えているとおりに入る() {
        #expect(FirstNoteTemplate.all.count == 3)
        #expect(Set(FirstNoteTemplate.all.map(\.id)).count == FirstNoteTemplate.all.count)
        for template in FirstNoteTemplate.all {
            let text = template.text as NSString
            // タイトル（1行目）は札の見出し（型の名前）、その下は札の本文そのまま
            #expect(text.substring(to: NoteFormat.titleEnd(in: text)) == template.name)
            #expect(template.text == template.name + "\n" + template.body)
            // 書きはじめる印は、本文の1行目にある
            #expect(template.selection.length == (FirstNoteTemplate.blank as NSString).length)
            #expect(template.selection.location > NoteFormat.titleEnd(in: text), "\(template.name)")
            #expect(!template.body.prefix(while: { $0 != "\n" }).isEmpty)
            #expect(template.body.prefix(while: { $0 != "\n" }).contains(FirstNoteTemplate.blank))
        }
        #expect(FirstNoteTemplate.all[0].text.hasPrefix("AIの出力の「良い」の条件\n〇〇で大事なこと\n"))
    }

    @Test func 型を選ぶと1枚目に入り_書く画面は印を選んだ状態で開く() {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = NoteStore(directory: dir, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.selected = 2
        let controller = EditorController(store: store)
        let template = FirstNoteTemplate.all[1]
        controller.begin(with: template)
        #expect(store.selected == 0)
        #expect(store.texts[0] == template.text)
        // 保存もすんでいる（すぐ閉じても残る）
        let saved = try? String(contentsOf: NoteStore.fileURL(for: 0, in: dir), encoding: .utf8)
        #expect(saved == template.text)

        let textView = NoteEditorView()
        controller.attach(textView)
        #expect(textView.text == template.text)
        #expect(textView.selectedRange == template.selection)
    }
}

// MARK: - 画面の明るさ

struct AppearanceSettingTests {
    @Test func 選んでいなければiPhoneに合わせ_ライトとダークはその色で固定する() {
        #expect(AppearanceSetting(rawValue: UserDefaults(suiteName: UUID().uuidString)!.string(forKey: AppearanceSetting.key) ?? "") == nil)
        #expect(AppearanceSetting.system.style == .unspecified)
        #expect(AppearanceSetting.light.style == .light)
        #expect(AppearanceSetting.dark.style == .dark)
        #expect(AppearanceSetting.allCases.map(\.title) == ["iPhone に合わせる", "ライト", "ダーク"])
    }

    @MainActor @Test func 選んだものを覚える() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        #expect(AppearanceSetting.current(in: defaults) == .system)
        AppearanceSetting.dark.choose(in: defaults)
        #expect(AppearanceSetting.current(in: defaults) == .dark)
        AppearanceSetting.system.choose(in: defaults)
        #expect(AppearanceSetting.current(in: defaults) == .system)
    }
}

// MARK: - しおり紐の色

struct NoteColorsTests {
    /// WCAG のコントラスト比（HIG の「アクセシビリティ」が使う基準）
    private static func contrast(_ a: UIColor, _ b: UIColor) -> Double {
        func luminance(_ color: UIColor) -> Double {
            var (r, g, bl, al): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            color.getRed(&r, green: &g, blue: &bl, alpha: &al)
            func lin(_ c: CGFloat) -> Double {
                let c = Double(c)
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(bl)
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /// 背景に Ink を opacity の割合で重ねた色
    private static func ink(_ opacity: Double, over background: UIColor, _ traits: UITraitCollection) -> UIColor {
        let ink = UIColor(named: "Ink")!.resolvedColor(with: traits)
        var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        ink.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        background.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = CGFloat(opacity)
        return UIColor(red: r2 + (r1 - r2) * t, green: g2 + (g1 - g2) * t, blue: b2 + (b1 - b2) * t, alpha: 1)
    }

    @Test func 補足の文字と鍵の印はどの枚の色でも読める濃さ() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            let paper = UIColor(named: "Paper")!.resolvedColor(with: traits)
            let backgrounds = [paper] + (0..<NoteStore.noteCount).flatMap {
                [NoteColors.screen($0).resolvedColor(with: traits), NoteColors.card($0).resolvedColor(with: traits)]
            }
            for background in backgrounds {
                #expect(Self.contrast(Self.ink(NoteColors.secondaryOpacity, over: background, traits), background) >= 4.5)
                #expect(Self.contrast(Self.ink(NoteColors.glyphOpacity, over: background, traits), background) >= 3)
            }
        }
    }

    @Test func 紐の色はWeb版と同じ() {
        let light = UITraitCollection(userInterfaceStyle: .light)
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        NoteColors.ribbon(0).resolvedColor(with: light).getRed(&r, green: &g, blue: &b, alpha: &a)
        #expect(Int((r * 255).rounded()) == 0xd2)
        #expect(Int((g * 255).rounded()) == 0x55)
        #expect(Int((b * 255).rounded()) == 0x3a)
    }

    @Test func 書く面は紙に紐の色を1割混ぜる() {
        let light = UITraitCollection(userInterfaceStyle: .light)
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        NoteColors.screen(0).resolvedColor(with: light).getRed(&r, green: &g, blue: &b, alpha: &a)
        // 紙 #f5f3ee と朱 #d2553a を 9:1
        #expect(abs(r * 255 - (0xf5 * 0.9 + 0xd2 * 0.1)) < 1)
        #expect(abs(g * 255 - (0xf3 * 0.9 + 0x55 * 0.1)) < 1)
        #expect(abs(b * 255 - (0xee * 0.9 + 0x3a * 0.1)) < 1)
    }

    @Test func 暗いときはどの枚も黒い地に白い字で_紐も白() {
        let dark = UITraitCollection(userInterfaceStyle: .dark)
        func hex(_ color: UIColor) -> [Int] {
            var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
            color.resolvedColor(with: dark).getRed(&r, green: &g, blue: &b, alpha: &a)
            return [r, g, b].map { Int(($0 * 255).rounded()) }
        }
        for index in 0..<NoteStore.noteCount {
            #expect(hex(NoteColors.screen(index)) == [0, 0, 0])
        }
        #expect(hex(UIColor(named: "Ink")!) == [255, 255, 255])
        // 紐もどの枚も白。明るいときは、その枚の紐の色のまま
        for index in 0..<NoteStore.noteCount {
            #expect(hex(NoteColors.band(index)) == [255, 255, 255])
            let light = UITraitCollection(userInterfaceStyle: .light)
            #expect(NoteColors.band(index).resolvedColor(with: light) == NoteColors.ribbon(index).resolvedColor(with: light))
        }
    }
}

// MARK: - タイトルと本文

struct NoteTextTests {
    @Test func 一行目がタイトルで残りが本文() {
        #expect(NoteText.split("買い物\n牛乳\n卵") == ("買い物", "牛乳\n卵"))
        #expect(NoteText.split("買い物") == ("買い物", ""))
        #expect(NoteText.split("") == ("", ""))
        #expect(NoteText.split("\n本文") == ("", "本文"))
    }

    @Test func 分けてまとめ直すと元に戻る() {
        for text in ["", "a", "a\nb", "\nb", "a\n\nb", "a\nb\n", "\n\n"] {
            let (title, body) = NoteText.split(text)
            #expect(NoteText.join(title: title, body: body) == text, "\(text.debugDescription)")
        }
    }

    @Test func タイトルの段落は改行まで() {
        #expect(NoteText.titleParagraph(in: "買い物\n牛乳") == NSRange(location: 0, length: 4))
        #expect(NoteText.titleParagraph(in: "買い物") == NSRange(location: 0, length: 3))
        #expect(NoteText.titleParagraph(in: "") == NSRange(location: 0, length: 0))
    }

    @Test func タイトルで改行すると本文の頭へ移る() {
        // 本文があるとき：タイトルのどこで改行しても、タイトルを割らずに本文の頭へ
        #expect(NoteText.edit(in: "買い物\n牛乳", range: NSRange(location: 1, length: 0), replacement: "\n") == .moveCursor(to: 4))
        #expect(NoteText.edit(in: "買い物\n牛乳", range: NSRange(location: 3, length: 0), replacement: "\n") == .moveCursor(to: 4))
        // タイトルだけで、最後で改行：そのまま改行を入れる
        #expect(NoteText.edit(in: "買い物", range: NSRange(location: 3, length: 0), replacement: "\n") == .allow)
        // タイトルだけで、途中で改行：最後に改行を足す
        #expect(NoteText.edit(in: "買い物", range: NSRange(location: 1, length: 0), replacement: "\n") == .appendNewline)
        // 本文の中の改行はふつうに入る
        #expect(NoteText.edit(in: "買い物\n牛乳", range: NSRange(location: 6, length: 0), replacement: "\n") == .allow)
    }

    @Test func 本文の頭でBackspaceを押すとタイトルの終わりへ戻る() {
        #expect(NoteText.edit(in: "買い物\n牛乳", range: NSRange(location: 3, length: 1), replacement: "") == .moveCursor(to: 3))
        // 本文が空なら改行ごと消す
        #expect(NoteText.edit(in: "買い物\n", range: NSRange(location: 3, length: 1), replacement: "") == .allow)
        // 本文の中の Backspace はふつうに消す
        #expect(NoteText.edit(in: "買い物\n牛乳", range: NSRange(location: 5, length: 1), replacement: "") == .allow)
    }

    @Test func 片方しか変えていなければ変えたほうを残す() {
        #expect(NoteText.merge(local: "a", base: "a", server: "b") == "b")
        #expect(NoteText.merge(local: "c", base: "a", server: "a") == "c")
        #expect(NoteText.merge(local: "x", base: "a", server: "x") == "x")
    }

    @Test func 片方が空なら空でないほうを残す() {
        #expect(NoteText.merge(local: "", base: nil, server: "iCloud の中身") == "iCloud の中身")
        #expect(NoteText.merge(local: "端末の中身", base: nil, server: "") == "端末の中身")
        // こちらで消した直後に、もう1台が書き足していた：書き足したほうを残す
        #expect(NoteText.merge(local: "", base: "a", server: "a\nb") == "a\nb")
    }

    @Test func 書き足しただけなら長いほうを残す() {
        #expect(NoteText.merge(local: "買い物\n牛乳\n卵", base: nil, server: "買い物\n牛乳") == "買い物\n牛乳\n卵")
        #expect(NoteText.merge(local: "a", base: "x", server: "a\nb") == "a\nb")
    }

    @Test func 両方で違うことを書いたら両方を残す() {
        let merged = NoteText.merge(local: "買い物\n牛乳", base: "買い物", server: "買い物\nパン")
        #expect(merged == "買い物\n牛乳\n\n\(NoteText.conflictSeparator)\n買い物\nパン")
        // 合わせた中身を、もう一度同じ相手と合わせても増えない
        #expect(NoteText.merge(local: merged, base: "買い物\nパン", server: "買い物\nパン") == merged)
    }
}

// MARK: - iCloud から届いた中身

@MainActor
struct RemoteChangeTests {
    @Test func 届いた中身はすぐ保存され送り返さない() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = NoteStore(directory: dir, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        var saved: [Int] = []
        var received: [Int] = []
        store.didSave = { saved.append($0) }
        store.didReceive = { received.append($0) }

        store.applyRemote("もう1台で書いた", to: 2)
        let file = try String(contentsOf: NoteStore.fileURL(for: 2, in: dir), encoding: .utf8)
        #expect(file == "もう1台で書いた")
        #expect(store.texts[2] == "もう1台で書いた")
        #expect(received == [2])
        #expect(saved.isEmpty)

        store.setText("この端末で書いた", for: 4)
        store.save(4)
        #expect(saved == [4])
    }

    @Test func レコードの名前と枚の番号() {
        #expect(CloudSync.recordID(for: 0).recordName == "note-1")
        #expect(CloudSync.recordID(for: 6).recordName == "note-7")
        for index in 0..<NoteStore.noteCount {
            #expect(CloudSync.index(of: CloudSync.recordID(for: index)) == index)
        }
        #expect(CloudSync.index(of: CKRecord.ID(recordName: "note-8", zoneID: CloudSync.zoneID)) == nil)
        #expect(CloudSync.index(of: CKRecord.ID(recordName: "note-1")) == nil)  // 別のゾーン
    }

    @Test func レコードの印を保存して戻せる() throws {
        let record = CKRecord(recordType: CloudSync.recordType, recordID: CloudSync.recordID(for: 3))
        record[CloudSync.textKey] = "中身は印に入らない" as NSString
        let restored = try #require(CloudSync.decodeRecord(CloudSync.encodeFields(of: record)))
        #expect(restored.recordID == record.recordID)
        #expect(restored.recordType == CloudSync.recordType)
        #expect(restored[CloudSync.textKey] == nil)
    }

    @Test func 記録は書いて読み直せる() {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString)/iCloud.json")
        var ledger = SyncLedger()
        ledger.notes[1] = .init(fields: Data([1, 2, 3]), base: "そろっていた中身")
        ledger.save(to: url)
        let loaded = SyncLedger.load(from: url)
        #expect(loaded.notes == ledger.notes)
        #expect(loaded.state == nil)
        // 壊れた記録は捨てて、初めからにする
        try? Data("こわれた".utf8).write(to: url)
        #expect(SyncLedger.load(from: url).notes == SyncLedger.emptyNotes)
    }
}

// MARK: - 本文の欄

@MainActor
struct EditorTests {
    private func makeEditor(_ text: String) -> (EditorController, NoteEditorView) {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = NoteStore(directory: dir, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        store.setText(text, for: 0)
        let controller = EditorController(store: store)
        let textView = NoteEditorView()
        controller.attach(textView)
        return (controller, textView)
    }

    private func pointSize(_ textView: UITextView, at index: Int) -> CGFloat? {
        (textView.textStorage.attribute(.font, at: index, effectiveRange: nil) as? UIFont)?.pointSize
    }

    @Test func 一行目だけ大きい字になる() {
        let (_, textView) = makeEditor("買い物\n牛乳")
        #expect(pointSize(textView, at: 0) == EditorController.titleFont.pointSize)
        #expect(pointSize(textView, at: 4) == EditorController.font.pointSize)
        #expect(EditorController.titleFont.pointSize > EditorController.font.pointSize)
        #expect(EditorController.titleFont.fontDescriptor.symbolicTraits.contains(.traitBold))
    }

    @Test func タイトルを上に寄せても本文の位置は変わらない() {
        // 紐の下の空きを詰めた分だけタイトルの下を空ける。もとは 20 + 12
        #expect(NoteTextView.topInset < 20)
        #expect(NoteTextView.topInset + EditorController.titleSpacing == CGFloat(20 + 12))
    }

    @Test func 本文の和文はiOSの本文と同じ太さ() {
        // iOS が本文（Regular）の日本語に使うのはヒラギノ角ゴ W4。それより細い W3 にしない
        let japanese = CTFontCreateForString(
            EditorController.font as CTFont, "あ漢" as CFString, CFRange(location: 0, length: 2))
        #expect(CTFontCopyPostScriptName(japanese) as String == "HiraginoSans-W4")
    }

    /// タイトルのすぐ下の行の頭では、UIKit が直前の字（タイトルの改行）の字を引き継ぐ。
    /// そのまま変換を始めると、変換中の字がタイトルの大きな太字で出てしまう。
    @Test func タイトルのすぐ下に打つ字は本文の大きさ() {
        let (controller, textView) = makeEditor("買い物\n")
        textView.selectedRange = NSRange(location: 4, length: 0)
        textView.typingAttributes = EditorController.titleAttributes  // UIKit が引き継いだ状態
        let allowed = controller.textView(
            textView, shouldChangeTextIn: NSRange(location: 4, length: 0), replacementText: "か")
        #expect(allowed)
        let font = textView.typingAttributes[.font] as? UIFont
        #expect(font?.pointSize == EditorController.font.pointSize)
        #expect(font?.fontDescriptor.symbolicTraits.contains(.traitBold) == false)
    }

    @Test func タイトルで改行すると本文の頭へ() {
        let (controller, textView) = makeEditor("買い物\n牛乳")
        textView.selectedRange = NSRange(location: 1, length: 0)
        let allowed = controller.textView(textView, shouldChangeTextIn: NSRange(location: 1, length: 0), replacementText: "\n")
        #expect(!allowed)
        #expect(textView.text == "買い物\n牛乳")
        #expect(textView.selectedRange == NSRange(location: 4, length: 0))
    }

    @Test func タイトルの途中で改行すると最後に改行を足す() {
        let (controller, textView) = makeEditor("買い物")
        textView.selectedRange = NSRange(location: 1, length: 0)
        _ = controller.textView(textView, shouldChangeTextIn: NSRange(location: 1, length: 0), replacementText: "\n")
        #expect(textView.text == "買い物\n")
        #expect(textView.selectedRange == NSRange(location: 4, length: 0))
        #expect(controller.store.texts[0] == "買い物\n")
    }

    @Test func 本文の頭でBackspaceを押すとタイトルの終わりへ() {
        let (controller, textView) = makeEditor("買い物\n牛乳")
        textView.selectedRange = NSRange(location: 4, length: 0)
        let allowed = controller.textView(textView, shouldChangeTextIn: NSRange(location: 3, length: 1), replacementText: "")
        #expect(!allowed)
        #expect(textView.text == "買い物\n牛乳")
        #expect(textView.selectedRange == NSRange(location: 3, length: 0))
    }

    @Test func 改行を消すと字の大きさを付け直す() {
        let (controller, textView) = makeEditor("買い物\n")
        // 本文が空のときの Backspace は改行ごと消える
        textView.textStorage.replaceCharacters(in: NSRange(location: 3, length: 1), with: "")
        textView.insertText("牛乳")  // タイトルの続きに打つ
        controller.textViewDidChange(textView)
        #expect(textView.text == "買い物牛乳")
        #expect(pointSize(textView, at: 4) == EditorController.titleFont.pointSize)
    }

    @Test func タイトルが空なら薄くタイトルと出す() {
        let (controller, textView) = makeEditor("")
        #expect(textView.showsPlaceholder)
        textView.insertText("買い物")
        controller.textViewDidChange(textView)
        #expect(!textView.showsPlaceholder)
    }

    /// 1文字打つたびに紐が描き直される。そのときに変換を確定させてしまうと、日本語が打てない
    /// （「かんじ」と打つと「kあnjい」になる）。画面全体を出して確かめる。
    @Test func 変換中に紐が描き直されても変換は切れない() async throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = NoteStore(directory: dir, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let controller = EditorController(store: store)
        let purchases = Purchases(defaults: UserDefaults(suiteName: UUID().uuidString)!, startsListening: false)
        let host = UIHostingController(
            rootView: ContentView(store: store, controller: controller, sync: nil, purchases: purchases))
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        host.view.layoutIfNeeded()
        let textView = try #require(Self.find(NoteEditorView.self, in: host.view))

        textView.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0))
        #expect(textView.markedTextRange != nil)
        controller.textViewDidChange(textView)  // 打った字が中身に入り、紐が描き直される
        try await Task.sleep(for: .milliseconds(200))
        host.view.layoutIfNeeded()

        #expect(textView.markedTextRange != nil)
        #expect(store.texts[0] == "か")
    }

    private static func find<T: UIView>(_ type: T.Type, in view: UIView) -> T? {
        if let match = view as? T { return match }
        for child in view.subviews {
            if let match = find(type, in: child) { return match }
        }
        return nil
    }

    @Test func 届いた中身は開いている本文にも入る() {
        let (controller, textView) = makeEditor("買い物\n牛乳")
        textView.selectedRange = NSRange(location: 2, length: 0)
        controller.store.applyRemote("買い物\n牛乳\n卵", to: 0)
        #expect(textView.text == "買い物\n牛乳\n卵")
        #expect(textView.selectedRange == NSRange(location: 2, length: 0))
        #expect(pointSize(textView, at: 0) == EditorController.titleFont.pointSize)
    }
}

struct PurchaseSheetCopyTests {
    @Test func 説明は2行で一行が画面に収まる() {
        let lines = PurchaseSheet.lead.split(separator: "\n")
        #expect(lines.count <= 2)
        for line in lines { #expect(line.count <= 20) }
    }

    @Test func ボタンは何が開くかと値段を出す() {
        #expect(PurchaseSheet.buyTitle(price: "¥390") == "残りの4枚を開く（¥390）")
        #expect(PurchaseSheet.buyTitle(price: nil) == "残りの4枚を開く")
    }
}
