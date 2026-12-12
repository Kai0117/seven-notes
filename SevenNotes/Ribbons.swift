import SwiftUI

/// 画面の上から垂れる、7本のしおり紐。綴じ目の線は引かない。
///
/// 紐は枚ごとに色が決まっていて、開いている枚の紐だけ長く濃い。ほかの紐は短く一段薄い。空の枚の紐はさらに薄い。
/// 買う前の4〜7枚目は、薄い紐の下に小さな鍵を出す。押すと購入画面が出る。
/// 名前も番号も付けない。左から何番目かという位置と色で、どこに何があるかを覚える。
struct Ribbons: View {
    let texts: [String]
    let selected: Int
    let isOpen: (Int) -> Bool
    let onSelect: (Int) -> Void
    let onLocked: (Int) -> Void
    let onCopy: (Int) -> Void
    let onClear: (Int) -> Void
    /// 7枚の1行目をまとめた画像でシェアする
    let onShareImage: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppearanceSetting.key) private var appearance = AppearanceSetting.system

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<NoteStore.noteCount, id: \.self) { index in
                page(index)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 22)
        .padding(.top, 2)
        .animation(.easeOut(duration: 0.2), value: selected)
        .animation(.easeOut(duration: 0.2), value: texts.map(\.isEmpty))
    }

    private func page(_ index: Int) -> some View {
        let text = texts[index]
        let isSelected = index == selected
        let isLocked = !isOpen(index)
        return Button {
            if isLocked { onLocked(index) } else { onSelect(index) }
        } label: {
            // 紐は細いが、押せる範囲は紐のまわりまで広くとる
            VStack(spacing: 3) {
                RibbonShape()
                    .fill(Color(NoteColors.ribbon(index)))
                    .opacity(isLocked ? 0.3 : opacity(isSelected: isSelected, isEmpty: text.isEmpty))
                    .frame(width: 11, height: isSelected ? 48 : 28)
                if isLocked {
                    Image(systemName: "lock")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Color("Ink").opacity(NoteColors.glyphOpacity))
                }
            }
            .frame(width: 44, height: 54, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(index + 1)枚目")
        .accessibilityValue(isLocked ? "購入すると使えます" : text.isEmpty ? "白紙" : String(text.prefix(40)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("page-\(index + 1)")
        .contextMenu {
            Button("全文をコピー", systemImage: "doc.on.doc") { onCopy(index) }
                .disabled(text.isEmpty)
            // ほかのアプリへ送る（メモ・メール・メッセージなど）
            // 中身はいま持っている本文をそのまま渡す。メニューの中身は紐を描き直すたび
            // （1文字打つたび）に作られるので、ここで変換を確定させると日本語が打てなくなる
            ShareLink(item: text) {
                Label("共有", systemImage: "square.and.arrow.up")
            }
            .disabled(text.isEmpty)
            Button("中身を消す", systemImage: "eraser", role: .destructive) { onClear(index) }
                .disabled(text.isEmpty)
            Divider()
            Button("7枚を画像でシェア", systemImage: "photo.on.rectangle") { onShareImage() }
            // 画面の明るさ（ライト・ダーク）をアプリの中で選ぶ
            Menu {
                Picker("画面の明るさ", selection: $appearance) {
                    ForEach(AppearanceSetting.allCases) { setting in
                        Text(setting.title).tag(setting)
                    }
                }
            } label: {
                Label("画面の明るさ", systemImage: "circle.lefthalf.filled")
            }
        } preview: {
            NotePreview(text: text)
        }
    }

    private func opacity(isSelected: Bool, isEmpty: Bool) -> Double {
        if isSelected { return 1 }
        // 開いていない枚は一段薄くして、開いている1本が目立つようにする
        // 暗い紙の上では、空の枚の紐が沈みすぎないように少しだけ濃く
        if isEmpty { return colorScheme == .dark ? 0.4 : 0.28 }
        return 0.55
    }
}

/// しおり紐1本の形。端を山形に切り欠く。
nonisolated struct RibbonShape: Shape {
    var notch: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - notch))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// 長押ししたときに浮かぶ、そのメモの中身の下見。消す前に何が入っているか確かめられる。
/// 1行目（タイトル）は本文より大きく太く出す。
struct NotePreview: View {
    let text: String

    var body: some View {
        Text(content)
            .lineSpacing(EditorController.lineSpacing)
            .foregroundStyle(text.isEmpty ? Color("Ink").opacity(NoteColors.secondaryOpacity) : Color("Ink"))
            .frame(width: 300, alignment: .topLeading)
            .padding(20)
            .frame(maxHeight: 380, alignment: .top)
            .background(Color("Paper"))
    }
}

extension NotePreview {
    private var content: AttributedString {
        guard !text.isEmpty else {
            var empty = AttributedString("白紙")
            empty.font = Font(EditorController.font)
            return empty
        }
        let (title, body) = NoteText.split(String(text.prefix(800)))
        var result = AttributedString(title)
        result.font = Font(EditorController.titleFont)
        if !body.isEmpty {
            var rest = AttributedString("\n" + body)
            rest.font = Font(EditorController.font)
            result += rest
        }
        return result
    }
}
