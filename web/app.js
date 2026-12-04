// 七枚（Web 版）
//
// メモは最初から7枚。中身はこの端末のブラウザの中（localStorage）にだけ保存し、
// どこにも送らない。
//
// 日本語入力で大事なこと：変換中の文字（下線付きの未確定文字）がある間は、
// 本文の欄に値を書き込まない。iPhone の Safari では、変換中に値を書き換えると
// その後の入力が欄に届かなくなる。そこで本文の欄はメモごとに1つずつ（7つ）持ち、
// 切り替えは「見せる欄を替えて、フォーカスを移す」だけで行う。フォーカスが移ると
// 変換中の文字はその欄で確定する。

import { silhouette } from "./silhouette.js";

const COUNT = 7;
const STORAGE_KEY = "seven-notes:v1";
const SAVE_DELAY = 400; // 打つのを止めてから保存するまで（ミリ秒）
const LONG_PRESS = 450; // 長押しとみなすまで（ミリ秒）

const writing = document.getElementById("writing");
const shelf = document.getElementById("shelf");
const notice = document.getElementById("notice");
const noticeText = document.getElementById("notice-text");
const noticeUndo = document.getElementById("notice-undo");
const sheet = document.getElementById("sheet");
const sheetTitle = document.getElementById("sheet-title");
const sheetPreview = document.getElementById("sheet-preview");
const sheetCopy = document.getElementById("sheet-copy");
const sheetClear = document.getElementById("sheet-clear");

// ---- 中身と保存 -------------------------------------------------------------

const state = load();
/** メモごとの本文の欄。カーソル位置も欄ごとに残る */
const editors = [];
/** メモごとのスクロール位置（隠した欄は位置を忘れるので、ここで覚えておく） */
const scrolls = Array(COUNT).fill(0);
let composing = false;
let saveTimer = 0;
/** まだ保存していない変更があるか */
let dirty = false;

function load() {
  const empty = { notes: Array(COUNT).fill(""), selected: 0 };
  try {
    const data = JSON.parse(localStorage.getItem(STORAGE_KEY) ?? "null");
    if (!data || !Array.isArray(data.notes)) return empty;
    return {
      notes: Array.from({ length: COUNT }, (_, i) =>
        typeof data.notes[i] === "string" ? data.notes[i] : "",
      ),
      selected: Number.isInteger(data.selected) && data.selected >= 0 && data.selected < COUNT
        ? data.selected
        : 0,
    };
  } catch {
    return empty;
  }
}

/**
 * 保存する。変更がないときは書かない（別のタブで開いたままの古い中身で、
 * 新しい中身を上書きしてしまわないように）。
 */
function saveNow() {
  clearTimeout(saveTimer);
  saveTimer = 0;
  if (!dirty) return;
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
    dirty = false;
  } catch {
    showNotice("保存できませんでした");
  }
}

function scheduleSave() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(saveNow, SAVE_DELAY);
}

function setText(index, text) {
  if (state.notes[index] === text) return;
  state.notes[index] = text;
  dirty = true;
  renderPage(index);
  scheduleSave();
}

/** 別のタブなどで保存された中身を取り込む（こちらに保存前の変更があるときは、こちらを優先） */
function syncFromStorage() {
  if (dirty) return;
  const saved = load();
  for (let index = 0; index < COUNT; index++) {
    if (saved.notes[index] === state.notes[index]) continue;
    state.notes[index] = saved.notes[index];
    replaceText(index, saved.notes[index]);
    renderPage(index);
  }
}

// ---- 本文 -------------------------------------------------------------------

function buildEditors() {
  for (let index = 0; index < COUNT; index++) {
    const area = document.createElement("textarea");
    area.className = "editor";
    area.setAttribute("aria-label", `${index + 1}枚目の本文`);
    area.value = state.notes[index];
    area.addEventListener("compositionstart", () => {
      composing = true;
    });
    area.addEventListener("compositionend", () => {
      composing = false;
      setText(index, area.value);
    });
    area.addEventListener("input", () => setText(index, area.value));
    writing.insertBefore(area, notice);
    editors.push(area);
  }
}

/** いま開いているメモの欄 */
function currentEditor() {
  return editors[state.selected];
}

/** 欄の中身を書き換える。変換中の欄には書き込まない（先にフォーカスを外して確定させる） */
function replaceText(index, text) {
  const area = editors[index];
  if (composing && document.activeElement === area) area.blur();
  area.value = text;
}

// ---- 操作 -------------------------------------------------------------------

