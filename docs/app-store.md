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

## 次の版の掲載文（ASO 2026-12-08、説明文とプロモーション用テキストは 2026-12-09 に「AIに思考の主導権を渡さない」で書き直し）

ウィジェットと画像でシェアが入った版のために書き直した。語の選び方と別の案は [aso.md](aso.md)。次の版を審査に出すときに App Store Connect に貼る。プロモーション用テキストだけは、審査なしで今すぐ変えられる。

**名前**（30字まで。変えると次の版の審査で見られる）

```text
Nanamai - 7枚だけのメモ帳・思考整理
```

**サブタイトル**（30字まで）

```text
シンプルなノート。ウィジェットで毎日見返す
```

**キーワード**（100字まで。名前とサブタイトルに入っている語は入れない）

```text
付箋,ふせん,メモ,ミニマル,集中,頭の整理,考える,アイデア,問い,手帳,ジャーナル,内省,デジタルデトックス,ななまい,七枚,ホーム画面,習慣,振り返り,目標,日記,断捨離,余白
```

**プロモーション用テキスト**（170字まで）

```text
AIに思考の主導権を渡さないためのメモアプリ。AIに頼んで「なんか思ってたのと違う」となるのは、何を大事にするかを自分でまだ決めていないから。書けるのは7枚だけ。AIは入っていません。本当に大切な考えだけが残ります。3枚まで無料。
```

**説明文**

```text
AIに思考の主導権を渡さないためのメモアプリ。

AIに作業を頼んで、「なんか思ってたのと違う」となること、ありませんか？
理由はたいてい、何を大事にして「良い」のかを、自分でもまだ決めていないから。
Nanamai（ななまい＝七枚）は、AIに聞く前に、それを決める場所です。

■ 書けるのは7枚だけ
8枚目は作れません。新しく入れるには、どれかを外す。
外すたびに自分の基準に順位がつき、本当に大切にしたい考えだけが残ります。

■ AIは入っていません
提案も要約もしません。何を残すかを選ぶのは、自分です。

■ 書く内容は自由
・型：「一見〇〇だが、実際には〇〇。結論としては〇〇」
・基準：事業の案を見る3点（規模感・実現可能性・インサイト）
・相手：誰のために考えているのか
・買い物リストでもかまいません

■ AIとの使い分け
調べものや情報のまとめは、AIに。
価値や基準を残して、7枚に絞るのは、Nanamaiで。
AIの記憶は増える一方ですが、Nanamaiは増やせません。

■ ホーム画面のウィジェット
いちばん大事な1枚を、ホーム画面に置けます。開かなくても、毎日目に入ります。

■ 7枚を、1枚の画像にしてシェア
7枚のタイトルを並べた画像をつくれます。いま何を大事にしているかを、そのまま誰かに見せられます。

■ メモは、開発者にも見えません
メモは、あなたのiPhoneと、あなた自身のiCloudにだけ保存されます。開発者のサーバーには送られません。機種を変えても、そのまま残ります。

■ 使い方
・上から垂れる7本のしおり紐で、1枚ずつ切り替える
・1行目は、大きな字のタイトルになる
・紐を長押しすると、コピー・共有・消す・画像でシェア
・ウィジェットは、ホーム画面を長押しして「Nanamai」を追加

■ 料金
3枚までは無料です。
7枚すべて使うには、390円の買い切り（アプリ内課金）です。

■ あえて入れていないもの
AIによる提案や要約、広告、アカウント登録、メモを無限に増やす機能。
```

**このバージョンの新しいところ**

```text
・ホーム画面のウィジェットができました。選んだ1枚を、毎日目に入る場所に置けます。
・7枚のタイトルを、1枚の画像にしてシェアできるようになりました（しおり紐を長押し →「7枚を画像でシェア」）。
・購入画面の説明を、短く読みやすくしました。
```

**審査メモ**

```text
This app is a simple note app that allows only 7 notes. No sign-in is required.
To test: tap one of the 7 ribbons hanging from the top of the screen to switch notes, and write. Long-press a ribbon to copy, share or clear that note, or to share the 7 titles as one image. A home screen widget shows one chosen note. Creating an 8th note is intentionally not possible; this limit is the core concept of the app.
Notes 1-3 are free. Notes 4-7 unlock with a one-time in-app purchase. Tap a locked ribbon (with a lock icon) to see the purchase screen.
Notes are stored on the device and synced via the user's private iCloud database (CloudKit). The developer cannot access user data. No ads, no analytics, no tracking.
```

**アクセシビリティの申告**：ダークモード（暗い画面）は対応済みなので、今すぐ申告できる。文字サイズの変更（本文は iOS の文字サイズに合わせて大きくなる）と VoiceOver は、実機で確かめてから申告する。

## スクリーンショット

`docs/app-store/` に 6.9 インチ（1320 × 2868）。App Store Connect の必須の枠が「Dynamic Island搭載iPhone（中型ディスプレイ）」（6.1・6.3 インチ）に変わったので、同じ絵を 1206 × 2622 に縮めたものを `docs/app-store/6.3/` に置き、そちらを `concept.png`、1〜7 の順（8枚）で上げた（1.1、2026-12-08）。7枚すべて開いた状態で撮っていて、鍵は写っていない。見本の文は考えごとだけ。

| ファイル | 載せた一言 | 画面 |
|---|---|---|
| `1.png` | AIは無限。ここは7枚。／考えることを、7つに絞るメモ帳。 | 上に7色のしおり紐を大きく。下に3枚目の画面 |
| `2.png` | 考え続けたいことだけを、置いておく。／1行目が、そのままタイトルに。 | 4枚目（問い）を書いているところ |
| `3.png` | ホーム画面で、毎日目に入る。／大事な問いを、ウィジェットに。 | ホーム画面のウィジェット（中：1枚目、小：今開いている1枚） |
| `4.png` | 8枚目は、作れない。／だから、大事なことだけが残る。 | 2枚目（迷っていること）と7本の紐 |
| `5.png` | 8枚目を書くなら、どれかを消す。／選ぶ時間が、考える時間になる。 | 長押しの下見とメニュー |
| `6.png` | 7枚を、1枚の画像に。／いま考えていることを、そのままシェア。 | 書き出した画像と「7枚を画像でシェア」の画面 |
| `7.png` | メモは、あなたのiCloudだけに。／開発者にも見えません。機種を変えても、そのまま。 | 5枚目（読んで考えたこと） |
| `concept.png`（1枚目） | 数百件のメモを、7枚に。／散らばった考えを絞ると、頭がすっきりする。 | 散らばった数百件のメモが、7枚にまとまるイメージ（アプリの画面ではない） |
| `iap-review.png` | （一言なし） | アプリ内課金の審査用。購入画面 |

作り方：シミュレータ（iPhone 18 Pro Max）で撮った画面を、HTML で一言と組み合わせ、Chrome のヘッドレスで書き出した。元の HTML と撮った画面は `docs/app-store/source/`。書き出しは次のとおり（`source/` の中で）：

```bash
for i in 1 2 3 4 5 6 7; do "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --allow-file-access-from-files --window-size=1320,2868 --screenshot=../$i.png "file://$PWD/$i.html"; done
```

7枚を開いた状態は、開発版だけで効く起動オプション `-unlockAllForScreenshots` で作る（App Store 版には入らない）。状態バーは `xcrun simctl status_bar booted override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3` でそろえた。
