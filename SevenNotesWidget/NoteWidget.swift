import AppIntents
import SwiftUI
import WidgetKit

/// ホーム画面とロック画面のウィジェット。今開いている1枚（または選んだ1枚）を出す。
/// 大事な問いほど、急ぎの仕事に押されて開かなくなる。開かなくても目に入るようにする。
@main
struct NanamaiWidgets: WidgetBundle {
    var body: some Widget {
        NoteWidget()
    }
}

struct NoteWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "NoteWidget", intent: ChooseNoteIntent.self, provider: NoteProvider()) {
            entry in
            NoteWidgetView(entry: entry)
        }
        .configurationDisplayName("1枚")
        .description("今開いている1枚か、選んだ1枚を出します。")
        // ロック画面は、タイトルと本文の頭（長方形）と、タイトルだけ（時計の上の1行）
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
        // 余白は標準より詰めて、自分で付ける（NoteWidgetView.margin）
        .contentMarginsDisabled()
    }
}

// MARK: - どの1枚を出すか

enum NoteChoice: String, AppEnum {
    case current, note1, note2, note3, note4, note5, note6, note7

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "1枚"
    static let caseDisplayRepresentations: [NoteChoice: DisplayRepresentation] = [
        .current: "今開いている1枚",
        .note1: "1枚目", .note2: "2枚目", .note3: "3枚目", .note4: "4枚目",
        .note5: "5枚目", .note6: "6枚目", .note7: "7枚目",
    ]

    /// 枚の番号（0〜6）。今開いている1枚なら nil
    var index: Int? {
        switch self {
        case .current: nil
        case .note1: 0
        case .note2: 1
        case .note3: 2
        case .note4: 3
        case .note5: 4
        case .note6: 5
        case .note7: 6
        }
    }
}

struct ChooseNoteIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "出す1枚"
    static let description = IntentDescription("ウィジェットに出す1枚を選びます。")

    @Parameter(title: "1枚", default: .current)
    var note: NoteChoice
}

// MARK: - 中身

struct NoteEntry: TimelineEntry {
    let date: Date
    let index: Int
    let preview: NotePreviewText
    /// アプリをまだ一度も開いていない（写しがない）
    let hasSnapshot: Bool
}

struct NoteProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> NoteEntry {
        NoteEntry(
            date: .now, index: 0,
            preview: NotePreviewText(text: "今週いちばん大事なこと\n毎朝、同じ問いに答える習慣をつくる。"),
            hasSnapshot: true)
    }

    func snapshot(for configuration: ChooseNoteIntent, in context: Context) async -> NoteEntry {
        context.isPreview ? placeholder(in: context) : entry(for: configuration)
    }

    func timeline(for configuration: ChooseNoteIntent, in context: Context) async -> Timeline<NoteEntry> {
        // 描き直しは、アプリが保存したときに頼む（時間では描き直さない）
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    private func entry(for configuration: ChooseNoteIntent) -> NoteEntry {
        guard let url = SharedStore.snapshotURL, let snapshot = NoteSnapshot.read(from: url) else {
            return NoteEntry(
                date: .now, index: configuration.note.index ?? 0,
                preview: NotePreviewText(text: ""), hasSnapshot: false)
        }
        let index = snapshot.index(for: configuration.note.index)
        return NoteEntry(date: .now, index: index, preview: snapshot.preview(of: index), hasSnapshot: true)
    }
}

// MARK: - 見た目

struct NoteWidgetView: View {
    let entry: NoteEntry
    @Environment(\.widgetFamily) private var family

    /// 上下左右の余白（標準の約16より詰める）
    static let margin: CGFloat = 12
    /// 紐の幅と、紐と文字のあいだ
    private static let ribbonWidth: CGFloat = 8
    private static let ribbonGap: CGFloat = 10
    /// タイトルと本文のあいだ。広げると、真ん中に置いたまとまりの中でタイトルが上に寄る
    private static let titleSpacing: CGFloat = 14