/**
 * 紙に指が触れた瞬間に呼ぶ。変換中なら、ここで一度フォーカスを外して確定させる。
 * iPhone では、変換中のままフォーカスを別の欄へ移すと、確定の処理があとから届いて
 * フォーカスが外れてしまう。指が離れるまでの間に確定を済ませておき、
 * 離れたとき（select）にあらためてフォーカスを移す。
 */
let keepKeyboard = false;
function beginPress() {
  const current = currentEditor();
  keepKeyboard = document.activeElement === current;
  if (composing && keepKeyboard) current.blur();
}

/** 切り替える。開いているメモをもう一度タップしたら、書き始められるようにする */
function select(index) {
  const current = currentEditor();
  const next = editors[index];
  const hadFocus = keepKeyboard || document.activeElement === current;
  keepKeyboard = false;
  if (index === state.selected) {
    next.focus();
    return;
  }
  setText(state.selected, current.value);
  scrolls[state.selected] = current.scrollTop;
  state.selected = index;
  dirty = true;
  next.dataset.open = "";
  next.scrollTop = scrolls[index];
  if (hadFocus) next.focus({ preventScroll: true });
  delete current.dataset.open;
  renderSelection();
  saveNow();
}

async function copy(index) {
  const text = state.notes[index];
  try {
    await navigator.clipboard.writeText(text);
  } catch {
    // 古いブラウザ向けの予備の方法
    const area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.position = "fixed";
    area.style.opacity = "0";
    document.body.append(area);
    area.select();
    area.setSelectionRange(0, text.length);
    document.execCommand("copy");
    area.remove();
  }
  showNotice("コピーしました");
}

function clear(index) {
  const old = state.notes[index];
  state.notes[index] = "";
  dirty = true;
  replaceText(index, "");
  renderPage(index);
  saveNow();
  showNotice(`${index + 1}枚目を消しました`, () => restore(index, old));
}

function restore(index, text) {
  state.notes[index] = text;
  dirty = true;
  replaceText(index, text);
  renderPage(index);
  saveNow();
  hideNotice();
}

// ---- 下の棚 -----------------------------------------------------------------

const pages = [];
let columns = 40;

function buildShelf() {
  for (let index = 0; index < COUNT; index++) {
    const page = document.createElement("button");
    page.type = "button";
    page.className = "page";
    const paper = document.createElement("span");
    paper.className = "paper";
    page.append(paper);
    attachPress(page, index);
    pages.push(page);
    shelf.append(page);
  }
}

function renderPage(index) {
  const text = state.notes[index];
  const lines = silhouette(text, columns).map((row) => {
    const line = document.createElement("i");
    if (row === null) line.className = "gap";
    else line.style.width = `max(4px, ${(row * 100).toFixed(1)}%)`;
    return line;
  });
  pages[index].firstChild.replaceChildren(...lines);
  pages[index].setAttribute(
    "aria-label",
    `${index + 1}枚目：${text.trim() === "" ? "白紙" : text.trim().slice(0, 40)}`,
  );
}

function renderSelection() {
  pages.forEach((page, index) => {
    page.setAttribute("aria-current", index === state.selected ? "true" : "false");
  });
}

/** 本文1行に入る幅（半角1・全角2で数える）を、いまの画面幅から測る */
function measureColumns() {
  const editor = currentEditor();
  const style = getComputedStyle(editor);
  const width = editor.clientWidth - parseFloat(style.paddingLeft) - parseFloat(style.paddingRight);
  const size = parseFloat(style.fontSize) || 17;
  return Math.max(10, Math.floor(width / size) * 2);
}

function renderShelf() {
  columns = measureColumns();
  for (let index = 0; index < COUNT; index++) renderPage(index);
  renderSelection();
}

/**
 * タップで切り替え、長押しでシートを開く。
 * タッチの既定の動きを止めて、本文からフォーカスが外れない（キーボードが閉じない）ようにする。
 */
function attachPress(page, index) {
  let timer = 0;
  let startX = 0;
  let startY = 0;
  let pressed = false;

  const start = (x, y) => {
    beginPress();
    pressed = true;
    startX = x;
    startY = y;
    clearTimeout(timer);
    timer = setTimeout(() => {
      pressed = false;
      openSheet(index);
    }, LONG_PRESS);
  };
  const move = (x, y) => {
    if (pressed && Math.hypot(x - startX, y - startY) > 10) cancel();
  };
  const end = () => {
    if (!pressed) return;
    cancel();
    select(index);
  };
  const cancel = () => {
    pressed = false;
    clearTimeout(timer);
  };

  page.addEventListener(
    "touchstart",
    (event) => {
      event.preventDefault();
      const touch = event.touches[0];
      start(touch.clientX, touch.clientY);
    },
    { passive: false },
  );
  page.addEventListener("touchmove", (event) => {
    const touch = event.touches[0];
    move(touch.clientX, touch.clientY);
  });
  page.addEventListener("touchend", (event) => {
    event.preventDefault();
    end();
  });
  page.addEventListener("touchcancel", cancel);

  // マウス（パソコンで開いたとき）
  page.addEventListener("mousedown", (event) => {
    event.preventDefault();
    start(event.clientX, event.clientY);
  });
  page.addEventListener("mousemove", (event) => move(event.clientX, event.clientY));
  page.addEventListener("mouseup", end);
  page.addEventListener("mouseleave", cancel);
  page.addEventListener("contextmenu", (event) => {
    event.preventDefault();
    cancel();
    openSheet(index);
  });

  // キーボード操作（Enter・スペース）
  page.addEventListener("keydown", (event) => {
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault();
      select(index);
    }
  });
}

