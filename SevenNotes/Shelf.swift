import SwiftUI

/// 画面の下に並ぶ7枚の小さな紙。
///
/// 名前も色も番号も付けない。左から何番目かという位置と、
/// 紙に描かれた中身のかたちだけで、どこに何があるかを覚えられるようにする。
struct Shelf: View {
    let texts: [String]
    let selected: Int
    let onSelect: (Int) -> Void
    let onCopy: (Int) -> Void
    let onClear: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<NoteStore.noteCount, id: \.self) { index in
                page(index)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .animation(.spring(duration: 0.25, bounce: 0.2), value: selected)
    }

    private func page(_ index: Int) -> some View {
        let text = texts[index]
        return Button {
            onSelect(index)
        } label: {
            PageThumbnail(rows: Silhouette.rows(of: text), isSelected: index == selected)
                .frame(maxWidth: .infinity, minHeight: 58)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(index + 1)枚目")
        .accessibilityValue(text.isEmpty ? "白紙" : String(text.prefix(40)))
        .accessibilityAddTraits(index == selected ? .isSelected : [])
        .accessibilityIdentifier("page-\(index + 1)")
        .contextMenu {
            Button("全文をコピー", systemImage: "doc.on.doc") { onCopy(index) }
                .disabled(text.isEmpty)
            Button("中身を消す", systemImage: "eraser", role: .destructive) { onClear(index) }
                .disabled(text.isEmpty)
        } preview: {
            NotePreview(text: text)
        }
    }
}

/// 小さな紙1枚。中身の各行の長さを細い線で描く。
struct PageThumbnail: View {
    let rows: [Double?]
    let isSelected: Bool

    static let size = CGSize(width: 36, height: 46)
    private let corner: CGFloat = 5

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        Canvas { context, size in
            let inset: CGFloat = 5
            let lineHeight: CGFloat = 1.6
            let gap: CGFloat = 2.6
            let maxWidth = size.width - inset * 2
            for (i, row) in rows.enumerated() {
                guard let row else { continue }
                let rect = CGRect(
                    x: inset,
                    y: inset + CGFloat(i) * (lineHeight + gap),
                    width: max(4, maxWidth * row),
                    height: lineHeight)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: lineHeight / 2),
                    with: .color(isSelected ? Color("Ink") : Color("Ink").opacity(0.45)))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(shape.fill(Color("Sheet")))
        .overlay(
            shape.strokeBorder(
                isSelected ? Color("Ink") : Color("Ink").opacity(0.18),
                lineWidth: isSelected ? 1.5 : 0.75)
        )
        .offset(y: isSelected ? -5 : 0)
    }
}

/// 長押ししたときに浮かぶ、そのメモの中身の下見。消す前に何が入っているか確かめられる。
/// 1行目（タイトル）は本文より大きく太く出す。
struct NotePreview: View {
    let text: String

    var body: some View {
        Text(content)
            .lineSpacing(EditorController.lineSpacing)
            .foregroundStyle(text.isEmpty ? Color("Ink").opacity(0.4) : Color("Ink"))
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
