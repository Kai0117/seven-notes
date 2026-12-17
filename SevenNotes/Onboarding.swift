import SwiftUI
import UIKit

/// 初めて開いたときだけ出す、問い1つと短いガイド（6枚）と、最初の1枚の型選び。
///
/// - 問いは投げかけるだけで、答えは求めない（はい・いいえのボタンは置かない）。「次へ」でガイドへ進む。
/// - ガイドは「書いても埋もれて見返さない → だから7枚だけ → 大事な1枚はホーム画面に → しおり紐 → ダークモード → はじめは3枚から」。
/// - 最後に「最初の1枚」の型を選ぶ（または白紙ではじめる）と終わる。終えたかどうかだけを端末に覚える（`seenKey`）。
///   選んだ型は、書く画面を作る前に1枚目に入れる（`EditorController.begin(with:)`）。
/// - 書く画面（本文の欄）とは別の画面なので、日本語の変換まわりには関わらない。
///   終えると書く画面に替わり、そこで初めてカーソルが立つ。
struct Onboarding: View {
    /// ガイドを終えたかどうか（UserDefaults のキー）
    static let seenKey = "hasSeenGuide"

    /// ガイドの各枚に出す絵
    enum Page: Equatable {
        /// 「これはいいな！」と書いたメモが、あとから書いたメモに埋もれていく
        case pile
        /// たまったメモが紐に吸いこまれ、3枚のメモだけが残る
        case measures
        /// 大事な1枚を、ウィジェットでホーム画面にピン留めする
        case pin
        /// しおり紐と、1行目がタイトルになる紙
        case ribbons
        /// ライトとダークの2つの画面（キーボードの上の ◐ で切り替える）
        case appearance
        /// 4〜7枚目は鍵つき
        case locked
    }

    static let pages: [Page] = [.pile, .measures, .pin, .ribbons, .appearance, .locked]
    static var pageCount: Int { pages.count }

    /// もうメモを書いている人（前の版から上げた人など）には出さない
    static func shouldShow(hasSeen: Bool, texts: [String]) -> Bool {
        !hasSeen && texts.allSatisfy(\.isEmpty)
    }

    /// 終えたときに呼ぶ。選んだ型を渡す（白紙ではじめるときは nil）
    let onFinish: (FirstNoteTemplate?) -> Void

    /// いまの段：問い → ガイド → 最初の1枚
    private enum Step { case question, guide, firstNote }
    @State private var step = Step.question
    @State private var page = 0

    var body: some View {
        ZStack {
            switch step {
            case .question:
                question
                    .transition(.opacity)
            case .guide:
                guide
                    .transition(.opacity)
            case .firstNote:
                firstNote
                    .transition(.opacity)
            }
        }
        .foregroundStyle(Color("Ink"))
        .background(Color("Paper").ignoresSafeArea())
        .animation(.easeOut(duration: 0.3), value: step)
    }

    // MARK: 問い

