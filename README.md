# 七枚（seven-notes）

メモを7枚までしか置けない、iPhone 用のメモアプリ。自分で毎日使うために作った。
App Store では **Nanamai - 考えを研ぐ7枚**（ホーム画面の名前は **Nanamai**）として出す。
iPhone アプリ版（SwiftUI。iCloud で同期し、App Store で公開できる形）と、ケーブルなしでブラウザから使える Web 版がある。

<img src="docs/screenshot.png" width="260" alt="アプリ版：上から7本のしおり紐が垂れ、開いている枚の紐だけ長い。書く面はその紐の色にうっすら染まる"> <img src="docs/screenshot-web.png" width="260" alt="Web 版：上から7本のしおり紐が垂れ、開いている枚の紐だけ長い。書く面はその紐の色にうっすら染まる">

左がアプリ版、右が Web 版。

## 考え方

> 同時に回している枠が数個に収まり、中身だけがよく入れ替わる人には、
> 探さなくても全部が目に入る、数の限られた書き場所が価値になる。

思考に使える力は限られているので、機能も用途も絞って、その分だけ深く使えるようにする（less is more）。
機能を足したくなったら「それで使う人の思考は深くなるか、浅くなるか」で決め、迷ったら足さない。

着想は The Iconfactory の Tot から得た。借りたのは「数を絞る」という考え方だけで、名前・アイコン・見た目はオリジナル。

## 使い方

- **初めて開いたとき**（iPhone アプリ版）：問いが1つ（「AI疲れ、していませんか？」）と、3枚の短いガイド（7枚だけ・しおり紐・1〜3枚目は無料と iCloud）が出る。答えはどちらでも同じガイドへ進み、変わるのは最初の一言だけ。答えはどこにも送らず、保存もしない。右上の「とばす」でいつでも終われる。一度終えたら二度と出ない。前の版でもうメモを書いていた人には出ない。
- **書く**：開くと、前回のメモにカーソルが立っている。そのまま打てる。
- **タイトル**：1行目がタイトルになり、本文より大きい太字で出る。タイトルで改行すると本文へ移り、本文の頭で Backspace（外付けキーボードなら ↑ も）を押すとタイトルの終わりへ戻る。
- **切り替える**：上から垂れる7本のしおり紐を1回タップ。キーボードは出たまま。
- **読むだけ**：本文を下にスワイプするとキーボードが閉じる。
- **消す**：紐を長押しして「中身を消す」。数秒だけ「元に戻す」が出る。
- **全文をコピー**：紐を長押しして「全文をコピー」（AIへの指示文を貼り付けるときなど）。
- **共有**：紐を長押しして「共有」。メモ・メール・メッセージなど、ほかのアプリへ送る（アプリ版だけ）。
- **4〜7枚目**（iPhone アプリ版）：1〜3枚目は無料。4〜7枚目の紐は、買うまで薄く、下に小さな鍵が出る。押すと購入画面が出て、390円の買い切りで開く。同じ Apple アカウントの iPhone なら、どれでも開く。Web 版は7枚とも無料。

メモに名前は付けない。左から何番目かという**位置**と、紐の**色**で覚える。

- 7本の紐にそれぞれ色がある（朱・山吹・萌黄・青竹・藍・菫・紅梅）。開いている枚の紐だけ長く垂れ、書く面もその色にうっすら染まり、カーソルもその色になる。空のメモの紐は薄い。アプリ版と Web 版で同じ。
- Web 版だけ、下に開いている枚の字数（改行を除く）が出る。

## 作り（iPhone アプリ版）

| | |
|---|---|
| 画面 | SwiftUI。本文だけ UIKit の `UITextView` |
| 保存 | 端末内の `Documents/Notes/note-1.txt` 〜 `note-7.txt`（UTF-8 のプレーンテキスト）。打つのを止めて0.5秒後・切り替え時・アプリを離れるときに自動保存 |
| 同期 | iCloud（CloudKit の非公開データベース）。同じ Apple アカウントの iPhone どうしで同じ7枚が出る |
| 対応 | iOS 17 以上の iPhone（縦向き） |
| 外部ライブラリ | なし |

