import SwiftUI
import UIKit

/// 画面はこれ1枚だけ。上から7本のしおり紐が垂れ、その下が本文。
/// 書く面は、開いている枚の紐の色でうっすら染める。
struct ContentView: View {
    let store: NoteStore
    let controller: EditorController
    let sync: CloudSync?
    let purchases: Purchases

    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false
    @State private var notice: Notice?
    /// 購入画面を出しているときの、押された鍵の枚（買えたらそこを開く）
    @State private var wanted: WantedNote?
    /// 「7枚を画像でシェア」の画面を出しているか
    @State private var isSharingImage = false

    var body: some View {
        NoteTextView(controller: controller)
            .overlay(alignment: .bottom) {
                if let notice {
                    NoticeView(notice: notice) { undo(notice) }
                        .padding(.bottom, 10)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                Ribbons(
                    texts: store.texts,
                    selected: store.selected,
                    isOpen: { purchases.isOpen($0) },
                    onSelect: { controller.select($0) },
                    onLocked: { wanted = WantedNote(index: $0) },
                    onCopy: copy,
                    onClear: clear,
                    onShareImage: {
                        controller.saveVisibleText()
                        isSharingImage = true
                    })
            }
            // 時計や電池の並ぶ一番上の帯まで、開いている枚の色で染める。
            // （Web 版は Safari がこの帯を塗り直さないので紙の色のままだが、アプリではその制約がない）
            // キーボードの後ろ（箇条書きのボタンが浮かぶところ）まで染める
            .background { Color(NoteColors.screen(store.selected)).ignoresSafeArea() }
            .animation(.easeOut(duration: 0.2), value: notice)
            .sensoryFeedback(.selection, trigger: store.selected)
            .sheet(item: $wanted) { _ in
                PurchaseSheet(purchases: purchases)
            }
            .sheet(isPresented: $isSharingImage) {
                ShareImageSheet(texts: store.texts, isOpen: { purchases.isOpen($0) })
            }
            .onChange(of: purchases.isUnlocked) { _, unlocked in
                // 買えたら、押した枚を開く
                guard unlocked, let wanted else { return }
                self.wanted = nil
                controller.select(wanted.index)
            }
            .onChange(of: purchases.isConfirmedLocked(store.selected), initial: true) { _, locked in
                // 返金などで鍵がかかった枚を開いていたら、1枚目に戻す（中身は消さない）
                if locked { controller.select(0) }
            }
            .onOpenURL { url in
                // ウィジェットを押したら、その1枚を開く。鍵のかかった枚なら購入画面を出す
                guard let index = NoteLink.index(from: url) else { return }
                if purchases.isOpen(index) {
                    controller.select(index)
                } else {
                    wanted = WantedNote(index: index)
                }
            }
            .task(id: notice) {
                guard let notice else { return }
                try? await Task.sleep(for: notice.undo == nil ? .seconds(notice.seconds) : .seconds(5))
                if self.notice == notice { self.notice = nil }
            }
            .onChange(of: scenePhase, initial: true) { _, phase in
                // しばらく開いていなかったら「おかえりなさい」
                switch phase {
                case .active:
                    if Welcome.check() { notice = Notice(message: Welcome.message, undo: nil, seconds: 3) }
                case .background:
                    Welcome.touch()
                default:
                    break
                }
            }
            .onChange(of: scenePhase) { _, phase in
                switch phase {
                case .inactive, .background:
                    controller.saveVisibleText()
                    if phase == .background {
                        wasInBackground = true
                        sync?.sendNow()
                    }
                case .active:
                    // もう1台で書いた分を取りに行く。アプリを開き直したら、すぐ書けるようにする
                    sync?.fetchNow()
                    if wasInBackground { controller.focus() }
                    wasInBackground = false
                @unknown default:
                    break
                }
            }
    }

    private func copy(_ index: Int) {
        UIPasteboard.general.string = controller.fullText(of: index)
        notice = Notice(message: "コピーしました", undo: nil)
    }

    private func clear(_ index: Int) {
        let old = controller.clear(index)
        notice = Notice(message: "\(index + 1)枚目を消しました", undo: .init(index: index, text: old))
    }

    private func undo(_ notice: Notice) {
        guard let undo = notice.undo else { return }
        controller.restore(undo.text, to: undo.index)
        self.notice = nil
    }
}

struct WantedNote: Identifiable {
    let index: Int
    var id: Int { index }
}

struct Notice: Equatable {
    struct Undo: Equatable {
        let index: Int
        let text: String
    }

    let id = UUID()
    let message: String
    let undo: Undo?
    /// 出しておく秒数（元に戻すがないとき）
    var seconds: Double = 1.5
}

/// 画面下に数秒だけ出る、短いお知らせ。
private struct NoticeView: View {
    let notice: Notice
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(notice.message)
            if notice.undo != nil {
                Button("元に戻す", action: onUndo)
                    .fontWeight(.semibold)
            }
        }
        .font(.subheadline)
        .foregroundStyle(Color("Paper"))
        .tint(Color("Paper"))
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Capsule().fill(Color("Ink")))
    }
}

/// しばらく開いていなかった人に「おかえりなさい」を出すかどうか。
///
/// 最後に開いた日から、暦で2日以上たっていたら出す（例：月曜に開いて、次が水曜）。
/// 開いた日は端末の中にだけ置く。初めて開いたとき（記録がないとき）は出さない。
enum Welcome {
    static let key = "lastActiveAt"
    static let message = "おかえりなさい。7枚は、そのままです"

    static func isReturning(last: Date?, now: Date, calendar: Calendar = .current) -> Bool {
        guard let last else { return false }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)
        ).day ?? 0
        return days >= 2
    }

    /// 開いたときに呼ぶ。出すべきなら true を返し、今を最後に開いた日として覚える。
    static func check(defaults: UserDefaults = .standard, now: Date = .now) -> Bool {
        let last = defaults.object(forKey: key) as? Date
        defaults.set(now, forKey: key)
        return isReturning(last: last, now: now)
    }

    /// アプリを離れるときに呼ぶ（開いたまま日をまたいでも、最後に使った日を覚える）
    static func touch(defaults: UserDefaults = .standard, now: Date = .now) {
        defaults.set(now, forKey: key)
    }
}