    private var question: some View {
        VStack(alignment: .leading, spacing: 0) {
            GuideRibbons(kind: .all)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            // 文字を大きくしていて入りきらないときだけ、縦に送れるようにする
            ViewThatFits(in: .vertical) {
                questionText
                    .frame(maxHeight: .infinity)
                ScrollView {
                    questionText
                        .padding(.vertical, 24)
                }
                .scrollIndicators(.hidden)
            }
            // ガイドの「次へ」と同じ場所・同じ見た目にして、押す場所が動かないようにする
            HStack {
                Spacer()
                nextButton("次へ") { step = .guide }
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 20)
    }

    private var questionText: some View {
        Text(Copy.question)
            .font(Font(Self.questionFont))
            .lineSpacing(6)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: ガイド

    private var guide: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(0..<Self.pageCount, id: \.self) { index in
                    GuidePage(index: index, isCurrent: index == page)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack {
                // いま何枚目か（枚数ぶんの点）
                HStack(spacing: 7) {
                    ForEach(0..<Self.pageCount, id: \.self) { index in
                        Capsule()
                            .fill(Color("Ink").opacity(index == page ? 0.8 : 0.18))
                            .frame(width: index == page ? 18 : 7, height: 7)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: page)
                .accessibilityElement()
                .accessibilityLabel("\(page + 1) / \(Self.pageCount)")
                Spacer()
                nextButton("次へ") {
                    if page < Self.pageCount - 1 {
                        withAnimation { page += 1 }
                    } else {
                        step = .firstNote
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 20)
        }
    }

    // MARK: 最初の1枚

    /// 型を選ぶと1枚目に入り、書く画面が開く。白紙ではじめることもできる
    private var firstNote: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Copy.firstNoteTitle)
                        .font(Font(EditorController.titleFont))
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 14)
                    Text(Copy.firstNoteBody)
                        .font(.body)
                        .lineSpacing(7)
                        .foregroundStyle(Color("Ink").opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 24)
                    VStack(spacing: 12) {
                        ForEach(Array(FirstNoteTemplate.all.enumerated()), id: \.element.id) { index, template in
                            Button {
                                onFinish(template)
                            } label: {
                                SampleCard(
                                    index: index, title: template.name, text: template.body,
                                    note: template.kind, showsChevron: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(template.name)の型で書きはじめる")
                            .accessibilityHint(template.kind)
                            .accessibilityIdentifier("template-\(template.id)")
                        }
                    }
                }
                .padding(.top, 28)
                .padding(.bottom, 20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.hidden)
            HStack {
                Button {
                    onFinish(nil)
                } label: {
                    Text(Copy.blankButton)
                        .font(.body)
                        .foregroundStyle(Color("Ink").opacity(NoteColors.secondaryOpacity))
                        .underline()
                        .frame(minHeight: 50)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("blank")
                Spacer()
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 20)
    }

    private func nextButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(Color("Paper"))
                .padding(.horizontal, 26)
                .frame(minHeight: 50)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color("Ink")))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("next")
    }

    // MARK: 字

    /// 問いの字：タイトルより一回り大きい太字（和文はヒラギノ角ゴ W6）
    static let questionFont: UIFont = {
        let cascade = UIFontDescriptor(fontAttributes: [.name: "HiraginoSans-W6"])
        let descriptor = UIFont.systemFont(ofSize: 28, weight: .bold).fontDescriptor
            .addingAttributes([.cascadeList: [cascade]])
        return UIFontMetrics(forTextStyle: .title1).scaledFont(for: UIFont(descriptor: descriptor, size: 28))
    }()
}

/// 画面の言葉。差し替えやすいよう、ここに集めておく。
enum Copy {
    static let question = "1週間前に書いたメモを\n覚えていますか？"

    /// 「だから、7枚だけ」の枚に添える一言
    static let lead = "これは、超忘れっぽい人のためのメモです。"
    /// 一言を添える枚
    static let leadPage = 1

    static let titles = [
        "書いても、埋もれて、\n見返さない。",
        "だから、書けるのは\nたった7枚だけ。",
        "大事な1枚は、\nホーム画面に。",
        "しおり紐で、切り替える。",
        "夜は、ダークモードで。",
        "はじめは、3枚から。",
    ]

    static let bodies = [
        "「これはいいな」と思って書いたメモも、次の日、その次の日と書くうちに、下のほうへ。探さないと、もう出てきません。",
        "8枚目は作れません。7枚だけなら埋もれないので、何を書いたか覚えていられます。新しく書きたくなったら、今の7枚を見直すときです。",
        "ウィジェットにしておけば、開かなくても毎日目に入ります。ふと見て、思い出せます。",
        "紐を押すと、その1枚が開きます。長押しで、コピー・共有・消す。1行目は、大きな字のタイトルになります。",
        "キーボードの上の ◐ で、ライトとダークを切り替えられます。ダークは、黒い地に白い字。iPhone の設定に合わせることもできます。",
        "少ない枚数で、何を残すかを選ぶところから。足りなくなったら、一度の購入で4〜7枚目も開きます。メモは iCloud に残るので、機種を変えてもそのままです。",
    ]

