import StoreKit
import SwiftUI

/// 鍵のかかった紐を押すと下から出る購入画面。
/// なぜ3枚から始めるのか（少ない枚数で選ぶ練習）を先に言い、そのあとで買い切りを案内する。
/// 値段は App Store から読んだ表示（日本なら「¥390」）をそのまま出す。
struct PurchaseSheet: View {
    let purchases: Purchases

    /// 説明は2行まで。1行は画面の幅（小さい iPhone で約20字）に収める
    static let lead = "はじめは3枚で、選ぶ練習から。\n足りなくなったら、買い切りで7枚に。"

    /// 押すと何が起きるかを先に、値段はかっこで添える
    static func buyTitle(price: String?) -> String {
        guard let price else { return "残りの4枚を開く" }
        return "残りの4枚を開く（\(price)）"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                ForEach(0..<NoteStore.noteCount, id: \.self) { index in
                    RibbonShape()
                        .fill(Color(NoteColors.ribbon(index)))
                        .frame(width: 11, height: 36)
                }
            }
            .padding(.bottom, 22)
            .accessibilityHidden(true)

            Text("7枚全部使う。")
                .font(Font(EditorController.titleFont))
                .padding(.bottom, 10)

            Text(Self.lead)
                .font(.subheadline)
                .lineSpacing(4)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color("Ink").opacity(NoteColors.secondaryOpacity))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 24)

            Button {
                Task { await purchases.purchase() }
            } label: {
                Group {
                    if purchases.isWorking {
                        ProgressView().tint(Color("Paper"))
                    } else if let product = purchases.product {
                        Text(Self.buyTitle(price: product.displayPrice))
                    } else {
                        Text(Self.buyTitle(price: nil))
                    }
                }
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(Color("Paper"))
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color("Ink")))
            }
            .buttonStyle(.plain)
            .disabled(purchases.isWorking)
            .accessibilityIdentifier("purchase")

            Button("購入を復元") {
                Task { await purchases.restore() }
            }
            .font(.subheadline)
            .foregroundStyle(Color("Ink").opacity(NoteColors.secondaryOpacity))
            .disabled(purchases.isWorking)
            .padding(.top, 16)
            .accessibilityIdentifier("restore")

            if let message = purchases.message {
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color("Ink").opacity(NoteColors.secondaryOpacity))
                    .padding(.top, 12)
            }
        }
        .foregroundStyle(Color("Ink"))
        .padding(.horizontal, 28)
        .padding(.top, 32)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(320)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color("Paper"))
        .task { await purchases.loadProduct() }
    }
}
