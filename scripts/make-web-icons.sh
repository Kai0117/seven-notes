#!/bin/sh
# Web 版のアイコン（ホーム画面に追加したときの絵）を作る：
# 紙の色の地に、上の縁から朱のしおり紐が1本だけ垂れる。
# 紐は開いている枚の紐と同じ形（端を山形に切り欠く）。
# 512 はマスク用（丸く切り抜かれる端末）にも使うので、紐の先は真ん中寄りに収めてある。
# 使い方: sh scripts/make-web-icons.sh   （rsvg-convert が要る： brew install librsvg）
set -eu
cd "$(dirname "$0")/../web/icons"

svg='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 180 180">
  <rect width="180" height="180" fill="#f5f3ee"/>
  <polygon points="104,0 132,0 132,124 118,111 104,124" fill="#d2553a"/>
</svg>'

for size in 180 192 512; do
  printf '%s' "$svg" | rsvg-convert -w "$size" -h "$size" -o "icon-$size.png"
  echo "書き出しました: web/icons/icon-$size.png"
done