### iCloud での同期

**しくみ：CloudKit の非公開データベースを、`CKSyncEngine` で使う。** 1枚 = 1レコード（ゾーン `Notes`、種類 `Note`、名前 `note-1`〜`note-7`、項目 `text` に全文）。

ほかの2つの方法をやめた理由：

- **iCloud Drive のファイル**：中身がテキストファイルなので形は合う。ただ、利用者が iCloud Drive をオフにしていると使えない。新しい端末ではファイルが「まだ落としていない」状態で届くので、ダウンロード待ちと書き込みの調整（ファイルコーディネーション）まで自分で扱うことになる。小さな変更を何度も送る使い方では、届くのも遅い。
- **NSUbiquitousKeyValueStore**：いちばん簡単。ただし全体で 1MB までで、Apple も「設定などの小さな値向けで、書類には使わない」としている。2台で書き換えたときは、どちらが残るかを選べない（後から届いたほうで黙って上書きされる）。

CloudKit なら、iCloud Drive がオフでもサインインしていれば使える。レコードの変更タグで「もう1台が先に書いていた」ことがわかるので、どちらかを黙って捨てずに済む。送れないあいだの待ち・再試行・もう1台からの変更の知らせは、`CKSyncEngine` が引き受ける。

決めたこと：

- **正本は端末の中のファイル。** iCloud はそれを端末どうしで受け渡す置き場。iCloud にサインインしていないときや電波がないときも、今までどおり書けて、つながったら送られる。
- **前の版からの移し方**：前の版で書いたメモ（`Documents/Notes/` のファイル）はそのまま使う。初めて同期するときに7枚を iCloud に送るだけで、端末の中のファイルは消さない。
- **新しい iPhone**：同じ Apple アカウントでサインインして入れれば、iCloud の7枚が届く。
- **2台で同じ枚を書き換えたとき**：中身が消えないことを優先する。
  1. 片方しか変えていなければ、変えたほうを残す。
  2. 片方が空なら、空でないほうを残す。
  3. 片方がもう片方をまるごと含む（書き足しただけ）なら、長いほうを残す。
  4. どれでもなければ**両方を残す**：この端末の中身の下に「――― もう1台で書いた中身 ―――」という行と、もう1台の中身を足す。いらないほうは自分で消す。
  - 判断の基準に、最後に iCloud とそろっていたときの中身を覚えておく（`Application Support/iCloud.json`。中身の写しと、レコードの変更タグなど）。
- **変換中は書き換えない**：開いている枚に、変換中にもう1台の中身が届いたら、変換が終わるまで待ってから入れる。
- **サインアウトしたとき**：端末の中のメモは消さない。iCloud とのつながりの記録だけ捨て、またサインインしたら、そのときの中身を送り直して合わせる。
- **別の Apple アカウントに切り替えたとき**：端末の中のメモを、新しいアカウントの iCloud に送る（1台を複数人で使い回すことは考えていない）。
- **iCloud の設定から七枚のデータを消したとき**：アプリが入っている端末に中身が残っていれば、次に開いたときに送り直す。iCloud からも消したいときは、先にアプリで各枚を空にするか、アプリを削除してから消す。
- 1枚に入るのは、日本語でおよそ30万字まで（CloudKit の1レコード 1MB の上限）。

### タイトル

1行目をタイトルとして、本文より大きい太字で出す（Web 版と同じく 22pt と 17pt）。保存する形は今までどおり1つの文字列なので、前からあるメモは1行目がそのままタイトルになる。

欄は分けていない。1つの `UITextView` の中で1行目の字の大きさを変えているだけ。欄を2つにすると、行き来するたびにフォーカスが移って変換が切れるため。

