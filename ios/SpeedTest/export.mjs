/* Writes the scenes the speed test draws, straight from the web engine, to SpeedTest/Data/.
   Run: node ios/SpeedTest/export.mjs
   Each scene is a few moments of motion, 1/60 s apart. The test plays them back and forth, so it times drawing alone and no math. */
import fs from 'node:fs';
import {scene} from '../../web/engine/scene.js';
import {base,STARTS} from '../../web/engine/design.js';
const W=402,H=874,FRAMES=12,OUT=new URL('./SpeedTest/Data/',import.meta.url);
/* three long loops, about as much as anyone draws before it turns to mush */
const busy=Array.from({length:3},(_,j)=>Array.from({length:60},(_,i)=>{const t=i/59,a=t*9+j*2.1,r=.18+.1*j+.12*Math.sin(t*17+j);return[.1*j+r*Math.cos(a),-.35+r*Math.sin(a)]}));
const look=(mode,o={},size)=>({...base,rain:'full',strokes:STARTS[0],mode,...o,size:{...base.size,...(size===undefined?{}:{[mode]:size})}});
const LIST=[
 ['plan','Shrinking copies',look('shrink')],
 ['plan','Branches',look('branches')],
 ['plan','Infinite disk',look('disk')],
 ['plan','Kaleidoscope, filled, color by distance',look('kaleido',{pen:'fill',by:'distance'})],
 ['worst','Rotate and grow, busy',look('bloom',{strokes:busy,n:12,pen:'bold'},0)],
 ['worst','Kaleidoscope, busy',look('kaleido',{strokes:busy,n:12},0)],
 ['worst','Kaleidoscope, small, filled, by distance',look('kaleido',{n:12,pen:'fill',by:'distance'},0)],
 ['worst','Shrinking copies, busy',look('shrink',{strokes:busy,n:4},.5)],
 ['worst','Infinite disk, busy',look('disk',{strokes:busy},1)],
 ['worst','Edge of edges, busy',look('edges',{strokes:busy,n:6},.75)],
];
const chunks=[];let at=0;
const put=a=>{const b=Buffer.from(a.buffer,a.byteOffset,a.byteLength),o=at;chunks.push(b);at+=b.length;return o};
const color=(c,a=1)=>(parseInt(c.slice(1,3),16)|parseInt(c.slice(3,5),16)<<8|parseInt(c.slice(5,7),16)<<16|Math.round(a*255)<<24)>>>0;
/* records of floats with one packed color at the end */
const pack=rows=>{const n=rows[0]?.length||1,f=new Float32Array(rows.length*n),u=new Uint32Array(f.buffer);rows.forEach((r,i)=>r.forEach((v,j)=>{if(j===n-1)u[i*n+j]=v;else f[i*n+j]=v}));return f};
/* lines: x, y, width, color for every point. Width 0 on a point means no line leads to it */
const pointRows=(lines)=>lines.flatMap(({pts,lw,c})=>pts.map((p,i)=>[p[0],p[1],i?lw:0,c]));
const scenes=LIST.map(([set,name,S])=>{
 const N=scene({S,P:1e6,z:0},W,H).N,out={set,name,frames:[]};
 for(let i=0;i<FRAMES;i++){const sc=scene({S,P:N,z:.3+i*.45/60},W,H);
  if(!i)Object.assign(out,{ground:color(sc.t[0]),fill:!!sc.fill,far:!!sc.far,reach:sc.cor,all:sc.k.all,body:sc.k.body,veins:sc.k.veins,lines:sc.k.lines.map(l=>({closed:!!l.closed,points:l}))});
  const f=out.far?{gradient:sc.grad.map(g=>color(g[1]))}:{};
  if(sc.put){out.kind='copies';f.count=sc.put.length;f.offset=put(pack(sc.put.map(c=>[c.x,c.y,c.s,c.r,c.f,c.lw,c.a,color(c.c,c.a)])))}
  else if(sc.curves){out.kind='lines';const r=pointRows(sc.curves.flatMap(c=>c.L.map(l=>({pts:l,lw:c.lw,c:color(c.c,c.a)}))));f.count=r.length;f.offset=put(pack(r))}
  else{out.kind='lines';if(!i){const runs=[];let p=null;const key=s=>S.by==='copy'?s[4]:s[5];for(const s of sc.edges.segs){const e=p?.pts.at(-1);if(!p||p.k!==key(s)||e[0]!==s[0]||e[1]!==s[1])runs.push(p={k:key(s),pts:[[s[0],s[1]]],lw:sc.lw,c:color(sc.col(s))});p.pts.push([s[2],s[3]])}
    const r=pointRows(runs);out.still={count:r.length,offset:put(pack(r))}}
   const q=sc.edges.spin;f.count=out.still.count;f.offset=out.still.offset;f.spin=[q?.x||0,q?.y||0,q?.a||0]}
  out.frames.push(f)}
 console.log(name.padEnd(44),out.kind,out.frames[0].count);return out});
fs.mkdirSync(OUT,{recursive:true});fs.writeFileSync(new URL('scenes.bin',OUT),Buffer.concat(chunks));fs.writeFileSync(new URL('scenes.json',OUT),JSON.stringify({width:W,height:H,scenes}));
console.log((at/1e6).toFixed(1)+' MB');