    /// 「だから、7枚だけ」の絵に出す3枚。右上に、どんなメモかを添える
    static let samples: [(title: String, body: String, kind: String)] = [
        ("採用ページで大事なこと", "1. 1日の仕事の流れが想像できる\n2. 大変なことも先に書く\n3. 現場の言葉で書く", "よく考えること"),
        ("マネージャーが企画書を見る基準", "・1行目に結論\n・数字に出どころ\n・来週なにをするか", "大事な基準"),
        ("副業を始めるかどうか", "一見、収入の話だが、実際には夜を手放す話。\n結論：3か月は残業を減らすのが先。", "考えの整理"),
    ]

    /// 最初の1枚を選ぶ画面
    static let firstNoteTitle = "最初の1枚を、書いてみる。"
    // 「〇〇」の間で改行しないよう、間に改行しない印（U+2060）を入れる
    static let firstNoteBody = "型を選ぶと、1枚目に入ります。「〇\u{2060}〇」から書きはじめて、あとは自由に書きかえられます。"
    static let blankButton = "白紙ではじめる"

    /// はじめに書いた、埋もれていくメモ
    static let buriedMemo = "これはいいな！"
    /// あとから積もるメモのラベル
    static let pileLabels = ["会議のメモ", "買い物リスト", "読みたい本", "行きたい店", "あとで調べる", "やること", "アイデア", "聞いた話", "週末の予定", "レシピ"]
    static let pileCount = "+128枚"
}

/// ガイドの1枚：上に絵、下に見出しと短い文。
private struct GuidePage: View {
    let index: Int
    /// いま見えている枚か（絵の動きを、見えたときに始めるため）
    let isCurrent: Bool

    var body: some View {
        // 入りきる形のうち、最初のものを使う
        ViewThatFits(in: .vertical) {
            layout(compact: false)
            // 画面が低い端末（iPhone SE など）：絵を小さい形にし、余白も詰める
            layout(compact: true)
            // 文字を大きくしていて、それでも入りきらない：絵を外して文だけを縦に送れるようにする
            ScrollView {
                text
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 24)
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 28)
    }

    private func layout(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            illustration(compact: compact)
                .frame(
                    maxWidth: .infinity, minHeight: minIllustrationHeight(compact: compact), maxHeight: .infinity,
                    alignment: .top
                )
                .clipped()
            text
                .padding(.top, compact ? 14 : 20)
            Spacer()
                .frame(height: compact ? 24 : 40)
        }
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 0) {
            if index == Copy.leadPage {
                Text(Copy.lead)
                    .font(.subheadline)
                    .foregroundStyle(Color("Ink").opacity(NoteColors.secondaryOpacity))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
            }
            Text(Copy.titles[index])
                .font(Font(EditorController.titleFont))
                .padding(.bottom, 14)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(Copy.bodies[index])
                .font(.body)
                .lineSpacing(7)
                .foregroundStyle(Color("Ink").opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// 絵が欠けずに見える高さ。これが取れないときは、次の形（小さい絵 → 絵なし）にする
    private func minIllustrationHeight(compact: Bool) -> CGFloat {
        switch Onboarding.pages[index] {
        case .pile: 220
        // 3枚のメモは字の大きさが決まっているので、高さもほぼ決まっている（小さい形は紐の列のぶん低い）
        case .measures: compact ? 320 : 370
        case .pin: 260
        case .ribbons: 180
        case .appearance: 250
        case .locked: 50
        }
    }

    @ViewBuilder private func illustration(compact: Bool) -> some View {
        switch Onboarding.pages[index] {
        case .pile:
            MemoPile(isActive: isCurrent)
                .padding(.horizontal, -28)  // 画面の端まで広げる
        case .measures:
            VStack(spacing: 0) {
                // 小さい形では紐の列を外す（3枚のメモにも紐の印がある）
                if !compact {
                    GuideRibbons(kind: .all)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 2)
                        .padding(.bottom, 14)
                }
                SampleNotes(isActive: isCurrent)
                    .padding(.top, compact ? 8 : 0)
            }
        case .pin:
            PinnedWidget(isActive: isCurrent)
                .padding(.top, 40)
        case .ribbons:
            VStack(spacing: 0) {
                GuideRibbons(kind: .selected(2))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 2)
                MiniNote()
                    .padding(.top, 60)
            }
        case .appearance:
            AppearanceDemo()
                .padding(.top, 30)
        case .locked:
            GuideRibbons(kind: .locked)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
        }
    }
}

