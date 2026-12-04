// メモの「かたち」：各行がどれくらいの長さかを、0〜1 の割合で表したもの。
//
// 棚に並ぶ小さな紙は、文字そのものではなくこのかたちを描く。
// 買い物リストは短い線が並び、文章は長い線がぎっしり詰まる。
// ラベルを付けなくても、位置とかたちで何のメモか思い出せるようにするため。
// （iPhone アプリ版 Silhouette.swift と同じ計算）

/** 小さな紙に描ける行数 */
export const MAX_ROWS = 9;

/** 全角（日本語の文字や絵文字など、半角2文字分の幅）かどうか */
export function isWide(character) {
  const cp = character.codePointAt(0);
  return (
    (cp >= 0x1100 && cp <= 0x115f) || // ハングル字母
    (cp >= 0x2e80 && cp <= 0xa4cf) || // CJK 部首・記号・かな・漢字など
    (cp >= 0xac00 && cp <= 0xd7a3) || // ハングル音節
    (cp >= 0xf900 && cp <= 0xfaff) || // CJK 互換漢字
    (cp >= 0xfe30 && cp <= 0xfe4f) || // CJK 互換形
    (cp >= 0xff00 && cp <= 0xff60) || // 全角英数・記号
    (cp >= 0xffe0 && cp <= 0xffe6) || // 全角記号
    (cp >= 0x1f300 && cp <= 0x1faff) || // 絵文字
    (cp >= 0x20000 && cp <= 0x3fffd) // CJK 拡張
  );
}

/**
 * 上から順に、各行の長さ（0〜1）。null は空行。折り返しも1行として数える。
 * @param {string} text
 * @param {number} columns 本文1行に入る幅（半角1・全角2で数える）
 */
export function silhouette(text, columns, maxRows = MAX_ROWS) {
  const rows = [];
  let width = 0;

  const flushLine = () => {
    if (width === 0) {
      rows.push(null);
      return;
    }
    while (width > 0 && rows.length < maxRows) {
      const part = Math.min(width, columns);
      rows.push(part / columns);
      width -= part;
    }
    width = 0;
  };

  for (const character of text) {
    if (rows.length >= maxRows) break;
    if (character === "\n") {
      flushLine();
    } else {
      width += isWide(character) ? 2 : 1;
      // 折り返しが続く長い行は、その場で区切って先に進める
      while (width > columns && rows.length < maxRows) {
        rows.push(1);
        width -= columns;
      }
    }
  }
  if (rows.length < maxRows && width > 0) flushLine();

  // 末尾の空行は描かない
  rows.length = Math.min(rows.length, maxRows);
  while (rows.length > 0 && rows[rows.length - 1] === null) rows.pop();
  return rows;
}
