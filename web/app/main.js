/* Start: bring back the last drawing, then keep up with the size of the screen. */
import{A,art,load}from'./state.js';
import{ask,begin,settle}from'./stage.js';
import{note,strip,forgetThumbs}from'./history.js';
import{layGrid}from'./overview.js';
import{sync,place,dockSide}from'./menus.js';
import{aim}from'./camera.js';
import'./labels.js';
import'./touch.js';
import'./save.js';

dockSide();
const H=load();
if(H){A.H=H;const e=H.line[H.i];A.S={...JSON.parse(e.l),strokes:H.shapes[e.id].strokes,id:e.id}}else note(1);
sync();if(A.S.strokes.length)begin(1.6);
const ro=new ResizeObserver(()=>{dockSide();A.back||aim(A.cam,A.cam.zoom);forgetThumbs();place();layGrid();A.lift||A.grow?ask():settle();if(A.open==='hist')strip()});
ro.observe(art);ro.observe(document.documentElement);

/* Offline: keep a copy of the app. Skipped on localhost, where it would hide edits. To test it, open 127.0.0.1 instead */
if('serviceWorker'in navigator&&location.hostname!=='localhost')navigator.serviceWorker.register('./sw.js').catch(()=>{});