    var body: some View {
        switch family {
        case .accessoryRectangular, .accessoryInline:
            LockScreenNoteView(entry: entry, family: family)
        default:
            homeScreen
        }
    }

    private var homeScreen: some View {
        // 文字は上下の真ん中に置く（短いメモでも下が空かないように）
        VStack(alignment: .leading, spacing: Self.titleSpacing) {
            if !entry.hasSnapshot {
                Text("Nanamai を開くと、ここに出ます")
                    .font(.custom("HiraginoSans-W4", size: 13, relativeTo: .footnote))
                    .foregroundStyle(Color("Ink").opacity(0.68))
            } else if entry.preview.isEmpty {
                Text("白紙")
                    .font(.custom("HiraginoSans-W4", size: 14, relativeTo: .subheadline))
                    .foregroundStyle(Color("Ink").opacity(0.68))
            } else {
                if !entry.preview.title.isEmpty {
                    Text(entry.preview.title)
                        .font(.custom("HiraginoSans-W6", size: 15, relativeTo: .headline))
                        .lineLimit(2)
                }
                if !entry.preview.body.isEmpty {
                    Text(entry.preview.body)
                        .font(.custom("HiraginoSans-W4", size: 13, relativeTo: .footnote))
                        .lineSpacing(3)
                        .foregroundStyle(Color("Ink").opacity(0.75))
                        .lineLimit(family == .systemSmall ? 4 : 5)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.leading, Self.margin + Self.ribbonWidth + Self.ribbonGap)
        .padding([.trailing, .vertical], Self.margin)
        .overlay(alignment: .topLeading) {
            // その枚の色のしおり紐を1本、上の縁から垂らす
            RibbonMark()
                .fill(Color(NoteColors.ribbon(entry.index)))
                .frame(width: Self.ribbonWidth, height: family == .systemSmall ? 26 : 30)
                .padding(.leading, Self.margin)
        }
        .foregroundStyle(Color("Ink"))
        .containerBackground(for: .widget) {
            // 紐の色を、背景にうっすら敷く（アプリの書く面と同じ色）
            Color(NoteColors.screen(entry.index))
        }
        .widgetURL(NoteLink.url(for: entry.index))
    }
}

/// しおり紐1本の形（アプリの RibbonShape と同じ、端を山形に切り欠く）
struct RibbonMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let notch = rect.width * 0.55
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - notch))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// ロック画面のウィジェット。ロック画面は壁紙に合わせた1色で描かれるので、紐の色は使わず、
/// 字の太さだけでタイトルと本文を分ける。
struct LockScreenNoteView: View {
    let entry: NoteEntry
    let family: WidgetFamily

    /// 中身がないときの一言
    private var placeholder: String? {
        if !entry.hasSnapshot { return "Nanamai を開くと、ここに出ます" }
        if entry.preview.isEmpty { return "白紙" }
        return nil
    }

    var body: some View {
        Group {
            if family == .accessoryInline {
                // 時計の上の1行：タイトル（なければ本文の頭）だけ
                Label(inlineText, systemImage: "bookmark.fill")
            } else {
                rectangular
            }
        }
        .containerBackground(for: .widget) { Color.clear }
        .widgetURL(NoteLink.url(for: entry.index))
    }

    private var inlineText: String {
        if let placeholder { return placeholder }
        let title = entry.preview.title
        return title.isEmpty ? String(entry.preview.body.prefix { $0 != "\n" }) : title
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let placeholder {
                Text(placeholder)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            } else {
                if !entry.preview.title.isEmpty {
                    Text(entry.preview.title)
                        .font(.custom("HiraginoSans-W6", size: 15, relativeTo: .headline))
                        .lineLimit(1)
                        // 長いタイトルは、切るより少し縮めて1行に収める
                        .minimumScaleFactor(0.8)
                        .widgetAccentable()
                }
                if !entry.preview.body.isEmpty {
                    Text(entry.preview.body)
                        .font(.custom("HiraginoSans-W4", size: 13, relativeTo: .footnote))
                        .lineLimit(entry.preview.title.isEmpty ? 3 : 2)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