// ---- 長押しのシート -----------------------------------------------------------

let sheetIndex = -1;

function openSheet(index) {
  // フォーカスを外すと変換中の文字が確定する。そのあとで中身を読む
  currentEditor().blur();
  setText(state.selected, currentEditor().value);
  sheetIndex = index;
  const text = state.notes[index];
  sheetTitle.textContent = `${index + 1}枚目`;
  sheetPreview.textContent = text === "" ? "白紙" : text.slice(0, 1200);
  sheetPreview.classList.toggle("empty", text === "");
  sheetCopy.disabled = text === "";
  sheetClear.disabled = text === "";
  sheet.hidden = false;
}

function closeSheet() {
  sheet.hidden = true;
  sheetIndex = -1;
}

sheet.addEventListener("click", (event) => {
  if (event.target.closest("[data-close]")) closeSheet();
});
sheetCopy.addEventListener("click", () => {
  const index = sheetIndex;
  closeSheet();
  copy(index);
});
sheetClear.addEventListener("click", () => {
  const index = sheetIndex;
  closeSheet();
  clear(index);
});
document.addEventListener("keydown", (event) => {
  if (event.key === "Escape" && !sheet.hidden) closeSheet();
});

// ---- お知らせ ---------------------------------------------------------------

let noticeTimer = 0;
let undoAction = null;

function showNotice(message, undo = null) {
  noticeText.textContent = message;
  undoAction = undo;
  noticeUndo.hidden = !undo;
  notice.hidden = false;
  clearTimeout(noticeTimer);
  noticeTimer = setTimeout(hideNotice, undo ? 5000 : 1500);
}

function hideNotice() {
  notice.hidden = true;
  undoAction = null;
  clearTimeout(noticeTimer);
}

// 元に戻すボタンも、本文からフォーカスを奪わないようにする
noticeUndo.addEventListener("mousedown", (event) => event.preventDefault());
noticeUndo.addEventListener("click", () => undoAction?.());

// ---- 画面の大きさ（キーボード） ------------------------------------------------

// iPhone の Safari では、キーボードが出ても画面の高さが変わらない。
// 見えている範囲（visualViewport）に合わせて、棚をキーボードのすぐ上に置く。
function fitToViewport() {
  const viewport = window.visualViewport;
  const height = viewport ? viewport.height : window.innerHeight;
  const top = viewport ? viewport.offsetTop : 0;
  const root = document.documentElement.style;
  root.setProperty("--app-height", `${height}px`);
  root.setProperty("--app-top", `${top}px`);
  const keyboardOpen = window.innerHeight - height > 120;
  root.setProperty("--bottom-inset", keyboardOpen ? "0px" : "env(safe-area-inset-bottom)");
}

window.visualViewport?.addEventListener("resize", fitToViewport);
window.visualViewport?.addEventListener("scroll", fitToViewport);
window.addEventListener("resize", () => {
  fitToViewport();
  renderShelf();
});

// ---- アプリを離れるとき ---------------------------------------------------------

document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden") {
    setText(state.selected, currentEditor().value);
    saveNow();
  } else {
    syncFromStorage();
  }
});
window.addEventListener("pagehide", saveNow);
window.addEventListener("pageshow", syncFromStorage);
window.addEventListener("storage", (event) => {
  if (event.key === STORAGE_KEY) syncFromStorage();
});

// ---- はじめ -----------------------------------------------------------------

buildEditors();
buildShelf();
currentEditor().dataset.open = "";
fitToViewport();
renderShelf();

// iPhone ではタップしないとキーボードが出ないので、パソコンのときだけ最初からカーソルを立てる
if (window.matchMedia("(pointer: fine)").matches) currentEditor().focus();

// 長く使わなくても消されにくくする（対応しているブラウザだけ）
navigator.storage?.persist?.().catch(() => {});

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("sw.js").catch(() => {});
}

