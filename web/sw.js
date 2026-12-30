/* Offline use. Keeps a copy of every file the app needs and answers from it, so Thallo opens with no connection.
   A new version is fetched whole in the background and takes over the next time the app is opened, so two versions never mix.
   The next two lines are written by tools/stamp.mjs. Run it after changing anything in web/. */
const VERSION='87789e0b55';
const FILES=["./","app/camera.js","app/history.js","app/icons.js","app/labels.js","app/main.js","app/menus.js","app/overview.js","app/save.js","app/stage.js","app/state.js","app/touch.js","draw/moving.js","draw/mp4.js","draw/paint.js","draw/svg.js","engine/color.js","engine/design.js","engine/math.js","engine/motion.js","engine/scene.js","engine/shuffle.js","engine/sketch.js","engine/styles.js","icons/icon-180.png","icons/icon-192.png","icons/icon-512.png","icons/icon-maskable-512.png","icons/icon.svg","manifest.webmanifest","shared/design.json","shared/starters.json","style.css","vendor/gifenc.js"];

const CACHE='thallo-'+VERSION;
self.addEventListener('install',e=>e.waitUntil(caches.open(CACHE).then(c=>c.addAll(FILES.map(f=>new Request(f,{cache:'reload'}))))));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k.startsWith('thallo-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{const r=e.request;if(r.method!=='GET'||new URL(r.url).origin!==location.origin)return;
 e.respondWith(caches.open(CACHE).then(async c=>await c.match(new URL(r.url).pathname.endsWith('/index.html')?'./':r,{ignoreSearch:true})||fetch(r)))});
