import SwiftUI

@main
struct SevenNotesApp: App {
    @State private var store: NoteStore
    @State private var controller: EditorController
    @State private var sync: CloudSync?
    /// 初めて開いたときの問いとガイドを、もう見たか
    @AppStorage(Onboarding.seenKey) private var hasSeenGuide = false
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
        let sync = CloudSync.isEnabled ? CloudSync(store: store) : nil
        // 変換中の本文は書き換えないので、iCloud から届いた中身は変換が終わるまで待たせる
        sync?.isComposing = { [weak controller] index in controller?.isComposing(in: index) ?? false }
        controller.onIdle = { [weak sync] in sync?.editorBecameIdle() }
        _store = State(initialValue: store)
        _controller = State(initialValue: controller)
        _sync = State(initialValue: sync)
        // もうメモを書いている人（前の版から上げた人など）には、ガイドを出さない
        let defaults = UserDefaults.standard
        if !Onboarding.shouldShow(
            hasSeen: defaults.bool(forKey: Onboarding.seenKey), texts: store.texts)
        {
            defaults.set(true, forKey: Onboarding.seenKey)
        }
    }

    var body: some Scene {
        WindowGroup {
            if hasSeenGuide {
                ContentView(store: store, controller: controller, sync: sync, purchases: purchases)
            } else {
                // 書く画面はガイドを終えてから作る（そこで初めてカーソルが立ち、キーボードが出る）
                Onboarding { hasSeenGuide = true }
            }
        }
    }
}
