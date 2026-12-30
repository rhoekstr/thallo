/* Saving. No words: the button glows when it worked and shakes when it did not. */
import{clamp}from'../engine/math.js';
import{rgb,tokens}from'../engine/color.js';
import{loopLength}from'../engine/motion.js';
import{scene}from'../engine/scene.js';
import{ORDER,TIMING,SAVING}from'../engine/design.js';
import{paint}from'../draw/paint.js';
import{toSVG}from'../draw/svg.js';
import{A,$,art,lookOf}from'./state.js';
import{run,finished}from'./stage.js';
import{boxes,tile,sheet}from'./overview.js';
import{rove}from'./menus.js';

const say=(b,good,t)=>{$('say').textContent=t;b.classList.remove('good','bad');void b.offsetWidth;b.classList.add(good?'good':'bad')};
const need=b=>A.S.strokes.length||(say(b,0,'Draw something first'),0);
/* the piece as it is now, as close as the camera is, but with every round grown */
const whole=f=>{const w=art.clientWidth,h=art.clientHeight,sc=scene(run(),w,h);return f(run({P:sc.N,...A.cam}),w,h)};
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
 const film=file.type.startsWith('video'),view=$(film?'film':'shot'),what=film?'video':'picture',how=`Your ${what}. ${tap?'Tap to share or save it.':'Press and hold it to save.'}`;
 URL.revokeObjectURL(view.src);view.src=URL.createObjectURL(file);shown={b,file,tap,view};$('film').hidden=!film;$('shot').hidden=film;
 view.setAttribute(film?'aria-label':'alt',how);$('pic').hidden=false;view.focus();$('say').textContent=tap?`Ready. Tap the ${what} to share or save it`:`Press and hold the ${what} to save it`}
function close(){if(!shown)return;$('pic').hidden=true;$('film').pause();shown.b.focus({preventScroll:true});shown=null}
$('pic').addEventListener('click',e=>{if(e.target===shown?.view&&shown.tap)share(shown.b,shown.file);else close()});
addEventListener('keydown',e=>{if(!shown)return;if(e.key==='Escape'){e.stopImmediatePropagation();close()}else if(e.key==='Enter'||e.key===' '){e.preventDefault();shown.view.click()}else if(e.key==='Tab')e.preventDefault()},true);

/* small, medium or large, remembered from last time */
const KEY='thallo:size';let size=1;try{const v=localStorage.getItem(KEY);if(v in SAVING.photo)size=+v}catch{}
const mark=()=>$('size').querySelectorAll('button').forEach(b=>b.setAttribute('aria-checked',+b.dataset.v===size));mark();rove($('size'));
$('size').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;size=+b.dataset.v;mark();try{localStorage.setItem(KEY,size)}catch{}});

/* ---------- Still pictures */
/* what is on screen, on a canvas whose long side is this many pixels. The all-styles view saves the whole sheet */
function still(long){const c=document.createElement('canvas'),x=c.getContext('2d');
 if(A.all){const w=art.clientWidth,h=art.clientHeight,d=long/Math.max(w,h),px=boxes(w,h,true)[0].w*d/w,pics=ORDER.map(m=>{const q=document.createElement('canvas');tile(q,m,w,h,px);return q});c.width=Math.round(w*d);c.height=Math.round(h*d);sheet(x,w,h,d,0,0,i=>pics[i],true)}
 else whole((r,w,h)=>{const d=long/Math.max(w,h);c.width=Math.round(w*d);c.height=Math.round(h*d);paint(x,r,w,h,d,{c:null})});
 return c}
/* one at a time, or a double tap opens a second share sheet behind the first */
let quick=false;
async function once(b,name,make){if(quick||!need(b))return;quick=true;try{const x=await make();if(x)await store(b,name,x);else say(b,0,'That was too large')}finally{quick=false}}
$('svg').addEventListener('click',e=>once(e.currentTarget,'thallo.svg',()=>new Blob([whole(toSVG)],{type:'image/svg+xml'})));
$('jpg').addEventListener('click',e=>once(e.currentTarget,'thallo.jpg',()=>new Promise(r=>still(SAVING.photo[size]).toBlob(r,'image/jpeg',.94))));
$('pix').addEventListener('click',e=>job(e.currentTarget,'Making the picture','The picture could not be made',async()=>{
 const{GIFEncoder,quantize,applyPalette}=await import('../vendor/gifenc.js'),c=still(SAVING.stillGif[size]),pix=c.getContext('2d').getImageData(0,0,c.width,c.height).data,pal=withGround(quantize(pix,256,{format:'rgb565'}),A.S),gif=GIFEncoder();
 gif.writeFrame(applyPalette(pix,pal,'rgb565'),c.width,c.height,{palette:pal});gif.finish();return['thallo-still.gif',new Blob([gif.bytes()],{type:'image/gif'})]}));

