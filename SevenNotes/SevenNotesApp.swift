import SwiftUI
import UIKit

@main
struct SevenNotesApp: App {
    @State private var store: NoteStore
    @State private var controller: EditorController
    @State private var sync: CloudSync?
    /// 初めて開いたときの問いとガイドを、もう見たか
    @AppStorage(Onboarding.seenKey) private var hasSeenGuide = false
    /// 画面の明るさ（iPhone に合わせる・ライト・ダーク）。キーボードの上のボタンで選ぶ
    @AppStorage(AppearanceSetting.key) private var appearance = AppearanceSetting.system
    // 単体テストの間は App Store に問い合わせない
    @State private var purchases = Purchases(
        startsListening: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil)

    init() {
        let store = NoteStore()
        // ホーム画面のウィジェットに、保存できた7枚の写しを渡す（単体テストの間は渡さない）
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
            store.mirror = WidgetMirror()
        }
        let controller = EditorController(store: store)
        #if DEBUG
            // 開発中の確認用：起動引数 -eraseCloudNotes を付けると、開発用 iCloud にある7枚の写しを消して閉じる。
            // アプリを消して入れ直す前に使う（入れ直しても iCloud からメモが戻ってこないように）
            let erasesCloud = ProcessInfo.processInfo.arguments.contains("-eraseCloudNotes")
            if erasesCloud { CloudSync.eraseAndQuit() }
            // 開発中の確認用：起動引数 -welcomeBack を付けると、前に開いたのを3日前として「おかえりなさい」を出す
            if ProcessInfo.processInfo.arguments.contains("-welcomeBack") {
                UserDefaults.standard.set(Date.now.addingTimeInterval(-3 * 24 * 60 * 60), forKey: Welcome.key)
            }
        #else
            let erasesCloud = false
        #endif
        let sync = CloudSync.isEnabled && !erasesCloud ? CloudSync(store: store) : nil
        // 変換中の本文は書き換えないので、iCloud から届いた中身は変換が終わるまで待たせる
        sync?.isComposing = { [weak controller] index in controller?.isComposing(in: index) ?? false }
        controller.onIdle = { [weak sync] in sync?.editorBecameIdle() }
        _store = State(initialValue: store)
        _controller = State(initialValue: controller)
        _sync = State(initialValue: sync)
        // もうメモを書いている人（前の版から上げた人など）には、ガイドを出さない
        let defaults = UserDefaults.standard
        #if DEBUG
            // 開発中の確認用：起動引数 -showGuide を付けると、メモを消さずに初回ガイドをもう一度出す
            let showsGuideAgain = ProcessInfo.processInfo.arguments.contains("-showGuide")
            if showsGuideAgain { defaults.removeObject(forKey: Onboarding.seenKey) }
        #else
            let showsGuideAgain = false
        #endif
        if !showsGuideAgain
            && !Onboarding.shouldShow(
                hasSeen: defaults.bool(forKey: Onboarding.seenKey), texts: store.texts)
        {
            defaults.set(true, forKey: Onboarding.seenKey)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if hasSeenGuide {
                    ContentView(store: store, controller: controller, sync: sync, purchases: purchases)
                } else {
                    // 書く画面はガイドを終えてから作る（そこで初めてカーソルが立ち、キーボードが出る）
                    // 型を選んでいれば、1枚目に入れてから書く画面に替える
                    Onboarding { template in
                        if let template { controller.begin(with: template) }
                        hasSeenGuide = true
                    }
                }
            }
            .onChange(of: appearance, initial: true) { _, setting in setting.apply() }
        }
    }
}

/// 画面の明るさ。何も選んでいなければ iPhone の設定（外観）に合わせる。
///
/// 窓ごと切り替える（SwiftUI の画面も、本文の UIKit の欄も、出てくるシートやキーボードも一緒に変わる）。
/// ウィジェットは iPhone の設定に合わせたまま。
enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system, light, dark

    /// UserDefaults のキー
    static let key = "appearance"

    var id: Self { self }

    var title: String {
        switch self {
        case .system: "iPhone に合わせる"
        case .light: "ライト"
        case .dark: "ダーク"
        }
    }

    var style: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }

    /// いま選んでいるもの
    static func current(in defaults: UserDefaults = .standard) -> AppearanceSetting {
        defaults.string(forKey: key).flatMap(AppearanceSetting.init(rawValue:)) ?? .system
    }

    /// 選ぶ：覚えて、すぐ当てる
    func choose(in defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.key)
        apply()
    }

    /// 開いているすべての窓に当てる
    func apply() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}
