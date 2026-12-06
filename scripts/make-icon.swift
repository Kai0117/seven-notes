// アプリアイコンを作る：紙の色の地に、上の縁から朱のしおり紐が1本だけ垂れる。
// Web 版のアイコン（scripts/make-web-icons.sh）と同じ絵を、1024 の大きさで描いたもの。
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

// 座標を上から下へ。Web 版の 180 四方の図をそのまま拡大する
ctx.translateBy(x: 0, y: CGFloat(side))
ctx.scaleBy(x: CGFloat(side) / 180, y: -CGFloat(side) / 180)

// 紙 #f5f3ee
ctx.setFillColor(CGColor(srgbRed: 0xf5 / 255.0, green: 0xf3 / 255.0, blue: 0xee / 255.0, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: 180, height: 180))

// 朱の紐 #d2553a。端は山形に切り欠く
ctx.setFillColor(CGColor(srgbRed: 0xd2 / 255.0, green: 0x55 / 255.0, blue: 0x3a / 255.0, alpha: 1))
ctx.move(to: CGPoint(x: 104, y: 0))
ctx.addLine(to: CGPoint(x: 132, y: 0))
ctx.addLine(to: CGPoint(x: 132, y: 124))
ctx.addLine(to: CGPoint(x: 118, y: 111))
ctx.addLine(to: CGPoint(x: 104, y: 124))
ctx.closePath()
ctx.fillPath()

let image = ctx.makeImage()!
let url = URL(fileURLWithPath: output)
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("書き出しました: \(output)")