/// アプリの上に垂れているのと同じ7本の紐（絵として出すだけで、押せない）。
struct GuideRibbons: View {
    enum Kind: Equatable {
        /// 7本とも同じ長さ
        case all
        /// 1本だけ長い（開いている枚）
        case selected(Int)
        /// 4〜7枚目が薄く、鍵つき（買う前）
        case locked
    }

    let kind: Kind

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<NoteStore.noteCount, id: \.self) { index in
                let locked = kind == .locked && index >= Purchases.freeCount
                VStack(spacing: 3) {
                    RibbonShape()
                        .fill(Color(NoteColors.band(index)))
                        .opacity(opacity(index, locked: locked))
                        .frame(width: 11, height: height(index))
                    if locked {
                        Image(systemName: "lock")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundStyle(Color("Ink").opacity(NoteColors.glyphOpacity))
                    }
                }
                .frame(width: 44, height: 47, alignment: .top)
            }
        }
        .accessibilityHidden(true)
    }

    private func height(_ index: Int) -> CGFloat {
        if case .selected(let open) = kind { return index == open ? 41 : 30 }
        return 30
    }

    private func opacity(_ index: Int, locked: Bool) -> Double {
        if locked { return 0.3 }
        if case .selected(let open) = kind { return index == open ? 1 : 0.8 }
        return 1
    }
}

/// 「1行目がタイトル」を見せる小さな紙の絵。
private struct MiniNote: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Capsule().frame(width: 120, height: 9)
                .opacity(0.8)
                .padding(.bottom, 5)
            Capsule().frame(width: 190, height: 4).opacity(0.3)
            Capsule().frame(width: 150, height: 4).opacity(0.3)
            Capsule().frame(width: 170, height: 4).opacity(0.3)
        }
        .foregroundStyle(Color("Ink"))
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(NoteColors.card(2))))
        .overlay(alignment: .topLeading) {
            // 開いている枚の色のカーソル
            Capsule().fill(Color(NoteColors.band(2)))
                .frame(width: 2.5, height: 20)
                .offset(x: 146, y: 16)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - ガイドの絵（動きつき）

/// メモを散らす位置。毎回同じ並びになるよう、決まった数列から作る
private struct Scatter {
    let x: CGFloat  // 0〜1（幅に対する割合）
    let y: CGFloat  // 0〜1（高さに対する割合）
    let angle: Double
    let lines: Int

    static func make(count: Int, seed: UInt64 = 7) -> [Scatter] {
        var s = seed
        func next() -> Double {
            s = s &* 6364136223846793005 &+ 1442695040888963407
            return Double(s >> 33) / Double(1 << 31)
        }
        return (0..<count).map { _ in
            Scatter(x: next(), y: next(), angle: next() * 20 - 10, lines: 2 + Int(next() * 3))
        }
    }
}

/// 書きためたメモの1枚（文字は線で表す）
private struct MemoSlip: View {
    let label: String
    let lines: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color("Ink").opacity(0.4))
                .padding(.bottom, 1)
            ForEach(0..<lines, id: \.self) { line in
                Capsule()
                    .fill(Color("Ink").opacity(0.12))
                    .frame(height: 5)
                    .frame(maxWidth: line == lines - 1 ? 80 : .infinity, alignment: .leading)
            }
        }
        .padding(12)
        .frame(width: 150, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color(uiColor: .secondarySystemGroupedBackground))  // 明るいときは白、暗いときは紙より少し明るい灰
            .shadow(color: .black.opacity(0.1), radius: 4, y: 2))
    }
}

