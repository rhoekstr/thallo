/* The rules the web app has to keep: a current offline list, no outside requests, an engine with no browser calls, and files that all load. */
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {stamped} from '../tools/stamp.mjs';
import {scene} from '../web/engine/scene.js';
import {base,ORDER,STARTS} from '../web/engine/design.js';

const WEB=new URL('../web/',import.meta.url),read=f=>fs.readFileSync(new URL(f,WEB),'utf8');
const code=fs.readdirSync(WEB,{recursive:true}).filter(f=>/\.(js|html|css|json|webmanifest)$/.test(f)&&!f.startsWith('vendor'));

test('offline list is current (if not, run node tools/stamp.mjs)',()=>assert.equal(read('sw.js'),stamped()));
test('nothing points outside the app, but for the links on its awryLabs page',()=>{for(const f of code)assert.deepEqual((read(f).match(/https?:\/\/[^\s"'`)]+/g)||[]).filter(u=>!['http://www.w3.org/2000/svg','https://schema.org','https://awrylabs.com/','https://awrylabs.com/thallo/privacy/'].includes(u)&&!u.startsWith('https://thallo.awrylabs.com/')),[],f)});
test('the engine makes no browser calls',()=>{for(const f of code.filter(f=>f.startsWith('engine')))assert.doesNotMatch(read(f),/\b(document|window|localStorage|performance|navigator|requestAnimationFrame|matchMedia)\b/,f)});
test('growth starts exactly on the drawing',()=>{for(const mode of ORDER)for(const strokes of STARTS){
 const [w,h]=[390,844],sc=scene({S:{...base,strokes,mode},P:0,z:0},w,h);
 if(sc.put){const seen=sc.put.filter(c=>c.a>0),c=seen[0];assert.equal(seen.length,1,mode);for(const[got,want]of[[c.x,0],[c.y,0],[c.s,w/2],[c.r,0]])assert.ok(Math.abs(got-want)<1e-9,mode)}
 else if(sc.curves){assert.equal(sc.curves.length,1,mode);sc.curves[0].L.forEach((l,j)=>l.forEach((p,i)=>{for(const d of[0,1])assert.ok(Math.abs(p[d]-sc.k.lines[j][i][d]*w/2)<1e-9,mode)}))}
 else assert.equal(sc.edges.raw,1,mode)}}); /* edges shows the raw drawing at first */
test('the bloom fades its largest round out before dropping it',()=>{for(const strokes of STARTS)for(const pen of['mid','fill']){
 const at=z=>{const all=scene({S:{...base,strokes,mode:'bloom',pen},P:1e3,z},390,844).put,top=Math.max(...all.map(c=>c.s));return all.filter(c=>c.s===top).map(c=>c.a)};
 assert.ok(at(0).every(a=>a===1));assert.ok(at(.5).every(a=>Math.abs(a-.5)<1e-9));assert.ok(at(.9999).every(a=>a<.001));assert.ok(at(1).every(a=>a===1))}});
/* There is no browser here, so files that need one stop at the first thing they ask it for. By then every file has been read and every import matched up. */
for(const f of code.filter(f=>f.endsWith('.js')))test(`${f} loads`,()=>import(new URL(f,WEB)).then(()=>{},e=>assert.match(e.message,/^(matchMedia|self) is not defined$/)));