- タイトルで改行すると、タイトルを割らずに本文の頭へ移る（変換を確定する Enter では動かない）。
- 本文の頭で Backspace を押すと、改行を消さずにタイトルの終わりへ戻る。本文が空なら改行ごと消えて、タイトルだけのメモに戻る。外付けキーボードの ↑ でも戻る。
- タイトルが空のときは、そこに薄く「タイトル」と出る。

日本語のために気をつけたこと：

- 変換中の文字（下線付きの未確定文字）がある間、アプリ側から本文を書き換えない。SwiftUI の再描画のたびに本文を入れ直すと「か」が「kあ」になる類いの不具合が起きるので、本文を書き換えるのは「切り替える」「消す」「iCloud から中身が届いた」ときだけにし、その前に変換を確定させるか、変換が終わるまで待つ。タイトルの字の大きさを付け直すのも、変換が終わってから。
- 和文はヒラギノ角ゴを明示して使う。端末の言語設定に関係なく、漢字が日本の字形で出る。
- アプリの言語を日本語だけにしてあるので、編集メニューなどのシステムの文言も日本語で出る。

ファイル：

- `SevenNotes/NoteStore.swift` … 7枚の中身と、端末の中への保存
- `SevenNotes/CloudSync.swift` … iCloud（CloudKit）との同期
- `SevenNotes/NoteText.swift` … タイトルと本文の分け方、2台で書き換えたときの合わせ方
- `SevenNotes/EditorController.swift` … 本文と保存のあいだ（変換中の扱い、タイトルの大きさはここ）
- `SevenNotes/NoteTextView.swift` … 本文の欄（「タイトル」の薄い字、外付けキーボードの ↑）
- `SevenNotes/Ribbons.swift` … 上のしおり紐、長押しの下見
- `SevenNotes/Purchases.swift` … 4〜7枚目を開く買い切りの購入（StoreKit 2）
- `SevenNotes/PurchaseSheet.swift` … 鍵の紐を押すと出る購入画面
- `SevenNotes.storekit` … 手元でお金を払わずに購入を試す設定（Xcode から実行したときと、テストでだけ使う）
- `SevenNotes/Onboarding.swift` … 初めて開いたときの問いとガイド（文言は `Copy` にまとめてある）。終えたかどうかだけを `hasSeenGuide` として端末に覚える。起動引数 `-hasSeenGuide NO` を付けると、もう一度出せる（確かめるとき用）
- `SevenNotes/NoteColors.swift` … 7枚の色と、書く面の染め方（Web 版と同じ値）
- `SevenNotes/PrivacyInfo.xcprivacy` … プライバシーマニフェスト（追跡なし・集めるデータなし）
- `scripts/make-icon.swift` … アイコン（紙に朱のしおり紐が1本。Web 版と同じ絵）を作るスクリプト
- `docs/app-store.md` … App Store に出すときの決まりごと（掲載文の正本は Claude Doc の申請キット）。スクリーンショットは `docs/app-store/`
- `web/privacy.html`・`web/support.html` … App Store に載せるプライバシーポリシーとサポートのページ（GitHub Pages で公開）

## ブラウザで使う（Web 版・ケーブル不要）

1. iPhone の Safari で **https://kai0117.github.io/seven-notes/** を開く。
2. 下の共有ボタン（□に↑）→「ホーム画面に追加」→「追加」。
3. ホーム画面の「七枚」から開く。アプリと同じように全画面で使える。

友だちに試してもらうときも、このアドレスを送るだけでよい。メモはそれぞれの iPhone の中にだけ保存され、どこにも送られない。

知っておくこと：

