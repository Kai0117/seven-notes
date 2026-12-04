# 七枚（seven-notes）

メモを7枚までしか置けない、iPhone 用のメモアプリ。自分で毎日使うために作った。

<img src="docs/screenshot.png" width="300" alt="画面：上に本文、下に7枚の小さな紙が並ぶ">

## 考え方

> 同時に回している枠が数個に収まり、中身だけがよく入れ替わる人には、
> 探さなくても全部が目に入る、数の限られた書き場所が価値になる。

思考に使える力は限られているので、機能も用途も絞って、その分だけ深く使えるようにする（less is more）。
機能を足したくなったら「それで使う人の思考は深くなるか、浅くなるか」で決め、迷ったら足さない。

着想は The Iconfactory の Tot から得た。借りたのは「数を絞る」という考え方だけで、名前・アイコン・見た目はオリジナル。

## 使い方

- **書く**：開くと、前回のメモにカーソルが立っている。そのまま打てる。
- **切り替える**：下に並ぶ紙を1回タップ。キーボードは出たまま。
- **読むだけ**：本文を下にスワイプするとキーボードが閉じる。
- **消す**：紙を長押しして「中身を消す」。数秒だけ「元に戻す」が出る。
- **全文をコピー**：紙を長押しして「全文をコピー」（AIへの指示文を貼り付けるときなど）。

紙には名前も色も付けていない。左から何番目かという**位置**と、紙に描かれた**中身のかたち**（各行の長さを細い線にしたもの）で覚える。
買い物リストは短い線が縦に並び、文章は長い線がぎっしり詰まり、空のメモは白紙になる。

## 作り

| | |
|---|---|
| 画面 | SwiftUI。本文だけ UIKit の `UITextView` |
| 保存 | 端末内の `Documents/Notes/note-1.txt` 〜 `note-7.txt`（UTF-8 のプレーンテキスト）。打つのを止めて0.5秒後・切り替え時・アプリを離れるときに自動保存 |
| 対応 | iOS 17 以上の iPhone（縦向き） |
| 外部ライブラリ | なし |

日本語のために気をつけたこと：

- 変換中の文字（下線付きの未確定文字）がある間、アプリ側から本文を書き換えない。SwiftUI の再描画のたびに本文を入れ直すと「か」が「kあ」になる類いの不具合が起きるので、本文を書き換えるのは「切り替える」「消す」ときだけにし、その前に変換を確定させる。
- 和文はヒラギノ角ゴを明示して使う。端末の言語設定に関係なく、漢字が日本の字形で出る。
- アプリの言語を日本語だけにしてあるので、編集メニューなどのシステムの文言も日本語で出る。

ファイル：

- `SevenNotes/NoteStore.swift` … 7枚の中身と保存
- `SevenNotes/EditorController.swift` … 本文と保存のあいだ（変換中の扱いはここ）
- `SevenNotes/Shelf.swift` … 下の棚、小さな紙、長押しの下見
- `SevenNotes/Silhouette.swift` … 中身の「かたち」の計算
- `scripts/make-icon.swift` … アイコンを作るスクリプト

## 最初の版に入れなかったもの

同期・バックアップ、ファイルアプリからの閲覧、検索・タグ・フォルダ・名前付け・並べ替え・8枚目、フォント選択・文字サイズの設定、Markdown 表示、チェックリスト、ウィジェット、共有、iPad 向けの調整。

使ってみて本当に要るとわかったものだけ、あとから考える。

## 開発

```bash
open SevenNotes.xcodeproj
```

`project.yml` を直したときは、[XcodeGen](https://github.com/yonaskolb/XcodeGen) でプロジェクトを作り直す。

```bash
xcodegen generate
```

テスト（保存と「かたち」の計算）：

```bash
xcodebuild -project SevenNotes.xcodeproj -scheme SevenNotes -destination 'platform=iOS Simulator,name=iPhone 17' test
```

## 自分の iPhone に入れる（無料の Apple ID で）

1. Mac の Xcode に Apple ID を登録する：**Xcode › Settings… › Accounts** の左下「＋」→「Apple Account」でサインイン。
2. `SevenNotes.xcodeproj` を開き、左の一覧の一番上「SevenNotes」→ TARGETS の「SevenNotes」→ **Signing & Capabilities** を開く。
3. 「Automatically manage signing」にチェックが入った状態で、**Team** に「自分の名前（Personal Team）」を選ぶ。
   - Bundle Identifier が使えないと言われたら、`dev.nanamai.SevenNotes` の末尾に自分だけの文字を足す（例：`dev.nanamai.SevenNotes.kai`）。
4. iPhone をケーブルで Mac につなぐ。iPhone に「このコンピュータを信頼しますか？」と出たら「信頼」してパスコードを入れる。
5. iPhone の**デベロッパモード**をオンにする：**設定 › プライバシーとセキュリティ › デベロッパモード** をオン → 再起動 → 「オンにする」。
   （この項目は、一度 Xcode につないだあとに現れる）
6. Xcode の上部にある実行先から自分の iPhone を選び、▶︎（⌘R）を押す。
7. 初回は iPhone 側で「信頼されていないデベロッパ」と出て起動できない。**設定 › 一般 › VPNとデバイス管理** で自分の Apple ID の「Apple Development」を選んで「信頼」する。
8. ホーム画面の「七枚」から開く。

知っておくこと：

- 無料の Apple ID で入れたアプリは **7日で期限が切れて**起動できなくなる。そのときは Mac につないでもう一度 ▶︎ を押せばよい。上書きで入れ直すだけなら**メモの中身は消えない**（アプリを削除すると消える）。
- 無料の Apple ID で同時に入れておける自作アプリは3つまで。
- 期限を1年にしたいときは、有料の Apple Developer Program（年額）に入る。
- メモは iPhone の中だけにある。iPhone 全体の iCloud バックアップには含まれる。