/// 埋もれていく、はじめの1枚。見失わないよう、紐の赤で塗る
private struct BuriedMemo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(Copy.buriedMemo)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(.white)
            Capsule().fill(.white.opacity(0.45)).frame(width: 150, height: 5)
            Capsule().fill(.white.opacity(0.45)).frame(width: 110, height: 5)
        }
        .padding(18)
        .frame(width: 210, height: 130, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(NoteColors.ribbon(0)))
                .shadow(color: .black.opacity(0.15), radius: 6, y: 3))
        .rotationEffect(.degrees(-3))
    }
}

/// 1枚目：はじめに書いた1枚が、あとから書いたメモに次々と埋もれていく
private struct MemoPile: View {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    /// 「これはいいな！」の字の真上に来る1枚（16番目）だけは外し、半分埋もれて見えるようにする
    private static let slips = Scatter.make(count: 26).enumerated().filter { $0.offset != 16 }.map(\.element)

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                BuriedMemo()
                    .position(x: geo.size.width * 0.5, y: geo.size.height * 0.475)
                    .opacity(shown ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: shown)
                ForEach(Self.slips.indices, id: \.self) { i in
                    let b = Self.slips[i]
                    MemoSlip(label: Copy.pileLabels[i % Copy.pileLabels.count], lines: b.lines)
                        .rotationEffect(.degrees(b.angle))
                        .position(x: -20 + b.x * (geo.size.width + 40), y: 40 + b.y * (geo.size.height - 40))
                        .opacity(shown ? 1 : 0)
                        .scaleEffect(shown ? 1 : 0.7)
                        .animation(reduceMotion ? nil : .spring(duration: 0.45).delay(0.8 + Double(i) * 0.07), value: shown)
                }
                Text(Copy.pileCount)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color("Paper"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color("Ink")))
                    .position(x: geo.size.width - 72, y: 16)  // 右の余白で切れない位置
                    .opacity(shown ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.3).delay(2.6), value: shown)
            }
        }
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.75), .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
        .clipped()
        .accessibilityHidden(true)
        .onAppear { shown = isActive || reduceMotion }
        .onChange(of: isActive) { _, active in shown = active || reduceMotion }
    }
}

/// 2枚目：たまっていたメモが紐に吸いこまれ、3枚のメモだけが残る
private struct SampleNotes: View {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 0：メモが散らばっている　1：吸いこまれてメモが出た
    @State private var settled = false
    private static let ghosts = Scatter.make(count: 9, seed: 11)

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 12) {
                ForEach(Copy.samples.indices, id: \.self) { i in
                    SampleCard(index: i)
                        .opacity(settled ? 1 : 0)
                        .offset(y: settled ? 0 : 24)
                        .animation(reduceMotion ? nil : .spring(duration: 0.5).delay(0.45 + Double(i) * 0.1), value: settled)
                }
            }
            // 吸いこまれていくメモ（動きを減らす設定のときは出さない）
            if !reduceMotion {
                GeometryReader { geo in
                    ForEach(Self.ghosts.indices, id: \.self) { i in
                        let g = Self.ghosts[i]
                        MemoSlip(label: Copy.pileLabels[i % Copy.pileLabels.count], lines: g.lines)
                            .rotationEffect(.degrees(g.angle))
                            .scaleEffect(settled ? 0.05 : 0.8)
                            .position(
                                x: settled ? geo.size.width / 2 : g.x * geo.size.width,
                                y: settled ? -30 : 40 + g.y * 260)
                            .opacity(settled ? 0 : 1)
                            .animation(.easeIn(duration: 0.45).delay(Double(i) * 0.02), value: settled)
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .accessibilityHidden(true)
        .onAppear { settled = isActive || reduceMotion }
        .onChange(of: isActive) { _, active in settled = active || reduceMotion }
    }
}

/// 3枚のメモの1枚。色は、その枚の紐の色
private struct SampleCard: View {
    /// 何枚目の色で塗るか
    let index: Int
    let title: String
    let text: String
    /// 右上に小さく添える、どんなメモか
    let note: String
    /// 押せる札として、右に「>」を出す
    var showsChevron = false

    init(index: Int, title: String, text: String, note: String, showsChevron: Bool = false) {
        self.index = index
        self.title = title
        self.text = text
        self.note = note
        self.showsChevron = showsChevron
    }

    /// 「だから、7枚だけ」の絵に出す見本
    init(index: Int) {
        let sample = Copy.samples[index]
        self.init(index: index, title: sample.title, text: sample.body, note: sample.kind)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                Spacer(minLength: 8)
                Text(note)
                    .font(.system(size: 10))
                    .foregroundStyle(Color("Ink").opacity(0.5))
            }
            Text(text)
                .font(.system(size: 12.5))
                .lineSpacing(3)
                .foregroundStyle(Color("Ink").opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 14)
        .padding(.leading, 30)
        .padding(.trailing, showsChevron ? 36 : 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(NoteColors.card(index))))
        .overlay(alignment: .trailing) {
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color("Ink").opacity(0.35))
                    .padding(.trailing, 14)
            }
        }
        .overlay(alignment: .topLeading) {
            RibbonShape()
                .fill(Color(NoteColors.band(index)))
                .frame(width: 8, height: 24)
                .padding(.leading, 12)
        }
    }
}