- **ホーム画面から開くのがおすすめ。** Safari のタブで開いたものとホーム画面から開いたものは、メモの中身が別々になる。また Safari のタブで使っていると、7日以上開かなかったときにメモが消されることがある（Safari の仕様）。ホーム画面から開けばこの心配はほぼない。
- ホーム画面の「七枚」を削除すると、メモも消える。
- 最初はキーボードが出ていない。本文を1回タップすると書ける（ブラウザでは、タップなしにキーボードを出せないため）。
- 一度開けば、電波がなくても開ける。アプリ本体が新しくなったときは、次に開いたときに反映される。

作り：

| | |
|---|---|
| 画面 | HTML・CSS・JavaScript だけ（外部ライブラリなし） |
| 保存 | ブラウザの `localStorage`。打つのを止めて0.4秒後・切り替え時・アプリを離れるときに自動保存 |
| 公開 | `web/` の中身を GitHub Pages に置いている（`main` に push すると自動で公開） |

日本語入力のために、本文の欄はメモごとに1つずつ（7つ）持っている。iPhone の Safari では、変換中に本文の欄を書き換えると、その後の入力が欄に届かなくなる。そこで切り替えは「見せる欄を替えて、フォーカスを移す」だけで行い、紐に指が触れた瞬間に変換を確定させてから、指を離したときにフォーカスを移す。こうすると変換中の文字は元の枚で確定し、キーボードは出たまま次の枚に打てる。

ファイル：

- `web/app.js` … 7枚の中身と保存、しおり紐と切り替え、長押しのシート
- `web/count.js` … 字数の数え方（改行を除き、絵文字なども見た目の1文字を1と数える）
- `web/sw.js` … 電波がなくても開けるようにする仕組み（Service Worker）
- `web/style.css` … 見た目。紐の色と、書く面の染め方もここ
- `web/index.html`
- `scripts/make-web-icons.sh` … ホーム画面に追加したときのアイコン（紙に朱の紐が1本）を作るスクリプト

書く面の色は、紙の色に開いている枚の紐の色を1割だけ混ぜたもの。時計の並ぶ一番上の帯だけは、いつも紙の色のまま。iPhone の Safari はこの帯の色を開いたときに一度決めるだけで、後から塗り直さないため。

## 最初の版に入れなかったもの

ファイルアプリからの閲覧、検索・タグ・フォルダ・名前付け・並べ替え・8枚目、フォント選択・文字サイズの設定、Markdown 表示、チェックリスト、ウィジェット、共有、iPad 向けの調整。

使ってみて本当に要るとわかったものだけ、あとから考える。

## 開発

```bash
open SevenNotes.xcodeproj
```