/* ---------- Animations: one full loop of the finished piece moving, so they play forever without a jump */
/* one job at a time. Its button fills as it goes */
let making=false;
const progress=(b,part)=>{b.style.setProperty('--p',Math.round(part*100));return new Promise(r=>setTimeout(r))};
async function job(b,start,sorry,work){
 if(making||!need(b))return;making=true;b.classList.add('busy');await progress(b,0);$('say').textContent=start;
 try{const[name,blob]=await work(b);b.classList.remove('busy');await store(b,name,blob)}catch(err){console.error(err);say(b,0,sorry)}finally{making=false;b.classList.remove('busy')}}
/* the background is a flat color, so it has to be exact */
function withGround(pal,S){const g0=rgb(tokens(S)[0]).map(v=>Math.round(v*255));let near=0,bd=1e9;pal.forEach((q,i)=>{const v=(q[0]-g0[0])**2+(q[1]-g0[1])**2+(q[2]-g0[2])**2;if(v<bd){bd=v;near=i}});pal[near]=g0;return pal}
/* the look as it is now, so changes made while it works do not get in. A drawing too straight for edge of edges blooms instead, and has to loop like a bloom */
function looped(){const w=art.clientWidth,h=art.clientHeight,S={...JSON.parse(lookOf(A.S)),strokes:A.S.strokes,id:A.S.id};
 if(S.mode==='edges'&&!scene({S,P:0},w,h).edges){S.size={...S.size,bloom:S.size.edges};S.tw={...S.tw,bloom:S.tw.edges};S.mode='bloom'}return{S,w,h,cam:A.cam,loop:loopLength(S)}}
/* draws any frame of the loop on a canvas. Overlapping copies can swap places over a turn, so the last few frames melt into the start */
function reel({S,w,h,cam,loop},c,d,count,fade){
 const x=c.getContext('2d',{willReadFrequently:true}),layer={c:null},shot=z=>paint(x,finished({S,live:null,z,...cam},w,h),w,h,d,layer),turns=['kaleido','shrink','branches'].includes(S.mode),under=document.createElement('canvas');under.width=c.width;under.height=c.height;
 return i=>{const at=loop*i/count,late=turns?(i-(count-fade))/fade:0;shot(at);if(late<=0)return;
  under.getContext('2d').drawImage(c,0,0);shot(at-loop);x.setTransform(1,0,0,1,0,0);x.globalCompositeOperation='source-over';x.globalAlpha=1-late;x.drawImage(under,0,0);x.globalAlpha=1}}

$('gif').addEventListener('click',e=>job(e.currentTarget,'Making the animation','The animation could not be made',async b=>{
 const{GIFEncoder,quantize,applyPalette}=await import('../vendor/gifenc.js'),piece=looped(),{S,w,h,loop}=piece,d=SAVING.gif[size]/Math.max(w,h),c=document.createElement('canvas');c.width=Math.round(w*d);c.height=Math.round(h*d);
 const x=c.getContext('2d',{willReadFrequently:true}),pix=()=>x.getImageData(0,0,c.width,c.height).data,frames=clamp(Math.round(loop/TIMING.roundsPerSecond*1000/60),24,200),draw=reel(piece,c,d,frames,10);
 /* colors: one shared set, taken from two moments in the loop */
 draw(0);const a=pix();draw(Math.round(frames*.37));const y=pix(),both=new Uint8ClampedArray(a.length+y.length);both.set(a);both.set(y,a.length);
 const map=withGround(quantize(both,S.by==='distance'||S.by==='both'||S.pen==='fill'?160:96,{format:'rgb565'}).slice(0,255),S),CLEAR=map.length,pal=[...map,[0,0,0]],gif=GIFEncoder();let prevI=null;
 for(let i=0;i<frames;i++){draw(i);const idx=applyPalette(pix(),map,'rgb565');let out=idx;
  if(prevI){out=new Uint8Array(idx.length);for(let k=0;k<idx.length;k++)out[k]=idx[k]===prevI[k]?CLEAR:idx[k]}
  prevI=idx;gif.writeFrame(out,c.width,c.height,{palette:i?undefined:pal,delay:60,repeat:0,transparent:!!i,transparentIndex:CLEAR,dispose:1});await progress(b,(i+1)/frames)}
 gif.finish();return['thallo.gif',new Blob([gif.bytes()],{type:'image/gif'})]}));

