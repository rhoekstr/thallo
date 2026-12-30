/* Filled, a nearly straight line has nothing inside to fill. It is drawn as a thin line instead, and everything else still fills. */
import test from 'node:test';
import assert from 'node:assert/strict';
import {scene} from '../web/engine/scene.js';
import {toSVG} from '../web/draw/svg.js';
import {ORDER,STARTS,base} from '../web/engine/design.js';

const arc=(bulge,back)=>{const p=Array.from({length:41},(_,i)=>{const t=i/40;return[.05+.5*t,-.1-.2*t-bulge*4*t*(1-t)]});return back?[...p,...p.slice(0,-1).reverse()]:p};
const look=(strokes,mode,pen)=>({...structuredClone(base),strokes,id:1,mode,pen});
const draw=(strokes,mode,pen)=>toSVG({S:look(strokes,mode,pen),P:1e3,z:0},390,844);

for(const mode of ORDER)test(mode,()=>{
 for(const strokes of[[arc(0)],[arc(.013)],[arc(0,true)],[arc(0),arc(.01).map(([x,y])=>[-x,y])]]){
  const sc=scene({S:look(strokes,mode,'fill'),P:1e3},390,844),line=scene({S:look(strokes,mode,'thin'),P:1e3},390,844);
  if(sc.edges)continue; /* edge of edges makes its own shape, which fills */
  assert.equal(sc.fill,false);const all=line.put||line.curves;let met=0;for(const a of sc.put||sc.curves){const b=all.find(q=>q.s===a.s);if(b){met++;assert.equal(a.lw,b.lw)}}assert.ok(met)} /* a filled bloom has more rounds, so match by size */
 for(const strokes of[[arc(.05)],[arc(0),arc(.2)],[[[.2,.1]]],...STARTS])assert.equal(scene({S:look(strokes,mode,'fill'),P:1e3},390,844).fill,true);
 assert.notEqual(draw([arc(.05)],mode,'fill'),draw([arc(.05)],mode,'thin'))});
