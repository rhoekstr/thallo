/* Fingers: one draws, a tap grows it again, and two move the camera. The ring on screen sets size and twist, which opens and closes the petals. */
import{TAU,clamp,dist}from'../engine/math.js';
import{pos}from'../engine/motion.js';
import{A,$,art}from'./state.js';
import{ask,begin,quiet,measure,knobAt}from'./stage.js';
import{note,step}from'./history.js';
import{sync,show}from'./menus.js';
import{flyInto}from'./overview.js';
import{aim,goHome}from'./camera.js';

const touch=new Map(),half=()=>Math.min(art.clientWidth,art.clientHeight)/2,unit=e=>{const w=art.clientWidth,h=art.clientHeight,U=half();return[+((e.clientX-w/2)/U).toFixed(3),+((e.clientY+A.bleed-h/2)/U).toFixed(3)]};
let first=null,two=null,was=null,drag=false,shut=false,before=null,pinched=-1e9;
/* a line with more points than this is no longer the start of a pinch, so a palm or another finger cannot end it */
const UNDERWAY=11;
const twist=()=>A.S.tw[A.S.mode];
const tune=(size,tw)=>{const{S}=A;S.size={...S.size,[S.mode]:clamp(size,0,1)};if(S.mode!=='edges')S.tw={...S.tw,[S.mode]:((tw%1)+1)%1};A.grow=0;measure();A.P=A.N;quiet();ask();note()};
const startOver=()=>{A.P=0;A.z=A.vel=0};
/* whether there is a piece to look at closely */
const ready=()=>A.S.strokes.length&&!A.lift&&!A.live&&!A.all;
/* from the middle of the screen, in points */
const spot=e=>{const U=half();return unit(e).map(v=>v*U)};
const pair=()=>{const U=half(),[a,b]=[...touch.values()];return{d:Math.max(1,dist(a,b)*U),at:[(a[0]+b[0])/2*U,(a[1]+b[1])/2*U]}};
/* a line that had just begun when a second finger came down was half of a pinch, so whatever it cleared comes back */
const unline=()=>{if(A.live&&before){A.S.strokes=before.strokes;A.from=before.from;A.P=before.P;A.z=before.z;A.cam=before.cam}A.live=before=null;if(was&&!A.open)show(was);was=null};

art.addEventListener('pointerdown',e=>{if(e.button)return;e.preventDefault();if(A.all){if(A.open)show(A.open);return}if(A.live?.length>UNDERWAY)return;try{art.setPointerCapture(e.pointerId)}catch{}const q=unit(e);touch.set(e.pointerId,q);if(A.lift)A.lift=1e15; /* hold the pause while a finger is down */
 if(touch.size===2){unline();first=null;drag=shut=false;two=ready()?{...pair(),cam:A.cam}:{};quiet();ask();return}if(touch.size>2)return;
 if(A.open==='rep'&&A.S.strokes.length){const U=half(),k=knobAt(art.clientWidth,art.clientHeight);if(Math.hypot(q[0]*U-k[0],q[1]*U-k[1])<34){drag=true;$('knob').focus({preventScroll:true,focusVisible:false});return}}
 shut=!!A.open; /* a tap elsewhere only closes the menu, a drag closes it and draws, and a pinch leaves it open */
 was=null;first=q});
art.addEventListener('pointermove',e=>{if(!touch.has(e.pointerId))return;const q=unit(e);touch.set(e.pointerId,q);
 if(two){if(two.cam&&touch.size===2){const p=pair();aim(two.cam,two.cam.zoom*p.d/two.d,two.at,p.at)}return}
 const U=half();
 if(drag){const dx=q[0]-A.dialX/U,dy=q[1]-A.dialY/U;return tune((Math.hypot(dx,dy)/A.dialK-.22)/.6,(Math.atan2(dy,dx)+Math.PI/2)/TAU)}
 if(first&&dist(first,q)*U>7){before=null;if(shut&&A.open){was=A.open;show(was)}
  if(!A.lift||A.from===null){note(1);before={strokes:A.S.strokes,from:A.from,P:A.grow?A.N:A.P,z:A.z,cam:A.cam};A.from=A.H.i;A.S.strokes=[];goHome(1)} /* a new line after it has grown starts a new drawing; within the pause it adds to this one */
  A.grow=0;startOver();A.live=[first];first=null;quiet()}
 if(A.live){const l=e.getCoalescedEvents?.()||[];for(const c of l.length?l:[e]){const p=unit(c);if(dist(p,A.live[A.live.length-1])*U>2)A.live.push(p)}A.P=0;ask()}});
