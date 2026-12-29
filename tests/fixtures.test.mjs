/* Every scene in fixtures/scenes.json, within the tolerance in docs/ENGINE.md. Run: node --test tests/*.mjs */
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {scene} from '../web/engine/scene.js';
import {sketch} from '../web/engine/sketch.js';
import {period,loopLength} from '../web/engine/motion.js';

const F=JSON.parse(fs.readFileSync(new URL('../fixtures/scenes.json',import.meta.url)));
const TURN=Math.PI*2; /* rotations are in radians, and a full turn apart is the same */
const near=(got,want,what,floor=.01)=>assert.ok(Math.abs(got-want)<=Math.max(floor,Math.abs(want)*1e-4),`${what}: got ${got}, want ${want}`);
const angle=(got,want,what)=>{const d=((got-want)%TURN+TURN)%TURN;assert.ok(Math.min(d,TURN-d)<=.0002,`${what}: got ${got}, want ${want}`)};
const list=(got,want,what,floor)=>want.forEach((v,i)=>near(got[i],v,`${what}[${i}]`,floor));
const channels=c=>[1,3,5].map(i=>parseInt(c.slice(i,i+2),16));
const color=(got,want,what)=>channels(want).forEach((v,i)=>assert.ok(Math.abs(channels(got)[i]-v)<=1,`${what}: got ${got}, want ${want}`));
const total=(a,f)=>a.reduce((s,c)=>s+f(c),0);

const lookFor=s=>({strokes:F.strokes,mode:s.mode,n:s.copies,size:F.defaults.size,tw:F.defaults.tw,theme:F.theme,ground:F.ground,rain:'full',pen:'mid',by:s.colorBy,mix:s.mix});

test('sketch',()=>{
 const k=sketch(F.strokes),w=F.sketch;
 near(k.R,w.radius,'radius',1e-4);near(k.tip,w.tipAngle,'tip angle',2e-4);near(k.half,w.half,'half',1e-4);
 list(k.T,w.tip,'tip',1e-4);list(k.B,w.base,'base',1e-4);list(k.M,w.middle,'middle',1e-4);
 assert.equal(k.all,w.path);assert.deepEqual(k.lines.map(l=>l.length),w.linePointCounts);
});

const check={
 copies(sc,c){
  const a=sc.put,floor=.01*c.count;assert.equal(a.length,c.count,'count');
  near(total(a,q=>q.x),c.sum.x,'sum x',floor);near(total(a,q=>q.y),c.sum.y,'sum y',floor);near(total(a,q=>q.s),c.sum.scale,'sum scale',floor);
  for(const w of c.sample){const q=a[w.i],at=`copy ${w.i} `;near(q.x,w.x,at+'x');near(q.y,w.y,at+'y');near(q.s,w.scale,at+'scale');angle(q.r,w.rotation,at+'rotation');
   assert.equal(q.f,w.flip,at+'flip');near(q.a,w.alpha,at+'alpha');near(q.lw*q.s,w.lineWidth,at+'line width');color(q.c,w.color,at+'color')}
 },
 curves(sc,c){
  const a=sc.curves,pts=a.flatMap(q=>q.L.flat()),floor=.01*c.points;assert.equal(a.length,c.count,'count');assert.equal(pts.length,c.points,'points');
  near(total(pts,p=>p[0]),c.sum[0],'sum x',floor);near(total(pts,p=>p[1]),c.sum[1],'sum y',floor);
  for(const w of c.sample){const q=a[w.i],at=`curve ${w.i} `;list(q.L[0][0],w.first,at+'first');list(q.L[0].at(-1),w.last,at+'last');near(q.s,w.scale,at+'scale');near(q.lw,w.lineWidth,at+'line width');near(q.a,w.alpha,at+'alpha');color(q.c,w.color,at+'color')}
 },
 segments(sc,c){
  const a=sc.edges.segs;assert.equal(a.length,c.count,'count');near(sc.lw,c.lineWidth,'line width');
  c.sum.forEach((v,j)=>near(total(a,s=>s[j]),v,`sum ${j}`,.01*c.count));angle(sc.edges.spin?.a||0,c.turn,'turn');
  for(const w of c.sample){const s=a[w.i],at=`segment ${w.i} `;list(s,w.p,at);assert.equal(s[4],w.side,at+'side');assert.equal(s[5],w.part,at+'part');color(sc.col(s),w.color,at+'color')}
 }
};

for(const s of F.scenes)test(`${s.mode} ${s.width}x${s.height} ${s.copies} by ${s.colorBy}${s.zoom?' up close':''}`,async t=>{
 const S=lookFor(s);near(period(S),s.period,'period',1e-4);near(loopLength(S),s.loop,'loop',1e-4);
 for(const c of s.cases)await t.test(c.name,()=>{
  const sc=scene({S,P:c.progress,z:c.z,zoom:s.zoom},s.width,s.height);
  if(c.name==='grown')assert.equal(sc.N,s.rounds,'rounds');check[c.kind](sc,c)});
});
