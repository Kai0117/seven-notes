// 字数の数え方を確かめる。
// 実行: node --test tests/web/*.test.mjs
import assert from "node:assert/strict";
import test from "node:test";
import { countChars } from "../../web/count.js";

test("空のメモは0字", () => {
  assert.equal(countChars(""), 0);
  assert.equal(countChars("\n\n"), 0);
});

test("改行は数えない", () => {
  assert.equal(countChars("牛乳\n卵"), 3);
  assert.equal(countChars("a\r\nb"), 2);
});

test("空白は1字として数える", () => {
  assert.equal(countChars("Web 版"), 5);
});

test("見た目の1文字を1と数える", () => {
  assert.equal(countChars("が"), 1); // か＋濁点の組み合わせ
  assert.equal(countChars("👨‍👩‍👧"), 1); // 家族の絵文字（いくつかの絵文字をつないだもの）
  assert.equal(countChars("𠮷野家"), 3); // 2つ分の符号で表す漢字
});
