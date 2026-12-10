import SwiftUI
import UIKit

/// 「7枚を画像でシェア」。人の7枚が見えることを、サーバーなしで実現する。
///
/// - 画像に入れるのは各枚の1行目（タイトル）だけ。本文は入れない（うっかり中身を公開しないため）。
/// - 載せる枚は選べる（初期値は、載せられる枚すべて）。
/// - 縦長（9:16、1080×1920）。X やインスタのストーリーで見やすい比率。
enum ShareCard {
    struct Entry: Equatable {
        let index: Int
        let title: String
    }

    /// 画像の下に小さく入れる一文
    static let footer = "Nanamai — AIで広げて、7枚で固める"
    /// 画像の大きさ（ポイント）。3倍で書き出して 1080×1920 にする
    static let size = CGSize(width: 360, height: 640)
    static let scale: CGFloat = 3

    /// 載せられる枚：1行目に字があって、開ける（買う前でない）枚
    static func shareable(texts: [String], isOpen: (Int) -> Bool) -> [Int] {
        texts.indices.filter { isOpen($0) && !title(of: texts[$0]).isEmpty }
    }

    /// 画像に並べる行。選んだ枚のうち載せられるものを、左からの順で。
    static func entries(texts: [String], chosen: Set<Int>, isOpen: (Int) -> Bool) -> [Entry] {
        shareable(texts: texts, isOpen: isOpen)
            .filter { chosen.contains($0) }
            .map { Entry(index: $0, title: title(of: texts[$0])) }
    }

    /// 1行目だけ（前後の空白は除く）
    static func title(of text: String) -> String {
        NoteFormat.plain(NoteText.split(text).title).trimmingCharacters(in: .whitespaces)
    }

    /// 画像を作る
    static func render(_ entries: [Entry]) -> UIImage? {
        let renderer = ImageRenderer(content: ShareCardView(entries: entries))
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
}

/// 画像そのもの。いつも明るい紙で描く（見る人の端末の設定に左右されないように）。
struct ShareCardView: View {
    let entries: [ShareCard.Entry]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 40)
            VStack(alignment: .leading, spacing: 22) {
                ForEach(entries, id: \.index) { entry in
                    HStack(alignment: .top, spacing: 16) {
                        RibbonShape(notch: 4)
                            .fill(Color(NoteColors.ribbon(entry.index)))
                            .frame(width: 8, height: 26)
                        Text(entry.title)
                            .font(.custom("HiraginoSans-W6", size: 17))
                            .lineLimit(2)
                            .lineSpacing(4)
                            .foregroundStyle(Color("Ink"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            Spacer(minLength: 40)
            Text(ShareCard.footer)
                // HIG の最小 11pt、4.5:1 以上（NoteColors.secondaryOpacity と同じ濃さ）
                .font(.custom("HiraginoSans-W4", size: 11))
                .foregroundStyle(Color("Ink").opacity(0.68))
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 36)
        .padding(.vertical, 40)
        .frame(width: ShareCard.size.width, height: ShareCard.size.height)
        .background(Color("Paper"))
        .environment(\.colorScheme, .light)
    }
}

/// 載せる枚を選んで、共有シートを開く画面
struct ShareImageSheet: View {
    let texts: [String]
    let isOpen: (Int) -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var chosen: Set<Int>

    init(texts: [String], isOpen: @escaping (Int) -> Bool) {
        self.texts = texts
        self.isOpen = isOpen
        _chosen = State(initialValue: Set(ShareCard.shareable(texts: texts, isOpen: isOpen)))
    }

    private var entries: [ShareCard.Entry] {
        ShareCard.entries(texts: texts, chosen: chosen, isOpen: isOpen)
    }

    var body: some View {
        let shareable = ShareCard.shareable(texts: texts, isOpen: isOpen)
        let image = entries.isEmpty ? nil : ShareCard.render(entries)
        NavigationStack {
            List {
                Section {
                    preview(image)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(shareable, id: \.self) { index in
                        row(index)
                    }
                } header: {
                    Text("載せる枚")
                } footer: {
                    Text("画像に入るのは1行目だけです。本文は入りません。")
                }
            }
            .navigationTitle("7枚を画像でシェア")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let image {
                        let picture = Image(uiImage: image)
                        ShareLink(item: picture, preview: SharePreview("Nanamai の7枚", image: picture)) {
                            Text("シェア")
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func preview(_ image: UIImage?) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
        } else {
            Text("載せる枚を1枚以上選んでください")
                .foregroundStyle(.secondary)
                .frame(height: 320)
        }
    }

    private func row(_ index: Int) -> some View {
        let isChosen = chosen.contains(index)
        return Button {
            if isChosen { chosen.remove(index) } else { chosen.insert(index) }
        } label: {
            HStack(spacing: 12) {
                RibbonShape(notch: 3)
                    .fill(Color(NoteColors.ribbon(index)))
                    .frame(width: 6, height: 18)
                Text(ShareCard.title(of: texts[index]))
                    .lineLimit(1)
                    .foregroundStyle(Color.primary)
                Spacer()
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isChosen ? Color.accentColor : Color.secondary)
            }
        }
        .accessibilityLabel("\(index + 1)枚目 \(ShareCard.title(of: texts[index]))")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
