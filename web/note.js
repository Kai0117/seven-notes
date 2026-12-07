// 1枚のメモの中身（プレーンテキスト）と、画面のタイトル・本文の対応。
// 1行目がタイトル、2行目から下が本文。保存する形はこれまでどおり1つの文字列なので、
// 前からあるメモは1行目がそのままタイトルになり、全文をコピーしても形は変わらない。

/** 中身をタイトルと本文に分ける */
export function splitNote(text) {
  const at = text.indexOf("\n");
  if (at < 0) return { title: text, body: "" };
  return { title: text.slice(0, at), body: text.slice(at + 1) };
}

/** タイトルと本文を1つの中身にまとめる（本文が空ならタイトルだけ） */
export function joinNote(title, body) {
  return body === "" ? title : `${title}\n${body}`;
}
