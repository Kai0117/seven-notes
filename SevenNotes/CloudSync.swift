import CloudKit
import Foundation
import UIKit

/// 7枚を iCloud（CloudKit の非公開データベース）と同期する。
///
/// 正本は端末の中のファイル（NoteStore）。iCloud は、それを同じ Apple アカウントの
/// 端末どうしで受け渡すための置き場。iCloud にサインインしていないときや電波がないときは
/// 何も送らずに待ち、つながったら送る（待つ・再試行は CKSyncEngine がする）。
///
/// iCloud の中の形：ゾーン「Notes」に、1枚 = 1レコード（種類 Note、名前 note-1〜note-7）。
/// 項目は text の1つだけで、中身の全文が入る。
final class CloudSync {
    static let zoneID = CKRecordZone.ID(zoneName: "Notes")
    static let recordType: CKRecord.RecordType = "Note"
    static let textKey = "text"

    /// 単体テストの中では iCloud につながない
    static var isEnabled: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
    }

    #if DEBUG
        /// 開発中の確認用：iCloud のゾーン「Notes」を丸ごと消して、アプリを閉じる（起動引数 -eraseCloudNotes）。
        /// 開発版は CloudKit の開発用の置き場につながるので、App Store 版の iCloud には触らない
        static func eraseAndQuit() {
            Task.detached {
                do {
                    try await CKContainer.default().privateCloudDatabase.deleteRecordZone(withID: zoneID)
                    print("eraseCloudNotes: deleted zone Notes")
                } catch let error as CKError where error.code == .zoneNotFound {
                    print("eraseCloudNotes: zone Notes was already gone")
                } catch {
                    print("eraseCloudNotes: failed: \(error)")
                    return
                }
                exit(0)
            }
        }
    #endif

    static var defaultLedgerURL: URL {
        URL.applicationSupportDirectory.appending(path: "iCloud.json")
    }

    /// その枚が変換中かどうか（変換中の本文は書き換えないので、届いた中身を待たせる）
    var isComposing: (Int) -> Bool = { _ in false }

    private let store: NoteStore
    private let database: CKDatabase
    private let ledgerURL: URL
    private var ledger: SyncLedger
    private var engine: CKSyncEngine?
    /// 変換中だったので、まだ入れていない iCloud の中身
    private var waiting: [Int: CKRecord] = [:]

    init(
        store: NoteStore,
        database: CKDatabase = CKContainer.default().privateCloudDatabase,
        ledgerURL: URL = CloudSync.defaultLedgerURL
    ) {
        self.store = store
        self.database = database
        self.ledgerURL = ledgerURL
        ledger = SyncLedger.load(from: ledgerURL)
        store.didSave = { [weak self] index in self?.noteDidChange(index) }

        let isFirstRun = ledger.state == nil
        startEngine()
        // この端末で初めて同期するとき（前の版から更新したときも）、今ある7枚を送る。
        // iCloud にもう中身があれば、送るときに食い違いとしてはね返ってくるので、そこで合わせる。
        if isFirstRun { uploadEverything() }
    }

    // MARK: アプリから呼ぶ

    /// アプリを離れるとき：送っていない変更があれば、待たずに送る
    func sendNow() {
        guard let engine, !engine.state.pendingRecordZoneChanges.isEmpty else { return }
        let task = BackgroundTask(name: "iCloud に送る")
        Task {
            try? await engine.sendChanges()
            task.end()
        }
    }

    /// アプリを開いたとき：もう1台の変更を取りに行く
    func fetchNow() {
        guard let engine else { return }
        Task { try? await engine.fetchChanges() }
    }

    /// 変換が終わったときに呼ぶ。待たせていた中身を入れる。
    func editorBecameIdle() {
        guard !waiting.isEmpty else { return }
        let records = waiting
        waiting = [:]
        for (_, record) in records { receive(record) }
        saveLedger()
    }

    // MARK: 送る

    private func startEngine() {
        let configuration = CKSyncEngine.Configuration(
            database: database, stateSerialization: ledger.state, delegate: self)
        engine = CKSyncEngine(configuration)
    }

    /// 打った中身が保存されたら、送る予定に入れる（iCloud とそろっている中身なら送らない）
    private func noteDidChange(_ index: Int) {
        guard store.texts[index] != (ledger.notes[index].base ?? "") else { return }
        engine?.state.add(pendingRecordZoneChanges: [.saveRecord(Self.recordID(for: index))])
    }

    /// 7枚をすべて送り直す（初めての同期・サインインし直したとき・iCloud 側が消えたとき）
    private func uploadEverything() {
        ledger.notes = SyncLedger.emptyNotes
        engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
        let changes = (0..<NoteStore.noteCount)
            .filter { !store.texts[$0].isEmpty }
            .map { CKSyncEngine.PendingRecordZoneChange.saveRecord(Self.recordID(for: $0)) }
        engine?.state.add(pendingRecordZoneChanges: changes)
        saveLedger()
    }

    /// 送るレコードを作る。前に iCloud から受け取ったレコードの印（変更タグ）を引き継ぐ。
    private func record(for index: Int) -> CKRecord {
        let record =
            ledger.notes[index].fields.flatMap(Self.decodeRecord)
            ?? CKRecord(recordType: Self.recordType, recordID: Self.recordID(for: index))
        record[Self.textKey] = store.texts[index] as NSString
        return record
    }

    private func didSend(_ record: CKRecord) {
        guard let index = Self.index(of: record.recordID) else { return }
        ledger.notes[index].fields = Self.encodeFields(of: record)
        ledger.notes[index].base = record[Self.textKey] as? String ?? ""
    }

    private func didFailToSend(_ failure: CKSyncEngine.Event.SentRecordZoneChanges.FailedRecordSave) {
        let recordID = failure.record.recordID
        guard let index = Self.index(of: recordID) else { return }
        switch failure.error.code {
        case .serverRecordChanged:
            // もう1台が先に書いていた。iCloud の中身と合わせてから送り直す
            if let server = failure.error.serverRecord { receive(server) }
        case .zoneNotFound:
            engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
            ledger.notes[index].fields = nil
            engine?.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
        case .unknownItem:
            ledger.notes[index].fields = nil
            engine?.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
        case .networkFailure, .networkUnavailable, .zoneBusy, .serviceUnavailable,
            .notAuthenticated, .requestRateLimited, .accountTemporarilyUnavailable:
            engine?.state.add(pendingRecordZoneChanges: [.saveRecord(recordID)])
        default:
            // 容量不足など。次に書き換えたときにもう一度送る
            print("\(index + 1)枚目を iCloud に送れませんでした: \(failure.error)")
        }
    }

    // MARK: 受け取る

    /// iCloud の中身を受け取る。この端末の中身と合わせ、違えば送り返す。
    private func receive(_ record: CKRecord) {
        guard let index = Self.index(of: record.recordID) else { return }
        if isComposing(index) {
            waiting[index] = record
            return
        }
        let server = record[Self.textKey] as? String ?? ""
        let local = store.texts[index]
        let merged = NoteText.merge(local: local, base: ledger.notes[index].base, server: server)
        ledger.notes[index].fields = Self.encodeFields(of: record)
        ledger.notes[index].base = server
        if merged != local { store.applyRemote(merged, to: index) }
        if merged != server {
            engine?.state.add(pendingRecordZoneChanges: [.saveRecord(record.recordID)])
        }
    }

    /// iCloud の側からレコードが消えた：この端末の中身は残し、次に書いたときに送り直す
    private func forget(_ index: Int) {
        ledger.notes[index] = SyncLedger.Note()
        waiting[index] = nil
    }

    // MARK: アカウント

    private func accountDidChange(_ change: CKSyncEngine.Event.AccountChange) {
        switch change.changeType {
        case .signIn:
            uploadEverything()
        case .signOut:
            // 端末の中身は消さない。iCloud とのつながりの記録だけ捨てる
            resetEngine()
        case .switchAccounts:
            // 別の Apple アカウントになった：新しいアカウントに、この端末の中身を送る
            resetEngine()
            uploadEverything()
        @unknown default:
            break
        }
    }

    private func resetEngine() {
        ledger = SyncLedger()
        waiting = [:]
        saveLedger()
        startEngine()
    }

    // MARK: 記録

    private func saveLedger() {
        ledger.save(to: ledgerURL)
    }

    static func recordID(for index: Int) -> CKRecord.ID {
        CKRecord.ID(recordName: "note-\(index + 1)", zoneID: zoneID)
    }

    static func index(of recordID: CKRecord.ID) -> Int? {
        guard recordID.zoneID == zoneID, recordID.recordName.hasPrefix("note-"),
            let number = Int(recordID.recordName.dropFirst(5)),
            (1...NoteStore.noteCount).contains(number)
        else { return nil }
        return number - 1
    }

    /// レコードの印（ID・変更タグなど。中身は含まない）だけを保存できる形にする
    static func encodeFields(of record: CKRecord) -> Data {
        let coder = NSKeyedArchiver(requiringSecureCoding: true)
        record.encodeSystemFields(with: coder)
        coder.finishEncoding()
        return coder.encodedData
    }

    static func decodeRecord(_ data: Data) -> CKRecord? {
        guard let coder = try? NSKeyedUnarchiver(forReadingFrom: data) else { return nil }
        coder.requiresSecureCoding = true
        defer { coder.finishDecoding() }
        return CKRecord(coder: coder)
    }
}

