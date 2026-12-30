/* Steps, undo and redo, and the strip of pictures. */
import{HISTORY}from'../engine/design.js';
import{paint}from'../draw/paint.js';
import{A,$,art,lookOf,save}from'./state.js';
import{ask,settle,finished}from'./stage.js';
import{leave}from'./overview.js';
import{goHome}from'./camera.js';
import{sync,tools,place,look,rove}from'./menus.js';

let timer;
export function keep(){const{H,S}=A,used=new Set(H.line.map(e=>e.id));for(const k in H.shapes)if(!used.has(+k)&&+k!==S.id)delete H.shapes[k];save();tools()}
/* record the current look as a step: at once, or after a short wait while something is being dragged */
export function note(now){clearTimeout(timer);const go=()=>{const{H,S}=A;
  if(H.shapes[S.id]?.strokes!==S.strokes){S.id=H.next++;H.shapes[S.id]={strokes:S.strokes,looks:[]}}
  const l=lookOf(S),e=H.line[H.i],own=H.shapes[S.id];if(e&&e.id===S.id&&e.l===l)return;
  H.line=[...H.line.slice(0,H.i+1),{id:S.id,l}];const cut=Math.max(0,H.line.length-HISTORY.steps);H.line=H.line.slice(cut);if(A.from!==null)A.from=Math.max(-1,A.from-cut);H.i=H.line.length-1;if(!own.looks.includes(l)){own.looks.push(l);if(own.looks.length>HISTORY.looks)own.looks.shift()}keep();if(A.open==='hist')strip()};
 now?go():timer=setTimeout(go,350)}
/* once a drawing grows, all its lines count as one step */
export function joinSteps(){if(A.from===null)return;const{H}=A,e=H.line[H.i];H.line=[...H.line.slice(0,A.from+1),e];H.i=A.from+1;A.from=null;keep();if(A.open==='hist')strip()}
export function step(d){if(A.live)return;note(1);const{H}=A,i=H.i+d,e=H.line[i];if(!e)return;H.i=i;const was=A.S;A.S={...JSON.parse(e.l),strokes:H.shapes[e.id].strokes,id:e.id};A.grow=0;if(A.S.id!==was.id||A.S.mode!==was.mode)goHome();
 if(A.all&&!A.S.strokes.length)leave();
 if(A.from!==null&&i>A.from&&A.S.strokes.length){A.P=0;A.z=A.vel=0;A.lift=performance.now()}else{A.from=null;A.lift=0}
 sync();if(A.lift)ask();else settle();keep();if(A.open==='hist')strip()}

const thumbs=new Map();let job=0;
export const forgetThumbs=()=>thumbs.clear();
function thumb(c,id,l){const m=Math.min(art.clientWidth,art.clientHeight),S={...JSON.parse(l),strokes:A.H.shapes[id].strokes,id};c.width=c.height=136;paint(c.getContext('2d'),finished({S,live:null,z:0,bolder:2.4},m,m),m,m,136/m,{c:null})}
export function strip(){ /* one small picture for each look tried on this drawing, oldest first */
 const{S,H}=A,box=$('strip'),looks=S.strokes.length&&A.from===null?H.shapes[S.id]?.looks||[]:[],now=lookOf(S),mine=++job,todo=[];box.hidden=!looks.length;
 const held=[...box.children].indexOf(document.activeElement);
 box.replaceChildren(...looks.map((l,i)=>{const b=document.createElement('button'),k=S.id+l;let c=thumbs.get(k);if(!c){c=document.createElement('canvas');thumbs.set(k,c);todo.push([c,S.id,l])}b.append(c);b.setAttribute('role','radio');b.setAttribute('aria-label','Picture '+(i+1));b.setAttribute('aria-checked',l===now);b.addEventListener('click',()=>look(JSON.parse(l)));return b}));
 if(held>=0)box.children[held]?.focus({preventScroll:true});rove(box);
 box.querySelector('[aria-checked=true]')?.scrollIntoView({inline:'nearest',block:'nearest'});place();
 const next=()=>{const t=todo.pop();if(!t)return;if(mine!==job||!A.H.shapes[t[1]]){for(const u of[t,...todo])thumbs.delete(u[1]+u[2]);return}thumb(...t);setTimeout(next)};setTimeout(next);
 if(thumbs.size>240)for(const k of[...thumbs.keys()].slice(0,80))thumbs.delete(k)}