$('dance').addEventListener('click',e=>job(e.currentTarget,'Making the animation','The animation could not be made',async()=>{
 const{toMovingSVG}=await import('../draw/moving.js'),{S,w,h,cam}=looped();return['thallo-moving.svg',new Blob([toMovingSVG(S,w,h,cam)],{type:'image/svg+xml'})]}));

/* MP4: the browser's own H.264 encoder does the work, 60 frames a second, whole loops until at least 8 seconds are full */
const RATE=60;let CODECS=[['avc1.640034','quality'],['avc1.42e034','realtime'],['avc1.42e034','quality'],['avc1.42e028','realtime']]; /* best first. Safari only keeps up with the second */
const setting=([codec,latencyMode],width,height)=>({codec,latencyMode,width,height,bitrate:width*height*5,framerate:RATE,avc:{format:'avc'}});
const claims=how=>typeof VideoEncoder==='undefined'?false:VideoEncoder.isConfigSupported(how).then(r=>r.supported,()=>false);
Promise.all(CODECS.map(k=>claims(setting(k,884,1920)))).then(yes=>{$('mp4').hidden=!yes.some(Boolean)}); /* a browser that cannot make video does not offer it */
/* encodes every frame, or gives up if the encoder says nothing for 3 seconds */
async function encode(how,c,draw,total,b){
 const frames=[];let setup,color,broken,heard=performance.now(),seen=heard,last=-1;
 const enc=new VideoEncoder({error:x=>{broken=x},output:(chunk,meta)=>{heard=performance.now();const data=new Uint8Array(chunk.byteLength);chunk.copyTo(data);if(chunk.timestamp<last)broken=new Error('frames out of order');last=chunk.timestamp;frames.push({data,key:chunk.type==='key'});
  const info=meta?.decoderConfig;if(info?.description){const v=info.description;setup=ArrayBuffer.isView(v)?new Uint8Array(v.buffer.slice(v.byteOffset,v.byteOffset+v.byteLength)):new Uint8Array(v.slice(0));color=info.colorSpace}}});
 /* time spent in another app does not count as silence */
 const check=()=>{const now=performance.now();if(now-seen>1000)heard=now;seen=now;if(broken)throw broken;if(now-heard>3000)throw new Error('the encoder stopped')};
 try{enc.configure(how);
  for(let i=0;i<total;i++){draw(i);const f=new VideoFrame(c,{timestamp:Math.round(i*1e6/RATE),duration:Math.round(1e6/RATE)});enc.encode(f,{keyFrame:i%120===0});f.close();
   do{await progress(b,(i+1)/total);check()}while(enc.encodeQueueSize>12)}
  let done=false;enc.flush().then(()=>{done=true},x=>{broken=x});heard=performance.now();while(!done){await progress(b,1);check()}
 }finally{if(enc.state!=='closed')enc.close()}
 if(frames.length!==total||!setup)throw new Error('frames went missing');
 return{frames,setup,color}}
$('mp4').addEventListener('click',e=>job(e.currentTarget,'Making the video','The video could not be made',async b=>{
 const{mp4}=await import('../draw/mp4.js'),piece=looped(),{w,h,loop}=piece,seconds=loop/TIMING.roundsPerSecond,count=Math.max(RATE,Math.round(seconds*RATE)),total=count*Math.max(1,Math.ceil(8/seconds)),even=v=>Math.round(v/2)*2;
 /* the chosen size, or the largest this browser can do */
 for(let i=size;i>=0;i--){const d=SAVING.video[i]/Math.max(w,h),c=document.createElement('canvas');c.width=even(w*d);c.height=even(h*d);
  const draw=reel({...piece,w:c.width/d,h:c.height/d},c,d,count,36); /* video needs even sides, so the picture may reach a pixel further than the screen */
  for(const codec of[...CODECS]){const how=setting(codec,c.width,c.height);if(!await claims(how))continue;
   /* Safari says yes to the best setting, gives back a few frames at most, and stops. A setting that fails is not tried again */
   try{return['thallo.mp4',new Blob([mp4({width:c.width,height:c.height,rate:RATE,...await encode(how,c,i=>draw(i%count),total,b)})],{type:'video/mp4'})]}catch(err){console.warn(codec,err);CODECS=CODECS.filter(k=>k!==codec)}}}
 throw new Error('no video encoder')}));
