// 1行目をタイトルにする分け方を確かめる。
// 実行: node --test tests/web/*.test.mjs
import assert from "node:assert/strict";
import test from "node:test";
import { joinNote, splitNote } from "../../web/note.js";

test("1行目がタイトル、残りが本文", () => {
  assert.deepEqual(splitNote("買い物\n牛乳\n卵"), { title: "買い物", body: "牛乳\n卵" });
});

test("1行だけならタイトルだけ", () => {
  assert.deepEqual(splitNote("買い物"), { title: "買い物", body: "" });
  assert.deepEqual(splitNote(""), { title: "", body: "" });
});

test("タイトルが空でも本文は残る", () => {
  assert.deepEqual(splitNote("\n本文"), { title: "", body: "本文" });
  assert.equal(joinNote("", "本文"), "\n本文");
});

test("分けてまとめ直すと元に戻る", () => {
  for (const text of ["", "a", "a\nb", "\nb", "a\n\nb", "a\nb\n", "\n\n"]) {
    const { title, body } = splitNote(text);
    assert.equal(joinNote(title, body), text, JSON.stringify(text));
  }
});
