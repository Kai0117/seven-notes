// アプリアイコンを作る：紙の色の地に、長さの違う7本の墨の線。
// 棚の小さな紙と同じ「中身のかたち」をそのままアイコンにしたもの。
// 使い方: swift scripts/make-icon.swift SevenNotes/Assets.xcassets/AppIcon.appiconset/AppIcon.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let side = 1024
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
    data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

// 座標を上から下へ
ctx.translateBy(x: 0, y: CGFloat(side))
ctx.scaleBy(x: 1, y: -1)

ctx.setFillColor(CGColor(srgbRed: 0.961, green: 0.953, blue: 0.933, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))

let lengths: [CGFloat] = [0.42, 0.96, 0.78, 0.0, 0.88, 0.64, 0.30]
let left: CGFloat = 232
let maxWidth: CGFloat = 560
let thickness: CGFloat = 44
let gap: CGFloat = 34
let total = CGFloat(lengths.count) * thickness + CGFloat(lengths.count - 1) * gap
var y = (CGFloat(side) - total) / 2

ctx.setFillColor(CGColor(srgbRed: 0.122, green: 0.125, blue: 0.137, alpha: 1))
for length in lengths {
    if length > 0 {
        let rect = CGRect(x: left, y: y, width: maxWidth * length, height: thickness)
        ctx.addPath(CGPath(roundedRect: rect, cornerWidth: thickness / 2, cornerHeight: thickness / 2, transform: nil))
        ctx.fillPath()
    }
    y += thickness + gap
}

let image = ctx.makeImage()!
let url = URL(fileURLWithPath: output)
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("書き出しました: \(output)")