`project.yml` を直したときは、[XcodeGen](https://github.com/yonaskolb/XcodeGen) でプロジェクトを作り直す。

```bash
xcodegen generate
```

テスト（保存、「かたち」の計算、タイトルと本文の分け方、2台で書き換えたときの合わせ方、本文の欄の動き）：

```bash
xcodebuild -project SevenNotes.xcodeproj -scheme SevenNotes -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Web 版を手元で開く（`http://localhost:8787/`）：

```bash
python3 -m http.server 8787 --directory web
```

Web 版のテスト（字数の数え方）：

```bash
node --test tests/web/*.test.mjs
```

## 自分の iPhone に入れる

有料の **Apple Developer Program**（年額）が要る。iCloud（CloudKit）と、もう1台からの変更の知らせ（プッシュ通知）は、無料の Apple ID（Personal Team）では署名できないため。

1. Mac の Xcode に Apple ID を登録する：**Xcode › Settings… › Accounts** の左下「＋」→「Apple Account」でサインイン。Developer Program に入っている Apple ID を使う。
2. チームの ID は **入れてある**：`project.yml` の `settings: base:` に `DEVELOPMENT_TEAM: RRDCN2422C`。チームを変えるときだけ、ここを直して作り直す（Team ID は developer.apple.com の **Account › Membership details** にある10文字）。

   ```bash
   xcodegen generate
   ```

   （Xcode の画面で Team を選んでも動くが、`xcodegen generate` で作り直すと消えるので、`project.yml` に書いておく）
3. `SevenNotes.xcodeproj` を開き、TARGETS の「SevenNotes」→ **Signing & Capabilities** を開く。iCloud の欄の **Containers** に `iCloud.dev.nanamai.SevenNotes` があり、チェックが入っていることを確かめる。赤字なら「＋」で同じ名前の入れ物を作る（入れ物は一度作ると消せない）。
4. iPhone をケーブルで Mac につなぐ。iPhone に「このコンピュータを信頼しますか？」と出たら「信頼」してパスコードを入れる。
5. iPhone の**デベロッパモード**をオンにする：**設定 › プライバシーとセキュリティ › デベロッパモード** をオン → 再起動 → 「オンにする」。
   （この項目は、一度 Xcode につないだあとに現れる）
6. Xcode の上部にある実行先から自分の iPhone を選び、▶︎（⌘R）を押す。
7. ホーム画面の「七枚」から開く。

知っておくこと：

- 上書きで入れ直すだけなら、メモの中身は消えない。
- iCloud にサインインしていれば、アプリを削除して入れ直しても、iCloud から7枚が戻ってくる。
- 2台目の iPhone にも同じように入れると、同じ7枚が出る（片方で書いてから、もう片方を開き直す）。

### iPhone が1台しかないときの、同期の確かめ方

上から順に。1 と 2 で「iCloud に送れている」「iCloud から戻ってくる」の両方が確かめられる。

1. **iCloud に届いたかを見る**：iPhone で何枚か書いて、ホーム画面に出る（送るのはこのときと、書くのを止めて少ししてから）。Mac のブラウザで [CloudKit Console](https://icloud.developer.apple.com/) を開き、**iCloud.dev.nanamai.SevenNotes › Development › Records** で、Database を **Private**、Zone を **Notes**、Record Type を **Note** にして検索する。`note-1`〜`note-7` のレコードがあり、`text` に書いた中身が入っていれば送れている。
   - 自分の非公開の中身を見るには、CloudKit Console に **iPhone と同じ Apple ID** でサインインしておく（Console の右上の「Act as iCloud Account」で切り替えられる）。
   - 最初に「Record Type が見つからない」と出たら、型がまだできていない。iPhone で一度書いて送ると、開発用の環境に自動でできる。
2. **iCloud から戻るかを見る**：アプリを長押しして削除（「App を削除」）→ Xcode からもう一度入れる。開くと、少しして iCloud から7枚が戻ってくれば受け取れている。
3. **シミュレーターを2台目にする**（できれば）：Mac のシミュレーターの **設定** から、iPhone と同じ Apple ID で iCloud にサインインし、Xcode でシミュレーターにも入れる。片方で書くと、もう片方に届く。シミュレーターでも iCloud のサインインとプッシュ通知（Apple シリコンの Mac）は使える。ただし、ここでの確かめはまだしていない（シミュレーターへのサインインは、自分でパスワードを入れる必要があるため）。届くのが遅いときは、アプリをいったんホーム画面に出して開き直すと取りに行く。

## App Store で公開する（Apple のサイトでやること）

コードの側で揃えてあるもの：4〜7枚目を開くアプリ内課金（製品 ID `dev.nanamai.SevenNotes.allnotes`、非消耗型、購入を復元のボタンつき）、iCloud（CloudKit）とプッシュ通知の設定（`SevenNotes/SevenNotes.entitlements`）、もう1台からの知らせを受ける設定（Background Modes › Remote notifications）、プライバシーマニフェスト（`SevenNotes/PrivacyInfo.xcprivacy`）、アイコン、版の番号（`MARKETING_VERSION` 1.0、ビルド番号 `CURRENT_PROJECT_VERSION` 1）、暗号化の申告（`ITSAppUsesNonExemptEncryption` = NO）。

ここから先は、Apple Developer Program に入ったアカウントで自分でやる。

1. **名前を決める（決定済み）**：バンドル ID は `dev.nanamai.SevenNotes`、iCloud の入れ物は `iCloud.dev.nanamai.SevenNotes` に決めた（2026年12月6日）。入れ物は一度作ると消せない・変えられないので、このまま使う。チームは `RRDCN2422C`（`project.yml` に入れてある）。
2. **App ID と iCloud の入れ物を作る**：上の「自分の iPhone に入れる」の 2〜3 をすれば、Xcode が自動で作る（Automatically manage signing のまま）。手で作るなら developer.apple.com の **Certificates, Identifiers & Profiles › Identifiers** で App ID を作り、**iCloud**（CloudKit）と **Push Notifications** をオンにして、**iCloud Containers** で入れ物を作って割り当てる。
3. **実機で同期を確かめる**：iPhone で書いて送ると、CloudKit の開発用の環境に、レコードの型（`Note`、項目 `text`）が自動でできる。iPhone が1台なら、上の「iPhone が1台しかないときの、同期の確かめ方」で。2台あれば、片方で書いたものがもう片方に届くかを見る。
4. **CloudKit の型を本番に出す**：[CloudKit Console](https://icloud.developer.apple.com/) で入れ物を選び、**Schema › Deploy Schema Changes…** で開発用の型を本番に出す。**これを忘れると、TestFlight と App Store の版では同期できない**（そちらは本番の環境を使うため）。
5. **App Store Connect でアプリを作る**：[App Store Connect](https://appstoreconnect.apple.com/) › アプリ › ＋ › 新規 App。プラットフォーム iOS、名前（公開名）、主言語は日本語、バンドル ID、SKU（自分用の管理番号。何でもよい）。
6. **ページの中身を埋める**：
   - 価格は **0円（無料）**。配信する国や地域。
   - **アプリ内課金を作る**：アプリのページの **収益化 › App 内課金 › ＋**。種類は **非消耗型**、参照名「4〜7枚目を開く」、製品 ID は **`dev.nanamai.SevenNotes.allnotes`**（コードと1字でも違うと読み込めない）。価格 **390円**。表示名「4〜7枚目を開く」、説明「4〜7枚目も書けるようになります」。審査用に、購入画面のスクリーンショットを付ける。**最初の審査では、アプリ本体の版のページで、このアプリ内課金も一緒に選んで提出する。**
   - 購入を試す：**ユーザとアクセス › Sandbox › テスター** でテスト用の Apple アカウントを作り、TestFlight の版で買ってみる（お金はかからない）。Xcode から実行したときは `SevenNotes.storekit` の設定で、アカウントなしで試せる。
   - **App のプライバシー**：「データを収集していません」。メモは端末と、その人の iCloud の非公開領域にだけあり、開発者は見られないため。購入は Apple が扱い、開発者は支払いの情報を受け取らない。
   - **プライバシーポリシーの URL**：https://kai0117.github.io/seven-notes/privacy.html 、**サポート URL**：https://kai0117.github.io/seven-notes/support.html （中身は `web/privacy.html`・`web/support.html`。main に push すると公開される）。
   - スクリーンショット（6.9 インチの iPhone）、説明文、キーワード、カテゴリ（「仕事効率化」など）、年齢制限の質問への回答。
7. **ビルドを送る**：Xcode の実行先を「Any iOS Device (arm64)」にして **Product › Archive** → Organizer で **Distribute App › App Store Connect** → Upload。
8. **TestFlight で確かめてから審査に出す**：TestFlight で自分の iPhone に入れ、iCloud の同期が本番の環境で動くことを確かめてから、App Store Connect で審査に提出する。

2回目からは、送る前に `project.yml` の `CURRENT_PROJECT_VERSION`（ビルド番号）を1つ上げる。見た目や機能を変えた版なら `MARKETING_VERSION` も上げる（1.0 → 1.1）。どちらも `xcodegen generate` を忘れずに。
