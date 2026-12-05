// 字数：改行を除いた文字の数。
// 絵文字や、かなに付いた濁点の組み合わせなども、見た目の1文字を1と数える。

const segmenter =
  typeof Intl !== "undefined" && Intl.Segmenter ? new Intl.Segmenter("ja", { granularity: "grapheme" }) : null;

/** @param {string} text */
export function countChars(text) {
  const body = text.replace(/[\r\n]/g, "");
  if (!segmenter) return [...body].length;
  let count = 0;
  for (const _ of segmenter.segment(body)) count++;
  return count;
}
