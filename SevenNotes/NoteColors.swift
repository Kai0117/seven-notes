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

    /// マーカーの色：その枚の紐の色を、字が読める薄さで敷く
    static func highlight(_ index: Int) -> UIColor {
        let tint = ribbon(index)
        return UIColor { traits in
            tint.resolvedColor(with: traits).withAlphaComponent(traits.userInterfaceStyle == .dark ? 0.35 : 0.3)
        }
    }

    /// 書く面の色：紙に、開いている枚の紐の色を1割だけ混ぜる（Web 版の color-mix と同じ）
    static func screen(_ index: Int) -> UIColor {
        let paper = UIColor(named: "Paper") ?? .systemBackground
        let tint = ribbon(index)
        return UIColor { traits in
            mix(tint.resolvedColor(with: traits), into: paper.resolvedColor(with: traits), amount: 0.1)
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
