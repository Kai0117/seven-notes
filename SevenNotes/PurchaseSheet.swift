import StoreKit
import SwiftUI

/// 鍵のかかった紐を押すと下から出る購入画面。
/// 値段は App Store から読んだ表示（日本なら「¥390」）をそのまま出す。
struct PurchaseSheet: View {
    let purchases: Purchases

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

            Text("7枚ぜんぶ使う")
                .font(Font(EditorController.titleFont))
                .padding(.bottom, 10)

            Text("1〜3枚目は無料。\n買い切りで、4〜7枚目も書けます。\n同じ Apple アカウントの iPhone なら\nどれでも使えます。")
                .font(.subheadline)
                .lineSpacing(4)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color("Ink").opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 24)

            Button {
                Task { await purchases.purchase() }
            } label: {
                Group {
                    if purchases.isWorking {
                        ProgressView().tint(Color("Paper"))
                    } else if let product = purchases.product {
                        Text("\(product.displayPrice)で開く")
                    } else {
                        Text("開く")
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
            .foregroundStyle(Color("Ink").opacity(0.6))
            .disabled(purchases.isWorking)
            .padding(.top, 16)
            .accessibilityIdentifier("restore")

            if let message = purchases.message {
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color("Ink").opacity(0.6))
                    .padding(.top, 12)
            }
        }
        .foregroundStyle(Color("Ink"))
        .padding(.horizontal, 28)
        .padding(.top, 32)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(380)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color("Paper"))
        .task { await purchases.loadProduct() }
    }
}
