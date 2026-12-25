/* The files people save: an animated SVG has to be sound and end where it starts, and an MP4 has to say the right things about itself. */
import test from 'node:test';
import assert from 'node:assert/strict';
import {toMovingSVG} from '../web/draw/moving.js';
import {mp4} from '../web/draw/mp4.js';
import {base,ORDER,STARTS,SAVING} from '../web/engine/design.js';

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
