/* The files people save: an animated SVG has to be sound and end where it starts, and an MP4 has to say the right things about itself. */
import test from 'node:test';
import assert from 'node:assert/strict';
import {toMovingSVG} from '../web/draw/moving.js';
import {toSVG} from '../web/draw/svg.js';
import {mp4} from '../web/draw/mp4.js';
import {scene} from '../web/engine/scene.js';
import {base,COPIES,ORDER,STARTS,SAVING} from '../web/engine/design.js';

for(const mode of ORDER)test(`animated SVG: ${mode}`,()=>{for(const by of['round','copy','both','distance'])for(const pen of['mid','fill']){
 const s=toMovingSVG({...base,strokes:STARTS[1],mode,by,pen},390,844),what=`${mode} ${by} ${pen}`;
 assert.doesNotMatch(s,/NaN|undefined|Infinity|null|<script/,what);assert.ok(s.length<7e6,`${what} is ${s.length} long`);assert.match(s,/repeatCount="indefinite"/,what);
 /* every tag is closed, in order */
 const open=[];for(const[,end,name,self]of s.matchAll(/<(\/?)([a-zA-Z]+)[^>]*?(\/?)>/g))if(end)assert.equal(open.pop(),name,what);else if(!self)open.push(name);assert.deepEqual(open,[],what);
 /* everything it points at is there */
 const ids=new Set([...s.matchAll(/ id="([^"]+)"/g)].map(m=>m[1]));for(const[,id]of s.matchAll(/(?:href="|url\()#([^")]+)/g))assert.ok(ids.has(id),`${what} needs ${id}`);
 /* every part repeats a whole number of times in the longest one, so the loop has no jump */
 const times=new Set([...s.matchAll(/ dur="([\d.]+)s"/g)].map(m=>+m[1])),long=Math.max(...times);for(const t of times)assert.ok(Math.abs(long/t-Math.round(long/t))<1e-3,`${what}: ${t} does not fit in ${long}`)}});

test('MP4 wrapper',()=>{
 const frames=[[9,9,9],[8],[7,7]].map((d,i)=>({data:Uint8Array.from(d),key:i===0})),f=mp4({width:640,height:1280,rate:60,frames,setup:Uint8Array.from([1,2,3]),color:{primaries:'bt709',transfer:'bt709',matrix:'bt709',fullRange:false}}),v=new DataView(f.buffer),find=n=>{const s=String.fromCharCode(...f);return s.indexOf(n)-4};
 let at=0;const top=[];while(at<f.length){top.push(String.fromCharCode(...f.slice(at+4,at+8)));at+=v.getUint32(at)}
 assert.deepEqual(top,['ftyp','moov','mdat']);assert.equal(at,f.length);
 /* the address in the file leads to the first frame */
 assert.deepEqual([...f.slice(v.getUint32(find('stco')+16))],[9,9,9,8,7,7]);
 assert.equal(v.getUint32(find('mvhd')+20),60);assert.equal(v.getUint32(find('mvhd')+24),3);
 assert.deepEqual([v.getUint16(find('avc1mp4')<0?0:find('avcC')-54),v.getUint16(find('avcC')-52)],[640,1280])});

test('three sizes for each kind, small to large',()=>{for(const[k,v]of Object.entries(SAVING)){assert.equal(v.length,3,k);assert.ok(v[0]<v[1]&&v[1]<v[2],k)}});

/* up close, a style with thousands of copies must not write out the ones off the page */
for(const mode of ORDER)test(`moving SVG of ${mode} up close shows the camera's part and stays small`,()=>{const svg=toMovingSVG({...base,mode,strokes:STARTS[0]},800,500,{zoom:4,x:-500,y:120});
 assert.match(svg,/viewBox="25 -92.5 200 125" width="800" height="500"/);assert.ok(svg.length<8e6,`${svg.length} characters`);assert.doesNotMatch(svg,/NaN|undefined|Infinity/)});

/* Follows every link in the file, as it stands at the start, down to the drawings, in the order they are laid down */
function laidDown(svg,ink='fill'){
 const root={kids:[],at:{}},open=[root],ids={};
 for(const[,end,name,rest,self]of svg.matchAll(/<(\/?)([a-zA-Z]+)([^>]*?)(\/?)>/g)){if(end){open.pop();continue}
  const at=Object.fromEntries([...rest.matchAll(/([\w-]+)="([^"]*)"/g)].map(m=>[m[1],m[2]])),e={name,at,kids:[]};open.at(-1).kids.push(e);if(at.id)ids[at.id]=e;if(!self)open.push(e)}
 const times=([a,b,c,d,e,f],[A,B,C,D,E,F])=>[a*A+c*B,b*A+d*B,a*C+c*D,b*C+d*D,a*E+c*F+e,b*E+d*F+f],out=[];
 const one=(kind,v)=>{const[x,y=kind==='scale'?x:0]=v.trim().split(/[ ,]+/).map(Number),r=x*Math.PI/180;return kind==='translate'?[1,0,0,1,x,y]:kind==='scale'?[x,0,0,y,0,0]:[Math.cos(r),Math.sin(r),-Math.sin(r),Math.cos(r),0,0]};
 const walk=(e,m,color,line)=>{let own=[...(e.at.transform||'').matchAll(/(\w+)\(([^)]*)\)/g)].reduce((a,t)=>times(a,one(t[1],t[2])),[1,0,0,1,0,0]);
  for(const k of e.kids)if(k.name==='animateTransform'){const v=one(k.at.type,k.at.values.split(';')[0]);own=k.at.additive?times(own,v):v}
  m=times(m,own);color=e.at[ink]&&e.at[ink]!=='none'?e.at[ink]:color;line=e.at['stroke-width']??line;
  if(e.name==='use'){const id=e.at.href.slice(1);if(id==='s')out.push({x:m[4],y:m[5],s:Math.hypot(m[0],m[1]),c:color,lw:+line});else walk(ids[id],m,color,line)}
  else for(const k of e.kids)if(e.name!=='defs'||k.name==='mask')walk(k,m,color,line)}; /* when color follows distance, the copies are in a mask */
 walk(root,[1,0,0,1,0,0]);return out}

/* copies overlap, so the file has to lay them down in the same order as the screen */
const matches=(got,want,what)=>{assert.equal(got.length,want.length,what);
 want.forEach((c,i)=>{const g=got[i];assert.ok(Math.hypot(g.x-c.x,g.y-c.y)<.05&&Math.abs(g.s-c.s)<.001*c.s+.001,`${what}: copy ${i} is at ${g.x},${g.y}, not ${c.x},${c.y}`);assert.equal(g.c,c.c,`${what}: color of copy ${i}`);assert.ok(Math.abs(g.lw/c.lw-1)<.006,`${what}: line of copy ${i} is ${g.lw}, not ${c.lw}`)})};
for(const mode of['shrink','branches']){
 test(`animated SVG of ${mode} stacks its copies like the screen`,()=>{for(const by of['round','copy','both'])for(const n of[3,8]){
  const S={...base,strokes:STARTS[1],mode,by,n,pen:'fill'};matches(laidDown(toMovingSVG(S,800,500)),scene({S,P:1e3,z:1e-7,every:()=>true},800,500).put,`${mode} ${by} ${n}`)}});
 test(`still SVG of ${mode} is the screen, copy by copy`,()=>{let i=0;for(const by of['round','copy','both','distance'])for(const n of COPIES)for(const z of[0,.37,2.6]){i++;
  const pen=['fill','mid','thin'][i%3],mix=['one','two','blend'][i%2+(i%5>2)],S={...base,strokes:STARTS[i%STARTS.length],mode,by,n,pen,mix,size:{...base.size,[mode]:i*.37%1},tw:{...base.tw,[mode]:i*.61%1}},run={S,P:1e3,z,...(i%4?{}:{zoom:5,x:200,y:-90})};
  matches(laidDown(toSVG(run,800,500),pen==='fill'?'fill':'stroke'),scene({...run,every:()=>true},800,500).put,`${mode} ${by} ${n} ${pen} z=${z}`)}})}