const up=e=>{if(!touch.delete(e.pointerId))return;if(two){if(touch.size<1){two=null;if(A.lift)A.lift=performance.now();ask()}else if(touch.size===2&&two.cam)two={...pair(),cam:A.cam};return}
 if(A.live){A.S.strokes=[...A.S.strokes,A.live];A.live=before=null;startOver();A.lift=performance.now();sync();note(1)}
 else{const closing=first&&shut;if(closing&&A.open)show(A.open);if(A.lift)A.lift=performance.now();else if(first&&!closing&&e.type==='pointerup')begin(1)}
 first=null;drag=shut=false;ask()};
art.addEventListener('pointerup',up);art.addEventListener('pointercancel',up);

/* A pinch on a trackpad arrives as scrolling with Control held, so Control and a mouse wheel zoom too. Up close, scrolling moves the
   piece. At its normal size it still changes size and twist, but not right after a pinch, when a trackpad can go on scrolling */
art.addEventListener('wheel',e=>{e.preventDefault();if(!ready())return;const k=e.deltaMode?16:1,x=e.deltaX*k,y=e.deltaY*k,now=performance.now();
 if(e.ctrlKey||e.metaKey){pinched=now;return aim(A.cam,A.cam.zoom*Math.exp(-clamp(y,-30,30)*.01),spot(e))}
 if(A.cam.zoom>1){pinched=now;return aim(A.cam,A.cam.zoom,[0,0],[-x,-y])}
 if(now-pinched<400){pinched=now;return}
 const v=y||x;e.shiftKey||e.altKey?tune(pos(A.S),twist()+v/2400):tune(pos(A.S)-v/2400,twist())},{passive:false});
/* Safari on a Mac has pinch events of its own. On a touch screen the two fingers above already do it */
let hold=null;
art.addEventListener('gesturestart',e=>{e.preventDefault();hold=!touch.size&&ready()?A.cam:null});
art.addEventListener('gesturechange',e=>{e.preventDefault();if(hold&&ready()){pinched=performance.now();aim(A.cam,hold.zoom*e.scale,spot(e))}});
art.addEventListener('gestureend',e=>e.preventDefault());
art.addEventListener('contextmenu',e=>e.preventDefault());

addEventListener('keydown',e=>{if(document.querySelector('dialog[open]'))return;const command=e.metaKey||e.ctrlKey;
 if(e.key==='Escape'){if(A.open)show(A.open);else if(A.all)flyInto(A.S.mode)}if(command&&e.key.toLowerCase()==='z'){e.preventDefault();step(e.shiftKey?1:-1)}
 /* the camera, for people without a trackpad: plus, minus, and 0 for the whole piece */
 if(!command&&ready()){const closer={'+':1.25,'=':1.25,'-':.8,_:.8}[e.key];if(closer)aim(A.cam,A.cam.zoom*closer);else if(e.key==='0')goHome()}
 /* the ring, for people without a pointer, once it has the focus: up and down for size, left and right for twist */
 const by={ArrowUp:[.04,0],ArrowDown:[-.04,0],ArrowRight:[0,1/36],ArrowLeft:[0,-1/36]}[e.key];if(by&&document.activeElement===$('knob')&&ready()){e.preventDefault();tune(pos(A.S)+by[0],twist()+by[1])}});
