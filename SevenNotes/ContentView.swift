import SwiftUI
import UIKit

/// 画面はこれ1枚だけ。上の綴じ目から7本のしおり紐が垂れ、その下が本文。
/// 書く面は、開いている枚の紐の色でうっすら染める。
struct ContentView: View {
    let store: NoteStore
    let controller: EditorController
    let sync: CloudSync?

    @Environment(\.scenePhase) private var scenePhase
    @State private var wasInBackground = false
    @State private var notice: Notice?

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
                    onSelect: { controller.select($0) },
                    onCopy: copy,
                    onClear: clear)
            }
            // 時計の並ぶ帯は紙の色のまま、綴じ目から下を開いている枚の色にする（Web 版と同じ）
            .background(Color(NoteColors.screen(store.selected)), ignoresSafeAreaEdges: [.horizontal, .bottom])
            .background(Color("Paper"), ignoresSafeAreaEdges: .all)
            .animation(.easeOut(duration: 0.2), value: notice)
            .sensoryFeedback(.selection, trigger: store.selected)
            .task(id: notice) {
                guard let notice else { return }
                try? await Task.sleep(for: notice.undo == nil ? .seconds(1.5) : .seconds(5))
                if self.notice == notice { self.notice = nil }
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

struct Notice: Equatable {
    struct Undo: Equatable {
        let index: Int
        let text: String
    }

    let id = UUID()
    let message: String
    let undo: Undo?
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
