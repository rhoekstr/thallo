/* The screen: growth, motion, and a few quiet marks that never get saved. */
import{TAU,clamp}from'../engine/math.js';
import{tokens}from'../engine/color.js';
import{pos}from'../engine/motion.js';
import{scene}from'../engine/scene.js';
import{HINT,TIMING}from'../engine/design.js';
import{paint}from'../draw/paint.js';
import{A,$,art,ctx,still}from'./state.js';
import{note,joinSteps}from'./history.js';
import{goHome,glide}from'./camera.js';
import{overview}from'./overview.js';

/* what the engine needs to draw this moment, with anything changed by over */
export const run=over=>({S:A.S,live:A.live,P:A.P,z:A.z,...over});
/* the same, fully grown */
export const finished=(over,w,h)=>{const r=run({...over,P:1e6}),sc=scene(r,w,h);return sc?{...r,P:sc.N}:r};
export const measure=()=>{const sc=scene(run(),art.clientWidth,art.clientHeight);if(sc)A.N=sc.N};

export const knobAt=(w,h)=>{const U=Math.min(w,h)/2,r=U*(.22+.6*pos(A.S))*A.dialK,a=-Math.PI/2+A.S.tw[A.S.mode]*TAU;return[Math.cos(a)*r+A.dialX,Math.sin(a)*r+A.dialY]};
const knob=$('knob'); /* lies over the ring's handle, so a keyboard and a screen reader can reach it. Fingers go through it to the canvas */
function marks(w,h,d,now){
 const{S,live,lift,dialX,dialY}=A,t=tokens(S),U=Math.min(w,h)/2,ink=t[6]===t[4]?t[5]:t[6];ctx.setTransform(d,0,0,d,w*d/2,h*d/2);ctx.lineCap='round';ctx.strokeStyle=ctx.fillStyle=ink;
 const dot=(x,y,r,a)=>{ctx.globalAlpha=a;ctx.beginPath();ctx.arc(x,y,r,0,TAU);ctx.fill()};
 if(!S.strokes.length&&!live){ /* nothing drawn yet: a ghost finger shows how */
  const c=still.matches?.8:(now/TIMING.hint)%1,q=clamp(c/.6,0,1),a=still.matches?.4:.42*clamp((1-c)/.2,0,1),m=Math.max(1,Math.round(q*60));
  dot(0,0,4,.5);ctx.globalAlpha=a;ctx.lineWidth=3;ctx.setLineDash([1,9]);ctx.beginPath();HINT.slice(0,m+1).forEach((p,i)=>ctx[i?'lineTo':'moveTo'](p[0]*U,p[1]*U));ctx.stroke();ctx.setLineDash([]);
  const p=HINT[m];dot(p[0]*U,p[1]*U,15,a*.6)}
 else if(live||lift){dot(0,0,3.5,.5);if(lift&&!live){ctx.globalAlpha=.6;ctx.lineWidth=2;ctx.beginPath();ctx.arc(0,0,11,-Math.PI/2,-Math.PI/2+TAU*clamp((now-lift)/TIMING.pause,0,1));ctx.stroke()}}
 if(A.open==='rep'&&S.strokes.length){const[x,y]=knobAt(w,h),R=Math.hypot(x-dialX,y-dialY),a=Math.atan2(y-dialY,x-dialX);ctx.globalAlpha=.55;ctx.lineWidth=1.5;ctx.setLineDash([2,6]);ctx.beginPath();ctx.moveTo(dialX,dialY);ctx.lineTo(x,y);if(S.mode!=='edges')ctx.arc(dialX,dialY,R,a,a+TAU);ctx.stroke();ctx.setLineDash([]);
  knob.style.transform=`translate(${w/2+x}px,${h/2+y-A.bleed}px)`;const size=Math.round(pos(S)*100);knob.setAttribute('aria-valuenow',size);knob.setAttribute('aria-valuetext',`Size ${size}%`+(S.mode==='edges'?'':`, twist ${Math.round(S.tw[S.mode]*360)}°`));
  ctx.fillStyle=t[0];dot(x,y,17,.75);ctx.globalAlpha=1;ctx.lineWidth=2.5;ctx.beginPath();ctx.arc(x,y,17,0,TAU);ctx.stroke();ctx.fillStyle=ink;dot(x,y,5,1)}
 ctx.globalAlpha=1}

let raf=0;
export const ask=()=>{raf||(raf=requestAnimationFrame(frame))};
function frame(now){raf=0;const w=art.clientWidth,h=art.clientHeight,d=Math.min(2,devicePixelRatio||1);if(!w||!h)return;
 if(art.width!==Math.round(w*d)||art.height!==Math.round(h*d)){art.width=Math.round(w*d);art.height=Math.round(h*d)}
 if(A.all)return overview(now,w,h,d);
 if(A.lift&&!A.live&&now-A.lift>=TIMING.pause){A.lift=0;begin(1)}
 if(A.grow){A.P+=Math.min(50,now-A.prev)/(A.P<1?A.grow*TIMING.firstRoundSlower:A.grow);if(A.P>=A.N){A.P=A.N;A.grow=0;A.rest=now;quiet()}}
 const drawn=A.S.strokes.length,calm=drawn&&!A.grow&&!A.lift&&!A.live,go=calm&&A.H.move&&now-A.rest>TIMING.rest?1:0,dt=Math.min(.05,(now-A.prev)/1000||0);
 if(calm){A.vel+=clamp(go-A.vel,-dt*1.4,dt*.7);A.z+=dt*TIMING.roundsPerSecond*A.vel}
 A.prev=now;glide(now);const sc=paint(ctx,run(A.cam),w,h,d);if(sc)A.N=sc.N;marks(w,h,d,now);
 if(A.grow||A.lift||A.back||(calm&&(A.H.move||A.vel>0))||(!drawn&&!A.live&&!still.matches))ask()}

export const quiet=()=>{document.body.classList.toggle('pen',!!A.live);document.body.classList.toggle('quiet',!!A.grow&&!A.open)};
/* grow from the drawing outward, one round at a time */
export function begin(speed){
 if(!A.S.strokes.length){ask();return}note(1);joinSteps();
 if(A.all){A.lift=A.grow=0;A.P=A.N;A.all.todo=9;ask();return}
 A.lift=0;A.P=0;A.z=A.vel=0;goHome();measure();
 if(still.matches){A.P=A.N;A.grow=0;A.rest=performance.now()}else{A.grow=clamp(TIMING.growth/A.N,TIMING.roundMin,TIMING.roundMax)/speed;A.prev=performance.now()}quiet();ask()}
/* show a change at once, without growing again */
export const settle=()=>{measure();if(A.all)A.all.todo=9;if(!A.grow&&!A.live)A.P=A.N;A.rest||=performance.now();A.prev=performance.now();ask()};
