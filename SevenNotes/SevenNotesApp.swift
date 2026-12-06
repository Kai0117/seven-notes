import SwiftUI

@main
struct SevenNotesApp: App {
    @State private var store: NoteStore
    @State private var controller: EditorController
    @State private var sync: CloudSync?
    // 単体テストの間は App Store に問い合わせない
    @State private var purchases = Purchases(
        startsListening: ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil)

    init() {
        let store = NoteStore()
        let controller = EditorController(store: store)
        let sync = CloudSync.isEnabled ? CloudSync(store: store) : nil
        // 変換中の本文は書き換えないので、iCloud から届いた中身は変換が終わるまで待たせる
        sync?.isComposing = { [weak controller] index in controller?.isComposing(in: index) ?? false }
        controller.onIdle = { [weak sync] in sync?.editorBecameIdle() }
        _store = State(initialValue: store)
        _controller = State(initialValue: controller)
        _sync = State(initialValue: sync)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store, controller: controller, sync: sync, purchases: purchases)
        }
    }
}
