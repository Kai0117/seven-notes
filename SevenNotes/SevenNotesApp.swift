import SwiftUI

@main
struct SevenNotesApp: App {
    @State private var store: NoteStore
    @State private var controller: EditorController

    init() {
        let store = NoteStore()
        _store = State(initialValue: store)
        _controller = State(initialValue: EditorController(store: store))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store, controller: controller)
        }
    }
}