extension CloudSync: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        // 作り直す前の古いエンジンからの知らせは無視する
        guard syncEngine === engine else { return }
        switch event {
        case .stateUpdate(let update):
            ledger.state = update.stateSerialization
            saveLedger()

        case .accountChange(let change):
            accountDidChange(change)

        case .fetchedDatabaseChanges(let changes):
            // iCloud の設定からこのアプリのデータが消された：端末の中身を送り直す
            if changes.deletions.contains(where: { $0.zoneID == Self.zoneID }) {
                waiting = [:]
                uploadEverything()
            }

        case .fetchedRecordZoneChanges(let changes):
            for modification in changes.modifications { receive(modification.record) }
            for deletion in changes.deletions {
                if let index = Self.index(of: deletion.recordID) { forget(index) }
            }
            saveLedger()

        case .sentRecordZoneChanges(let sent):
            for record in sent.savedRecords { didSend(record) }
            for failure in sent.failedRecordSaves { didFailToSend(failure) }
            saveLedger()

        case .sentDatabaseChanges, .willFetchChanges, .willFetchRecordZoneChanges,
            .didFetchRecordZoneChanges, .didFetchChanges, .willSendChanges, .didSendChanges:
            break

        @unknown default:
            break
        }
    }

    func nextRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        guard syncEngine === engine else { return nil }
        let pending = syncEngine.state.pendingRecordZoneChanges.filter {
            context.options.scope.contains($0)
        }
        var records: [CKRecord.ID: CKRecord] = [:]
        for change in pending {
            if case .saveRecord(let recordID) = change, let index = Self.index(of: recordID) {
                records[recordID] = record(for: index)
            }
        }
        let ready = records
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { ready[$0] }
    }
}

/// iCloud とのつながりの記録。中身そのものは持たない（中身は NoteStore のファイル）。
struct SyncLedger: Codable {
    struct Note: Codable, Equatable {
        /// 最後に受け取った・送ったレコードの印（変更タグなど）
        var fields: Data?
        /// 最後に iCloud とそろっていたときの中身。食い違いを合わせるときの基準
        var base: String?
    }

    static var emptyNotes: [Note] { Array(repeating: Note(), count: NoteStore.noteCount) }

    /// CKSyncEngine の状態（どこまで受け取ったか、まだ送っていないものは何か）
    var state: CKSyncEngine.State.Serialization?
    var notes: [Note] = SyncLedger.emptyNotes

    static func load(from url: URL) -> SyncLedger {
        guard let data = try? Data(contentsOf: url),
            let ledger = try? JSONDecoder().decode(SyncLedger.self, from: data),
            ledger.notes.count == NoteStore.noteCount
        else { return SyncLedger() }
        return ledger
    }

    func save(to url: URL) {
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(self).write(to: url, options: .atomic)
        } catch {
            print("iCloud との記録を保存できませんでした: \(error)")
        }
    }
}

/// アプリを離れたあとも、少しのあいだ送り終わるまで動かしておく
private final class BackgroundTask {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
