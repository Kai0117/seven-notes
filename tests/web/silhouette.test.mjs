// Web 版の「かたち」の計算が、iPhone アプリ版（SilhouetteTests）と同じ結果になるか確かめる。
// 実行: node --test tests/web
import assert from "node:assert/strict";
import test from "node:test";
import { MAX_ROWS, silhouette } from "../../web/silhouette.js";

test("空のメモは白紙", () => {
  assert.deepEqual(silhouette("", 40), []);
  assert.deepEqual(silhouette("\n\n", 40), []);
});

test("全角は半角の2倍の長さ", () => {
  assert.deepEqual(silhouette("牛乳\nmilk", 42), [4 / 42, 4 / 42]);
});

test("空行はすき間として残る", () => {
  assert.deepEqual(silhouette("a\n\nb", 10), [0.1, null, 0.1]);
});

test("長い行は折り返して数える", () => {
  assert.deepEqual(silhouette("あ".repeat(25), 42), [1, 8 / 42]);
});

test("描くのは上から9行まで", () => {
  const text = Array.from({ length: 30 }, (_, i) => String(i + 1)).join("\n");
  assert.equal(silhouette(text, 40).length, MAX_ROWS);
});

test("絵文字（サロゲートペア）も全角1文字として数える", () => {
  assert.deepEqual(silhouette("🍅", 10), [0.2]);
});
