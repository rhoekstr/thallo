/* Everything the interface remembers, in one place. The engine never reads this: it is handed what it needs. */
import{THEMES,base}from'../engine/design.js';

export const $=i=>document.getElementById(i);
export const still=matchMedia('(prefers-reduced-motion:reduce)');
export const art=$('art'),ctx=art.getContext('2d');

const LOOK=['mode','n','size','tw','theme','rain','ground','mix','by','pen'];
export const lookOf=o=>JSON.stringify(Object.fromEntries(LOOK.map(k=>[k,o[k]])));

const S={...structuredClone(base),id:0};
export const A={
 S,                /* the current look, its strokes, and which drawing it belongs to */
 H:{shapes:{0:{strokes:S.strokes,looks:[]}},line:[],i:-1,next:1,move:!still.matches}, /* every drawing (its lines and every look tried on it), the line of steps for undo and redo, and where we are on it */
 from:null,        /* the step before the drawing now being made */
 live:null,        /* the line under the finger */
 P:0,N:0,grow:0,   /* how many rounds have grown, how many there are, and ms per round (0 when resting) */
 lift:0,rest:0,    /* when the finger came up, and when the piece finished growing */
 z:0,vel:0,        /* how far the finished piece has moved, and its speed, easing in and out */
 cam:{zoom:1,x:0,y:0}, /* the camera, see camera.js */
 back:null,        /* its way back to the whole piece, while it lasts */
 prev:0,           /* time of the last frame */
 open:null,        /* the open menu */
 all:null,         /* the all-styles view, see overview.js */
 bleed:0,          /* how far the canvas runs past the top and bottom of the page, to sit under Safari's toolbar on a phone */
 side:false,       /* buttons down the left side instead of along the bottom: always the shorter side */
 clear:{left:0,right:0,top:0,foot:0}, /* the room the buttons and the title take from each edge */
 dialX:0,dialY:0,dialK:1   /* the ring moves and shrinks to stay clear of the open menu */
};

const KEY='thallo:v3';
const ok=h=>h&&Array.isArray(h.line)&&h.line[h.i]&&h.line.every(e=>h.shapes?.[e.id]&&THEMES[JSON.parse(e.l).theme]);
/* when storage is full, keep only the steps nearest this one, half as many each try */
export function save(){const{H}=A;for(let r=H.line.length;;r>>=1){const a=Math.max(0,H.i-r),line=H.line.slice(a,H.i+r+1),shapes=Object.fromEntries(line.map(e=>[e.id,H.shapes[e.id]]));try{return localStorage.setItem(KEY,JSON.stringify({...H,shapes,line,i:H.i-a}))}catch{if(!r)return}}}
export function load(){try{const h=JSON.parse(localStorage.getItem(KEY));return ok(h)?h:null}catch{return null}}
