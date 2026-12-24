/* Start: bring back the last drawing, then keep up with the size of the screen. */
import{A,art,load}from'./state.js';
import{ask,begin,settle}from'./stage.js';
import{note,strip,forgetThumbs}from'./history.js';
import{layGrid}from'./overview.js';
import{sync,place,dockSide}from'./menus.js';
import'./labels.js';
import'./touch.js';
import'./save.js';

dockSide();
const H=load();
if(H){A.H=H;const e=H.line[H.i];A.S={...JSON.parse(e.l),strokes:H.shapes[e.id].strokes,id:e.id}}else note(1);
sync();if(A.S.strokes.length)begin(1.6);
new ResizeObserver(()=>{dockSide();forgetThumbs();place();layGrid();A.lift||A.grow?ask():settle();if(A.open==='hist')strip()}).observe(art);
