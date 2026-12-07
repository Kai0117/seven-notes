import Foundation
import Observation
import StoreKit

/// 1〜3枚目は無料。4〜7枚目は、390円の買い切り（アプリ内課金・非消耗型）で開く。
///
/// - 一度買えば、同じ Apple アカウントのほかの iPhone でも開く（StoreKit が知らせてくれる）。
/// - 買ったかどうかは端末にも覚えておき、起動してすぐ（App Store に確かめる前）はそれで見せる。
///   確かめたあとで、返金などで買っていないとわかったら閉じる。
/// - 鍵がかかっても中身は消さない。もう一度買えば、そのまま開く。
@Observable
final class Purchases {
    /// App Store Connect で作るアプリ内課金の製品 ID（ここと同じにする）
    static let productID = "dev.nanamai.SevenNotes.allnotes"
    /// 無料で使える枚数
    static let freeCount = 3

    static func isOpen(_ index: Int, unlocked: Bool) -> Bool {
        index < freeCount || unlocked
    }

    /// 4〜7枚目が開いているか
    private(set) var isUnlocked: Bool {
        didSet { defaults.set(isUnlocked, forKey: Self.unlockedKey) }
    }
    /// App Store に一度確かめ終えたか（それまでは、開いている枚を閉じない）
    private(set) var hasChecked = false
    /// App Store から読み込んだ商品（値段の表示に使う）
    private(set) var product: Product?
    private(set) var isWorking = false
    /// 購入画面に出す短いお知らせ
    var message: String?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var updates: Task<Void, Never>?
    private static let unlockedKey = "allNotesUnlocked"

    init(defaults: UserDefaults = .standard, startsListening: Bool = true) {
        self.defaults = defaults
        isUnlocked = defaults.bool(forKey: Self.unlockedKey)
        #if DEBUG
            // App Store 用のスクリーンショットを撮るときだけ、7枚を開いた状態にする（開発版のみ）
            if ProcessInfo.processInfo.arguments.contains("-unlockAllForScreenshots") {
                isUnlocked = true
                hasChecked = true
                return
            }
        #endif
        guard startsListening else { return }
        // ほかの端末での購入・承認待ちだった購入・返金は、ここに届く
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                await self?.handle(result)
            }
        }
        Task { [weak self] in
            await self?.refresh()
            await self?.loadProduct()
        }
    }

    deinit {
        updates?.cancel()
    }

    func isOpen(_ index: Int) -> Bool {
        Self.isOpen(index, unlocked: isUnlocked)
    }

    /// 確かめ終えたうえで、鍵がかかっている枚か（開いている枚を閉じるかどうかの判断に使う）
    func isConfirmedLocked(_ index: Int) -> Bool {
        hasChecked && !isOpen(index)
    }

    func loadProduct() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [Self.productID]).first
    }

    /// 持っている購入を数え直す（通信がなくても、端末に残っている記録で答えが返る）
    func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
                transaction.productID == Self.productID, transaction.revocationDate == nil
            {
                owned = true
            }
        }
        isUnlocked = owned
        hasChecked = true
    }

    func purchase() async {
        message = nil
        if product == nil { await loadProduct() }
        guard let product else {
            message = "App Store につながりませんでした。時間をおいて、もう一度お試しください。"
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                await handle(result)
            case .pending:
                message = "承認を待っています。承認されると開きます。"
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = "購入できませんでした。時間をおいて、もう一度お試しください。"
        }
    }

    /// 購入を復元する（機種変更や、消して入れ直したあと）
    func restore() async {
        message = nil
        isWorking = true
        defer { isWorking = false }
        try? await AppStore.sync()
        await refresh()
        if !isUnlocked {
            message = "この Apple アカウントでの購入は見つかりませんでした。"
        }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            message = "購入を確かめられませんでした。"
            return
        }
        if transaction.productID == Self.productID {
            isUnlocked = transaction.revocationDate == nil
            hasChecked = true
        }
        await transaction.finish()
    }
}
