import SwiftUI
import UIKit

/// 初めて開いたときだけ出す、問い1つと短いガイド（3枚）。
///
/// - 問いへの答えは、どこにも送らず、保存もしない。ガイドの最初の一言が変わるだけ。
///   どちらを選んでも、同じガイドへ進む。
/// - いつでも「とばす」で終われる。終えたかどうかだけを端末に覚える（`seenKey`）。
/// - 書く画面（本文の欄）とは別の画面なので、日本語の変換まわりには関わらない。
///   終えると書く画面に替わり、そこで初めてカーソルが立つ。
struct Onboarding: View {
    /// ガイドを終えたかどうか（UserDefaults のキー）
    static let seenKey = "hasSeenGuide"
    static let pageCount = 3

    /// もうメモを書いている人（前の版から上げた人など）には出さない
    static func shouldShow(hasSeen: Bool, texts: [String]) -> Bool {
        !hasSeen && texts.allSatisfy(\.isEmpty)
    }

    enum Answer: Equatable {
        case yes, no
    }

    let onFinish: () -> Void

    @State private var answer: Answer?
    @State private var page = 0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let answer {
                guide(after: answer)
                    .transition(.opacity)
            } else {
                question
                    .transition(.opacity)
            }
            // 最後の枚では「書きはじめる」と同じなので出さない
            if !(answer != nil && page == Self.pageCount - 1) {
                skipButton
            }
        }
        .foregroundStyle(Color("Ink"))
        .background(Color("Paper").ignoresSafeArea())
        .animation(.easeOut(duration: 0.3), value: answer)
    }

    private var skipButton: some View {
        Button("とばす", action: onFinish)
            .font(.subheadline)
            .foregroundStyle(Color("Ink").opacity(0.5))
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .contentShape(Rectangle())
            // 紐（高さ 47）の下に置く
            .padding(.top, 44)
            .accessibilityIdentifier("skip")
    }

    // MARK: 問い

    private var question: some View {
        VStack(alignment: .leading, spacing: 0) {
            GuideRibbons(kind: .all)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            Spacer()
            Text(Copy.question)
                .font(Font(Self.questionFont))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            // どちらも同じ見た目にして、片方へ誘わない
            VStack(spacing: 12) {
                answerButton(Copy.yes, .yes)
                answerButton(Copy.no, .no)
            }
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 20)
    }

    private func answerButton(_ title: String, _ value: Answer) -> some View {
        Button {
            answer = value
        } label: {
            Text(title)
                .font(.body.weight(.medium))
                .frame(maxWidth: .infinity, minHeight: 52)
                .contentShape(Rectangle())
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color("Ink").opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(value == .yes ? "answer-yes" : "answer-no")
    }

    // MARK: ガイド

    private func guide(after answer: Answer) -> some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(0..<Self.pageCount, id: \.self) { index in
                    GuidePage(index: index, lead: index == 0 ? Copy.lead(answer) : nil)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack {
                // いま何枚目か（3つの点）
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
                Button {
                    if page < Self.pageCount - 1 {
                        withAnimation { page += 1 }
                    } else {
                        onFinish()
                    }
                } label: {
                    Text(page < Self.pageCount - 1 ? "次へ" : "書きはじめる")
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
            .padding(.horizontal, 28)
            .padding(.bottom, 20)
        }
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
    static let question = "AI疲れ、\nしていませんか？"
    static let yes = "している"
    static let no = "していない"

    /// 答えによって変わるのは、ガイドの最初の一言だけ
    static func lead(_ answer: Onboarding.Answer) -> String {
        switch answer {
        case .yes: "ここは、AIの入っていないメモです。"
        case .no: "AIと考えたことも、ここに置いておけます。"
        }
    }

    static let titles = [
        "書けるのは、7枚だけ。",
        "しおり紐で、切り替える。",
        "はじめは、3枚から。",
    ]

    static let bodies = [
        "8枚目は作れません。考え続けたいことだけを置いて、何度でも戻ってきてください。",
        "紐を押すと、その1枚が開きます。長押しで、コピー・共有・消す。1行目は、大きな字のタイトルになります。",
        "少ない枚数で、何を残すかを選ぶところから。足りなくなったら、一度の購入で4〜7枚目も開きます。メモは iCloud に残るので、機種を変えてもそのままです。",
    ]
}

/// ガイドの1枚：上に紐の絵、下に見出しと短い文。
private struct GuidePage: View {
    let index: Int
    let lead: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GuideRibbons(kind: kind)
                .frame(maxWidth: .infinity)
                .padding(.top, 2)
            if index == 1 {
                MiniNote()
                    .padding(.top, 60)  // 「とばす」の下から
            }
            Spacer()
            if let lead {
                Text(lead)
                    .font(.subheadline)
                    .foregroundStyle(Color("Ink").opacity(NoteColors.secondaryOpacity))
                    .padding(.bottom, 10)
            }
            Text(Copy.titles[index])
                .font(Font(EditorController.titleFont))
                .padding(.bottom, 14)
                .accessibilityAddTraits(.isHeader)
            Text(Copy.bodies[index])
                .font(.body)
                .lineSpacing(7)
                .foregroundStyle(Color("Ink").opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
                .frame(height: 40)
        }
        .padding(.horizontal, 28)
    }

    private var kind: GuideRibbons.Kind {
        switch index {
        case 0: .all
        case 1: .selected(2)
        default: .locked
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
                        .fill(Color(NoteColors.ribbon(index)))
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
                .fill(Color(NoteColors.screen(2))))
        .overlay(alignment: .topLeading) {
            // 開いている枚の色のカーソル
            Capsule().fill(Color(NoteColors.ribbon(2)))
                .frame(width: 2.5, height: 20)
                .offset(x: 146, y: 16)
        }
        .accessibilityHidden(true)
    }
}
