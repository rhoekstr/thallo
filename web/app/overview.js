/* Every style at once. Each tile is a small copy of the whole screen, so picking one simply zooms the camera into it.
   A.all: e runs from 0 (all the tiles) to 1 (one tile fills the screen); to is where e is heading; at is the tile the camera is on;
   todo counts tiles to redraw. */
import{clamp,lerp}from'../engine/math.js';
import{tokens,mixc}from'../engine/color.js';
import{ORDER,NAME,TIMING}from'../engine/design.js';
import{paint}from'../draw/paint.js';
import{A,$,art,ctx,still}from'./state.js';
import{ask,begin,finished}from'./stage.js';
import{note}from'./history.js';
import{sync}from'./menus.js';
import{HOME,toward}from'./camera.js';

const tiles=[],small={c:null};let big=null;
/* w and h are the canvas. On screen, the tiles keep to the part of it that Safari's bars leave clear */
export function boxes(w,h,bare){const e=bare?0:A.bleed,H=h-2*e,g=8,pad=10,[left,right,top,foot]=['left','right','top','foot'].map(k=>!bare&&A.clear[k]||pad),s=Math.min((w-left-right-2*g)/3/w,(H-foot-top-2*g)/3/h),a=w*s,b=h*s,x=left+(w-left-right-3*a-2*g)/2,y=e+top+(H-foot-top-3*b-2*g)/2;return ORDER.map((m,i)=>({m,x:x+i%3*(a+g),y:y+Math.floor(i/3)*(b+g),w:a,h:b}))}
/* one style on its own small canvas, with lines twice as heavy so they read */
export function tile(c,mode,w,h,px){c.width=Math.round(w*px);c.height=Math.round(h*px);paint(c.getContext('2d'),finished({S:{...A.S,mode},live:null,bolder:2},w,h),w,h,px,small)}
const ground=e=>{const t=tokens(A.S);return mixc(t[0],t[1],1-e)};
/* draw the tiles as the camera sees them at zoom e */
export function sheet(x,w,h,d,e,at,pic,bare){
 const B=boxes(w,h,bare),f=B[at],K=w/f.w,k=K**e,X=f.x*(K-k)/(K-1),Y=f.y*(K-k)/(K-1);x.setTransform(1,0,0,1,0,0);x.globalAlpha=1;x.globalCompositeOperation='source-over';x.fillStyle=ground(e);x.fillRect(0,0,x.canvas.width,x.canvas.height);x.setTransform(d,0,0,d,0,0);
 B.forEach((b,i)=>{const q=[(b.x-f.x)*k+X,(b.y-f.y)*k+Y,b.w*k,b.h*k],c=pic(i);if(!c||q[0]>w||q[1]>h||q[0]+q[2]<0||q[1]+q[3]<0)return;x.save();x.beginPath();x.roundRect(...q,14*k*(1-e));x.clip();x.drawImage(c,...q);x.restore()})}

export function overview(now,w,h,d){
 const all=A.all,dt=Math.min(.05,(now-A.prev)/1000||0),dir=Math.sign(all.to-all.e);A.prev=now;A.vel+=clamp((A.H.move?1:0)-A.vel,-dt*1.4,dt*1.4);A.z+=dt*TIMING.roundsPerSecond*A.vel;
 if(dir){all.e=still.matches?all.to:clamp(all.e+dir*dt/.5,0,1);if(!all.e){A.cam=HOME;layGrid()}}const e=all.e*all.e*(3-2*all.e),px=boxes(w,h)[0].w*d/w;
 const turns=A.vel>0?(dir?1:3):Math.min(all.todo,3);for(let i=0;i<turns;i++){const j=all.next=(all.next+1)%9;tiles[j]||=document.createElement('canvas');tile(tiles[j],ORDER[j],w,h,px);all.todo--}
 if(e>0){big||=document.createElement('canvas');if(big.width!==art.width||big.height!==art.height){big.width=art.width;big.height=art.height}const r=finished({bolder:lerp(2,1,e),...toward(A.cam,e)},w,h);A.P=A.N=r.P;paint(big.getContext('2d'),r,w,h,d)}
 document.body.style.background=ground(e); /* so the strip behind the status bar matches */
 sheet(ctx,w,h,d,e,all.at,i=>e>0&&i===all.at?big:tiles[i]);
 if(all.e===1&&all.to===1){leave();A.rest=-1e9;sync()}ask()}
export const leave=()=>{A.all=null;document.body.style.background='';document.body.classList.remove('all')};
/* pull back to all nine */
export function lookAll(){
 if(!A.S.strokes.length)return sync();
 if(A.lift||A.grow)begin(1);A.lift=A.grow=0;A.back=null;A.P=A.N;A.all={e:1,to:0,at:ORDER.indexOf(A.S.mode),next:-1,todo:9};
 const w=art.clientWidth,h=art.clientHeight,d=Math.min(2,devicePixelRatio||1),px=boxes(w,h)[0].w*d/w;ORDER.forEach((m,i)=>{tiles[i]||=document.createElement('canvas');tile(tiles[i],m,w,h,px)});
 document.body.classList.add('all');A.prev=performance.now();sync()}
/* fly into one style */
export function flyInto(mode){
 if(A.all){if($('grid').contains(document.activeElement))$('many').focus({preventScroll:true});if(mode!==A.S.mode)A.cam=HOME;A.all.at=ORDER.indexOf(mode);A.all.to=1;A.S={...A.S,mode};sync();note(1)}
 sync()}
export function layGrid(){if(!A.all)return;const B=boxes(art.clientWidth,art.clientHeight),box=$('grid');if(!box.children.length)box.innerHTML=ORDER.map(m=>`<button data-v="${m}" aria-label="${NAME[m]}"></button>`).join('');B.forEach((b,i)=>{const q=box.children[i];Object.assign(q.style,{left:b.x+'px',top:b.y-A.bleed+'px',width:b.w+'px',height:b.h+'px'});q.setAttribute('aria-current',b.m===A.S.mode)});box.style.visibility=A.all.to||A.all.e?'hidden':''}
