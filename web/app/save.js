/* Saving. No words: the button glows when it worked and shakes when it did not. */
import{clamp}from'../engine/math.js';
import{rgb,tokens}from'../engine/color.js';
import{loopLength}from'../engine/motion.js';
import{scene}from'../engine/scene.js';
import{ORDER,TIMING}from'../engine/design.js';
import{paint}from'../draw/paint.js';
import{toSVG}from'../draw/svg.js';
import{A,$,art,lookOf}from'./state.js';
import{run,finished}from'./stage.js';
import{boxes,tile,sheet}from'./overview.js';

const say=(b,good,t)=>{$('say').textContent=t;b.classList.remove('good','bad');void b.offsetWidth;b.classList.add(good?'good':'bad')};
const need=b=>A.S.strokes.length||(say(b,0,'Draw something first'),0);
/* the piece as it is now, but with every round grown */
const whole=f=>{const w=art.clientWidth,h=art.clientHeight,sc=scene(run(),w,h);return f(run({P:sc.N}),w,h)};
/* A phone gets the share sheet, which holds Save Image. A computer gets a download, since its share sheet has no way to save a file. */
const touchFirst=matchMedia('(pointer:coarse)');
async function store(b,name,blob){
 const file=new File([blob],name,{type:blob.type});
 if(touchFirst.matches&&navigator.canShare?.({files:[file]}))return share(b,file);
 if('download'in HTMLAnchorElement.prototype){const a=document.createElement('a');a.href=URL.createObjectURL(blob);a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(a.href),6e4);return say(b,1,'Saved '+name)}
 present(b,file,false)}
async function share(b,file){
 try{await navigator.share({files:[file]});close();say(b,1,'Shared '+file.name)}
 catch(e){if(e.name==='AbortError')$('say').textContent='Not saved';else present(b,file,e.name==='NotAllowedError')}} /* a slow GIF outlasts the tap that asked for it, and sharing needs a fresh one */
/* The picture on its own, full screen. A tap on it shares it, when that is possible. Pressing and holding saves it. A tap beside it, or Escape, closes it. */
let shown=null;
function present(b,file,tap){
 URL.revokeObjectURL($('shot').src);$('shot').src=URL.createObjectURL(file);shown={b,file,tap};
 $('shot').alt=tap?'Your picture. Tap to share or save it.':'Your picture. Press and hold it to save.';$('pic').hidden=false;$('shot').focus();$('say').textContent=tap?'Ready. Tap the picture to share or save it':'Press and hold the picture to save it'}
function close(){if(!shown)return;$('pic').hidden=true;shown.b.focus({preventScroll:true});shown=null}
$('pic').addEventListener('click',e=>{if(e.target===$('shot')&&shown?.tap)share(shown.b,shown.file);else close()});
addEventListener('keydown',e=>{if(!shown)return;if(e.key==='Escape'){e.stopImmediatePropagation();close()}else if(e.key==='Enter'||e.key===' '){e.preventDefault();$('shot').click()}else if(e.key==='Tab')e.preventDefault()},true);

$('svg').addEventListener('click',e=>{const b=e.currentTarget;if(need(b))store(b,'thallo.svg',new Blob([whole(toSVG)],{type:'image/svg+xml'}))});
$('jpg').addEventListener('click',e=>{const b=e.currentTarget;if(!need(b))return;const c=document.createElement('canvas');
 if(A.all){const w=art.clientWidth,h=art.clientHeight,d=clamp(2800/Math.max(w,h),1.5,4),px=boxes(w,h,true)[0].w*d/w,pics=ORDER.map(m=>{const q=document.createElement('canvas');tile(q,m,w,h,px);return q});c.width=Math.round(w*d);c.height=Math.round(h*d);sheet(c.getContext('2d'),w,h,d,0,0,i=>pics[i],true)}
 else whole((r,w,h)=>{const d=clamp(2800/Math.max(w,h),1.5,4);c.width=Math.round(w*d);c.height=Math.round(h*d);paint(c.getContext('2d'),r,w,h,d,{c:null})});
 c.toBlob(x=>x?store(b,'thallo.jpg',x):say(b,0,'That was too large'),'image/jpeg',.94)});

/* The GIF is one full loop of the finished piece moving, so it plays forever without a jump */
let making=false;
$('gif').addEventListener('click',async e=>{const b=e.currentTarget;if(making||!need(b))return;making=true;b.classList.add('busy');b.style.setProperty('--p',0);$('say').textContent='Making the animation';
 try{
  const{GIFEncoder,quantize,applyPalette}=await import('../vendor/gifenc.js');
  const w=art.clientWidth,h=art.clientHeight,d=Math.min(1.5,680/Math.max(w,h)),c=document.createElement('canvas'),x=c.getContext('2d',{willReadFrequently:true});c.width=Math.round(w*d);c.height=Math.round(h*d);
  const S={...JSON.parse(lookOf(A.S)),strokes:A.S.strokes,id:A.S.id},layer={c:null},loop=loopLength(S);
  const shot=z=>paint(x,finished({S,live:null,z},w,h),w,h,d,layer),pix=()=>x.getImageData(0,0,c.width,c.height).data,frames=clamp(Math.round(loop/TIMING.roundsPerSecond*1000/60),24,200);
  /* colors: one shared set, taken from two moments in the loop */
  shot(0);const a=pix();shot(loop*.37);const y=pix(),both=new Uint8ClampedArray(a.length+y.length);both.set(a);both.set(y,a.length);const pal=quantize(both,S.by==='distance'||S.by==='both'||S.pen==='fill'?160:96,{format:'rgb565'}).slice(0,255);
  const g0=rgb(tokens(S)[0]).map(v=>Math.round(v*255));let near=0,bd=1e9;pal.forEach((q,i)=>{const v=(q[0]-g0[0])**2+(q[1]-g0[1])**2+(q[2]-g0[2])**2;if(v<bd){bd=v;near=i}});pal[near]=g0;const CLEAR=pal.length;pal.push([0,0,0]);const map=pal.slice(0,CLEAR);
  const gif=GIFEncoder();let prevI=null;
  const turns=['kaleido','shrink','branches'].includes(S.mode),FADE=10,under=document.createElement('canvas');under.width=c.width;under.height=c.height;
  for(let i=0;i<frames;i++){const at=loop*i/frames,late=turns?(i-(frames-FADE))/FADE:0;
   if(late>0){shot(at);under.getContext('2d').drawImage(c,0,0);shot(at-loop);x.setTransform(1,0,0,1,0,0);x.globalCompositeOperation='source-over';x.globalAlpha=1-late;x.drawImage(under,0,0);x.globalAlpha=1}else shot(at); /* overlapping copies swap places over a turn, so the end melts into the start */
   const idx=applyPalette(pix(),map,'rgb565');let out=idx;
   if(prevI){out=new Uint8Array(idx.length);for(let k=0;k<idx.length;k++)out[k]=idx[k]===prevI[k]?CLEAR:idx[k]}
   prevI=idx;gif.writeFrame(out,c.width,c.height,{palette:i?undefined:pal,delay:60,repeat:0,transparent:!!i,transparentIndex:CLEAR,dispose:1});
   b.style.setProperty('--p',Math.round((i+1)/frames*100));await new Promise(r=>setTimeout(r))}
  gif.finish();b.classList.remove('busy');await store(b,'thallo.gif',new Blob([gif.bytes()],{type:'image/gif'}));
 }catch(err){console.error(err);say(b,0,'The animation could not be made')}finally{making=false;b.classList.remove('busy')}});