/// 3枚目：大事な1枚を、ウィジェットでホーム画面にピン留めする
private struct PinnedWidget: View {
    let isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pinned = false
    /// ピン留めする枚（「採用ページで大事なこと」）
    private let note = 0

    var body: some View {
        let sample = Copy.samples[note]
        VStack(spacing: 0) {
            // ウィジェット（中サイズ）
            VStack(alignment: .leading, spacing: 8) {
                Text(sample.title)
                    .font(.system(size: 16, weight: .bold))
                Text(sample.body)
                    .font(.system(size: 13))
                    .lineSpacing(3)
                    .foregroundStyle(Color("Ink").opacity(0.72))
            }
            .padding(.top, 26)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(NoteColors.card(note)))
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4))
            .overlay(alignment: .topLeading) {
                RibbonShape()
                    .fill(Color(NoteColors.band(note)))
                    .frame(width: 9, height: 26)
                    .padding(.leading, 22)
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "pin.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color(NoteColors.ribbon(0)))
                    .rotationEffect(.degrees(35))
                    .offset(x: 6, y: pinned ? -8 : -40)
                    .opacity(pinned ? 1 : 0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.45).delay(0.35), value: pinned)
            }
            .scaleEffect(pinned ? 1 : 0.94)
            .opacity(pinned ? 1 : 0)
            .animation(reduceMotion ? nil : .spring(duration: 0.45), value: pinned)
            Text("Nanamai")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color("Ink").opacity(0.55))
                .padding(.top, 6)
            // まわりのアプリ（見本のアイコン。実在のアプリの絵柄は使わず、記号と色だけ）
            Grid(horizontalSpacing: 22, verticalSpacing: 12) {
                ForEach(0..<2, id: \.self) { row in
                    GridRow {
                        ForEach(0..<4, id: \.self) { column in
                            SampleAppIcon(app: SampleAppIcon.apps[row * 4 + column])
                        }
                    }
                }
            }
            .padding(.top, 18)
        }
        .accessibilityHidden(true)
        .onAppear { pinned = isActive || reduceMotion }
        .onChange(of: isActive) { _, active in pinned = active || reduceMotion }
    }
}

