import UIKit

/// 7枚それぞれの色（しおり紐とカーソル）：朱・山吹・萌黄・青竹・藍・菫・紅梅。
/// 値は Web 版（web/style.css の --c1〜--c7）と同じ。暗いときは少し明るい色にする。
enum NoteColors {
    /// 補足の文字（説明・白紙・足あとなど）の濃さ。Ink をこの割合で重ねる。
    /// どの枚の書く面でも、文字に要るコントラスト 4.5:1 を超える（明るいときで最小およそ 5.0:1）
    static let secondaryOpacity: Double = 0.68
    /// 鍵などの小さな印の濃さ。図形に要る 3:1 を超える（明るいときで最小およそ 3.5:1）
    static let glyphOpacity: Double = 0.55

    private static let light: [UInt32] = [
        0xd2553a, 0xe2a03b, 0x93a83a, 0x4e9e86, 0x3d5c9a, 0x7b5ca5, 0xd47791,
    ]
    private static let dark: [UInt32] = [
        0xe2735a, 0xe8b25a, 0xa9bf55, 0x62b49b, 0x7393d2, 0xa184cc, 0xe396ac,
    ]

    /// その枚の紐の色
    static func ribbon(_ index: Int) -> UIColor {
        UIColor { traits in
            rgb(traits.userInterfaceStyle == .dark ? dark[index] : light[index])
        }
    }

    /// 紐として描く色。明るいときはその枚の紐の色、暗いときはどの枚も白（黒い地に白い字に合わせる）。
    /// カーソルは、暗いときもその枚の色のまま（`ribbon`）
    static func band(_ index: Int) -> UIColor {
        let tint = ribbon(index)
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? .white : tint.resolvedColor(with: traits)
        }
    }

    /// 書く面の色。明るいときは、紙に開いている枚の紐の色を1割だけ混ぜる（Web 版の color-mix と同じ）。
    /// 暗いときは、どの枚も色を混ぜない黒（字は白）。枚の色は、紐とカーソルにだけ残す。
    static func screen(_ index: Int) -> UIColor {
        let paper = UIColor(named: "Paper") ?? .systemBackground
        let tinted = card(index)
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? paper.resolvedColor(with: traits) : tinted.resolvedColor(with: traits)
        }
    }

    /// 札の色：紙に、その枚の紐の色を1割だけ混ぜる（明暗どちらでも）。
    /// 初回ガイドの見本のメモや型の札など、黒い紙の上でも枚の色で見分けたいところに使う
    static func card(_ index: Int) -> UIColor {
        let paper = UIColor(named: "Paper") ?? .systemBackground
        let tint = ribbon(index)
        return UIColor { traits in
            let base = paper.resolvedColor(with: traits)
            // 真っ黒の紙に1割では沈みすぎるので、暗いときは少し明るい灰に混ぜる
            let ground = traits.userInterfaceStyle == .dark ? UIColor(white: 0.11, alpha: 1) : base
            return mix(tint.resolvedColor(with: traits), into: ground, amount: traits.userInterfaceStyle == .dark ? 0.14 : 0.1)
        }
    }

    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((hex >> 16) & 0xff) / 255,
            green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255,
            alpha: 1)
    }

    private static func mix(_ color: UIColor, into base: UIColor, amount: CGFloat) -> UIColor {
        var (r1, g1, b1, a1): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (r2, g2, b2, a2): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        color.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        base.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(
            red: r2 + (r1 - r2) * amount,
            green: g2 + (g1 - g2) * amount,
            blue: b2 + (b1 - b2) * amount,
            alpha: 1)
    }
}
