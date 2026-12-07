// 電波がなくても開けるように、アプリ本体を端末に取っておく。
// つながっているときは毎回新しい版を取りに行き、取れなかったときだけ取っておいた版を使う
// （古い版と新しい版のファイルが混ざらないように）。
// メモの中身はここでは扱わない（localStorage にある）。

const CACHE = "seven-notes-v5";
const FILES = [
  "./",
  "./index.html",
  "./style.css",
  "./app.js",
  "./count.js",
  "./note.js",
  "./manifest.webmanifest",
  "./icons/icon-180.png",
  "./icons/icon-192.png",
  "./icons/icon-512.png",
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) => cache.addAll(FILES))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET" || new URL(request.url).origin !== self.location.origin) return;

  event.respondWith(
    fetch(request)
      .then((response) => {
        if (response.ok) {
          const copy = response.clone();
          event.waitUntil(caches.open(CACHE).then((cache) => cache.put(request, copy)));
        }
        return response;
      })
      .catch(async () => {
        const cached = await caches.match(request, { ignoreSearch: true });
        if (cached) return cached;
        if (request.mode === "navigate") {
          const page = await caches.match("./index.html");
          if (page) return page;
        }
        return Response.error();
      }),
  );
});