/// 初回ガイドの最後に選ぶ、最初の1枚の型。
///
/// 選ぶと1枚目にそのまま入り、タイトルの「〇〇」を選んだ状態で書く画面が開く（打てば置きかわる）。
/// 入れたあとは普通のメモと同じで、書きかえも消去もできる。
nonisolated struct FirstNoteTemplate: Equatable, Identifiable {
    let id: String
    /// 型の名前。1枚目のタイトル（1行目）になる
    let name: String
    /// どんなメモか（札の右上に添える）
    let kind: String
    /// 札に見せる本文。タイトルの下にそのまま入る
    let body: String

    /// 書きはじめるところの印
    static let blank = "〇〇"

    /// 1枚目に入れる中身。札に見えているとおり（タイトル＝型の名前、その下に本文）
    var text: String { name + "\n" + body }

    /// 書く画面を開いたときに選んでおく範囲（本文の最初の「〇〇」。UTF-16 で数える）
    var selection: NSRange { (text as NSString).range(of: Self.blank) }

    static let all = [
        FirstNoteTemplate(
            id: "conditions", name: "AIの出力の「良い」の条件", kind: "よく考えること",
            body: "〇〇で大事なこと\n1. \n2. \n3. \n・外したもの："),
        FirstNoteTemplate(
            id: "yardstick", name: "相手のものさし", kind: "大事な基準",
            body: "〇〇さんが見ている基準\n・\n・\n・"),
        FirstNoteTemplate(
            id: "decision", name: "いまの結論", kind: "考えの整理",
            body: "〇〇をどうするか\n結論：\n理由：\n・次にやること："),
    ]
}

/// ピン留めの絵で、ウィジェットのまわりに並べる見本のアプリ。
/// 実在のアプリのアイコンは使わず、SF Symbols の記号と落ちついた色だけで描く
private struct SampleAppIcon: View {
    struct App {
        let symbol: String
        let name: String
        let color: UInt32
    }

    static let apps = [
        App(symbol: "camera.fill", name: "カメラ", color: 0x6b6f76),
        App(symbol: "photo.fill", name: "写真", color: 0xe2a03b),
        App(symbol: "map.fill", name: "地図", color: 0x4e9e86),
        App(symbol: "music.note", name: "音楽", color: 0xd47791),
        App(symbol: "envelope.fill", name: "メール", color: 0x3d5c9a),
        App(symbol: "calendar", name: "予定", color: 0xd2553a),
        App(symbol: "clock.fill", name: "時計", color: 0x2c2c2e),
        App(symbol: "cloud.sun.fill", name: "天気", color: 0x5a9fd6),
    ]

    let app: App

    var body: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(red: Double((app.color >> 16) & 0xff) / 255,
                            green: Double((app.color >> 8) & 0xff) / 255,
                            blue: Double(app.color & 0xff) / 255))
                .frame(width: 58, height: 58)
                .overlay {
                    Image(systemName: app.symbol)
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(.white)
                }
            Text(app.name)
                .font(.system(size: 10))
                .foregroundStyle(Color("Ink").opacity(0.6))
        }
    }
}

/// ダークモードの枚：ライトとダークの小さな画面を並べ、あいだに ◐ を置く
private struct AppearanceDemo: View {
    var body: some View {
        HStack(alignment: .center, spacing: 18) {
            screen(dark: false)
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(Color("Ink").opacity(0.7))
            screen(dark: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func screen(dark: Bool) -> some View {
        VStack(spacing: 8) {
            MiniScreen()
                .environment(\.colorScheme, dark ? .dark : .light)
            Text(dark ? "ダーク" : "ライト")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color("Ink").opacity(0.6))
        }
    }
}

/// 書く画面の縮図（紐と、タイトルと本文の線）。明暗は外から決める
private struct MiniScreen: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                ForEach(0..<NoteStore.noteCount, id: \.self) { index in
                    RibbonShape()
                        .fill(Color(NoteColors.band(index)))
                        .opacity(index == 0 ? 1 : 0.55)
                        .frame(width: 5, height: index == 0 ? 20 : 13)
                        .frame(maxWidth: .infinity, alignment: .top)
                }
            }
            .frame(height: 20, alignment: .top)
            VStack(alignment: .leading, spacing: 7) {
                Capsule().frame(width: 62, height: 7).opacity(0.9)
                    .padding(.bottom, 3)
                Capsule().frame(width: 84, height: 3.5).opacity(0.45)
                Capsule().frame(width: 70, height: 3.5).opacity(0.45)
                Capsule().frame(width: 78, height: 3.5).opacity(0.45)
            }
            .foregroundStyle(Color("Ink"))
            .padding(.top, 14)
            .padding(.leading, 12)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(width: 120, height: 190)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(NoteColors.screen(0))))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.gray.opacity(0.35), lineWidth: 1))
    }
}
