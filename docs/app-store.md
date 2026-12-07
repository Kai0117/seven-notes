# App Store に出すときの中身（Nanamai）

掲載文（サブタイトル・説明文・キーワード・プロモーションテキスト・審査メモ）と審査で答える項目は、Kai の「Nanamai App Store申請キット」（Claude Doc）が正本：
https://claude.ai/artifact/NQ4hKwsuBxbwUEYunoZNzd

ここには、リポジトリの中にあるものと、申請キットから変わったところだけを書く。

## 決まっていること

| 項目 | 中身 |
|---|---|
| App Store の名前 | Nanamai - 考えを研ぐ7枚 |
| ホーム画面の名前 | Nanamai（`project.yml` の `CFBundleDisplayName`） |
| 売り方 | アプリは無料。1〜3枚目は無料、4〜7枚目はアプリ内課金 390円（非消耗型・買い切り、製品 ID `dev.nanamai.SevenNotes.allnotes`）。「はじめは3枚から」を考え方として、説明文・購入画面・初回ガイドで語る（2026-12-07 決定、改善リストの C 案） |
| アプリ内課金の名前 | 参照名・表示名「4〜7枚目を開く」、説明「4〜7枚目も書けるようになります」 |
| 配信する国 | EU（27か国）を除くすべて。中国本土も ICP 登録番号がないので外す |
| プライバシーポリシー URL | https://kai0117.github.io/seven-notes/privacy.html （`web/privacy.html`） |
| サポート URL | https://kai0117.github.io/seven-notes/support.html （`web/support.html`） |

## 申請キットから変わったところ

- **売り方**：キットは「有料アプリ 390円（買い切り）」だが、あとから「アプリ内課金にする（1〜3枚目は無料）」に決めた。説明文に課金の一文（例「1〜3枚目は無料。4〜7枚目は、一度の購入（390円）で使えるようになります。」）を足して貼る。価格の欄はアプリ本体を「無料」にする。
- **審査メモ**：「tap any of the 7 cards」は、実際は「上から垂れる7本のしおり紐をタップする」。4〜7枚目は課金で開くことも書き足す（例：Notes 4–7 unlock with the in-app purchase. Tap a locked ribbon to see the purchase screen.）。
- **共有**：説明文の「書いたメモを、ほかのアプリに共有」に合わせて、しおり紐の長押しメニューに「共有」を足した。
- **スクリーンショット 5**：キットの「設定（iCloud同期オン）」の画面はアプリにない（設定画面を持たない）。代わりに長押しの下見の画面に「メモは、あなたのiCloudだけに。」を載せた。
- **プライバシーポリシー**：キットの本文に「5. 購入」（App Store が扱い、開発者は支払いの情報を受け取らない）を足した。【販売者名】は「Nanamai の開発者」にしてある。本名を出すなら書きかえる。
- **サポート**：課金のよくある質問（4〜7枚目の使い方、購入を復元）を足した。

## 次の版の掲載文（改善リスト 2026-12-07 への対応）

申請キットの文から書き直したもの。次の版を審査に出すときに、App Store Connect に貼る。プロモーション用テキストだけは、審査なしで今すぐ変えられる。

**サブタイトル**（30字まで）

```text
7枚だけのシンプルなメモ帳・ノート
```

**キーワード**（100字まで。名前とサブタイトルに入っている語は入れない）

```text
メモ,付箋,ふせん,ミニマル,思考整理,考える,集中,頭の整理,アイデア,問い,手帳,デジタルデトックス,ななまい,七枚
```

**プロモーション用テキスト**（170字まで）

```text
大事な問いに、何度でも戻ってこられる。Nanamai（ななまい＝七枚）は、書けるメモが7枚だけのアプリです。8枚目を書くなら、どれかを消す。その選ぶ時間が、考える時間になります。AIで広げて、7枚で固める。
```

**説明文**

```text
AIで広げて、7枚で固める。

Nanamai（ななまい＝七枚）は、書けるメモが7枚だけのメモアプリです。
大事な問いや書きかけの考えを置いておき、何度でも戻ってきて書き直す。そのための場所です。

■ 7枚だけだから、考えが深くなる
8枚目は作れません。新しく書くなら、どれかを消す。
何を残すかを選ぶ時間が、そのまま考える時間になります。

■ メモは、開発者にも見えません
メモは、あなたのiPhoneと、あなた自身のiCloudにだけ保存されます。開発者のサーバーには送られません。

■ こんな人に
・毎日AIを使っていて、考えが散らかってきたと感じる人
・大事な問いに、何度も戻って考えたい人
・メモがたまりすぎて、見返さなくなった人

■ 使い方
・上から垂れる7本のしおり紐で、1枚ずつ切り替える
・1行目は、大きな字のタイトルになる
・紐を長押しすると、コピー・共有・消す
・メモはiCloudに残るので、機種を変えてもそのまま

■ はじめは3枚から
1〜3枚目は無料です。少ない枚数で、何を残すかを選ぶところから始めてください。
3枚では足りなくなったら、一度の購入（390円）で4〜7枚目も書けるようになります。

■ あえて入れていないもの
AIによる提案や要約、広告、アカウント登録、メモを無限に増やす機能。
```

**審査メモ**

```text
This app is a simple note app that allows only 7 notes. No sign-in is required.
To test: tap one of the 7 ribbons hanging from the top of the screen to switch notes, and write. Long-press a ribbon to copy, share or clear that note. Creating an 8th note is intentionally not possible; this limit is the core concept of the app.
Notes 1-3 are free. Notes 4-7 unlock with a one-time in-app purchase. Tap a locked ribbon (with a lock icon) to see the purchase screen.
Notes are stored on the device and synced via the user's private iCloud database (CloudKit). The developer cannot access user data. No ads, no analytics, no tracking.
```

**アクセシビリティの申告**：ダークモード（暗い画面）は対応済みなので、今すぐ申告できる。文字サイズの変更（本文は iOS の文字サイズに合わせて大きくなる）と VoiceOver は、実機で確かめてから申告する。

## スクリーンショット

`docs/app-store/` に 6.9 インチ（1320 × 2868）。App Store Connect の「iPhone 6.9 インチディスプレイ」に 1〜5 の順で上げる。7枚すべて開いた状態で撮っていて、鍵は写っていない。見本の文は考えごとだけ。

| ファイル | 載せた一言 | 画面 |
|---|---|---|
| `1.png` | AIは無限。ここは7枚。 | 上に7色のしおり紐を大きく。下に1枚目の画面 |
| `2.png` | 考え続けたいことだけを、置いておく。 | 4枚目（問い）を書いているところ |
| `3.png` | 8枚目は、作れない。だから大事なことだけ残る。 | 2枚目（迷っていること）と7本の紐 |
| `4.png` | 8枚目を書くなら、どれかを消す。／選ぶ時間が、考える時間になる。 | 長押しの下見と「中身を消す」 |
| `5.png` | 機種を変えても、メモはそのまま。／メモはあなたの iCloud だけに。開発者にも見えません。 | 5枚目（読んで考えたこと） |
| `iap-review.png` | （一言なし） | アプリ内課金の審査用。購入画面 |

作り方：シミュレータ（iPhone 18 Pro Max）で撮った画面を、HTML で一言と組み合わせ、Chrome のヘッドレスで書き出した。7枚を開いた状態は、開発版だけで効く起動オプション `-unlockAllForScreenshots` で作る（App Store 版には入らない）。

共有シートの画面（前の 4.png）は外した。iOS 標準の画面が主役になり、シミュレータで撮ったことも分かってしまうため。
