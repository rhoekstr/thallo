/* The split engine against the frozen prototype itself: thousands of random looks, drawings and moments must match exactly.
   Color by copy and round came later, so it is left out here and checked by the fixtures.
   The bloom is changed on purpose: its largest round fades while it moves, where the prototype drops it all at once. Only that opacity is allowed to differ.
   Edge of edges draws a bloom when the drawing is too straight, so it is allowed there too.
   Still SVGs of shrink and branches are changed on purpose too: the prototype's stack their copies differently from the screen. saving.test.mjs checks those against the screen instead. */
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {scene} from '../web/engine/scene.js';
import {loopLength} from '../web/engine/motion.js';
import {toSVG} from '../web/draw/svg.js';
import {THEMES,ORDER,COPIES,STARTS,HINT,NAME,base} from '../web/engine/design.js';

const html=fs.readFileSync(new URL('../prototype/index.html',import.meta.url),'utf8');
const engine=html.slice(html.indexOf('const $='),html.indexOf('/* ---------- The screen: the art'));
const line=n=>html.match(new RegExp(`^const ${n}=.*$`,'m'))[0];
const old=new Function('matchMedia','document',`${engine}${line('HINT')}\n${line('NAME')}
return{THEMES,STARTS,HINT,NAME,base,loop:(s)=>{S=s;return loopLength()},
 run(s,l,p,m,b,w,h){S=s;live=l;P=p;z=m;bolder=b;N=0;const sc=scene(w,h);return sc&&{sc,N}},
 svg(s,p,m,w,h){S=s;live=null;P=p;z=m;bolder=1;return toSVG(w,h)}}`)(()=>({matches:false}),{});

let seed=7;const rnd=()=>{seed=seed+0x6D2B79F5|0;let t=Math.imul(seed^seed>>>15,1|seed);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296};
const any=a=>a[Math.floor(rnd()*a.length)],SCREENS=[[390,844],[844,390],[320,568],[820,1180],[1280,800]];
const scribble=()=>Array.from({length:1+Math.floor(rnd()*3)},()=>{let x=rnd()-.5,y=rnd()-.5;const o=[[x,y]],loop=rnd()<.4;for(let i=0;i<24;i++){x+=(rnd()-.5)*.2;y+=(rnd()-.5)*.2;o.push([+x.toFixed(3),+y.toFixed(3)])}if(loop)o.push([...o[0]]);return o});
const drawings=[...STARTS,...Array.from({length:8},scribble),[[[.2,.1]]]];
const random=mode=>({strokes:any(drawings),id:0,mode,n:any(COPIES),size:{...base.size,[mode]:rnd()<.3?base.size[mode]:rnd()},tw:{...base.tw,[mode]:rnd()<.3?base.tw[mode]:rnd()},
 theme:any(Object.keys(THEMES)),rain:any([true,false,'full']),ground:any(['dark','light']),mix:any(['one','two','blend']),by:any(['copy','round','distance']),pen:any(['thin','mid','bold','fill'])});
/* compare by text, which is exact for numbers and far quicker than a deep walk */
const text=sc=>JSON.stringify([sc.put,sc.curves,sc.edges&&[sc.edges.segs,sc.edges.n,sc.edges.raw,sc.edges.young,sc.edges.spin,sc.edges.segs.slice(0,200).map(sc.col)],sc.t,sc.far,sc.cor,sc.grad,sc.fill,sc.lw,sc.U,sc.k.all,sc.k.body,sc.k.veins]);
const unfaded=sc=>{for(const c of sc.put)c.a=1;return sc},plain=svg=>svg.replace(/ opacity="[\d.]+"/g,'');
const same=(a,b,what)=>{if(a!==b){let i=0;while(a[i]===b[i])i++;assert.fail(`${what} differs at ${i}: ${a.slice(i-40,i+60)} / ${b.slice(i-40,i+60)}`)}};

test('shared values',()=>{
 for(const k in old.THEMES)assert.deepEqual({...THEMES[k],l:THEMES[k].l??null},{...old.THEMES[k],l:old.THEMES[k].l??null});
 const{both,...names}=NAME;assert.equal(both,'Color by copy and round');assert.deepEqual(names,old.NAME);assert.deepEqual(base,old.base);
 /* The stored shapes were worked out on a Mac. Other machines round the last digit of a sine differently, so allow for that here. */
 const shape=(a,b,at)=>{if(typeof b==='number')return assert.ok(Math.abs(a-b)<=1e-12,`${at}: got ${a}, want ${b}`);assert.equal(a.length,b.length,at);b.forEach((v,i)=>shape(a[i],v,`${at}[${i}]`))};
 shape([STARTS,HINT],[old.STARTS,old.HINT],'shapes')});

for(const mode of ORDER)test(mode,()=>{
 for(let i=0;i<60;i++){
  const S=random(mode),[w,h]=any(SCREENS),full=old.run(S,null,1e6,0,1,w,h).N,live=rnd()<.1?scribble()[0]:null,bolder=any([1,1,2,2.4]);
  for(const[P,z]of[[0,0],[rnd()*full,0],[full,0],[full,rnd()*9]]){
   const a=old.run(S,live,P,z,bolder,w,h),b=scene({S,live,P,z,bolder},w,h),what=`${mode} #${i} P=${P} z=${z}`;
   assert.equal(b.N,a.N,what);same(text(z&&(mode==='bloom'||mode==='edges'&&b.put)?unfaded(b):b),text(a.sc),what)}
  assert.equal(loopLength(S),old.loop(S));
  if(i<12&&mode!=='shrink'&&mode!=='branches'){const z=i%2?rnd()*3:0;same(plain(toSVG({S,P:full,z},w,h)),old.svg(S,full,z,w,h),`${mode} svg #${i}`)}}
});
