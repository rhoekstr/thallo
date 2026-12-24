/* Fingers: one draws, a tap grows it again, two pinch and turn. The ring on screen does the same for a mouse. */
import{TAU,clamp,dist}from'../engine/math.js';
import{pos}from'../engine/motion.js';
import{A,art}from'./state.js';
import{ask,begin,quiet,measure,knobAt}from'./stage.js';
import{note,step}from'./history.js';
import{sync,show}from'./menus.js';
import{flyInto}from'./overview.js';

const touch=new Map(),half=()=>Math.min(art.clientWidth,art.clientHeight)/2,unit=e=>{const w=art.clientWidth,h=art.clientHeight,U=half();return[+((e.clientX-w/2)/U).toFixed(3),+((e.clientY+A.bleed-h/2)/U).toFixed(3)]};
let first=null,two=null,drag=false,shut=false;
const twist=()=>A.S.tw[A.S.mode];
const tune=(size,tw)=>{const{S}=A;S.size={...S.size,[S.mode]:clamp(size,0,1)};if(S.mode!=='edges')S.tw={...S.tw,[S.mode]:((tw%1)+1)%1};A.grow=0;measure();A.P=A.N;quiet();ask();note()};
const pair=()=>{const[a,b]=[...touch.values()];return{d:Math.hypot(a[0]-b[0],a[1]-b[1]),a:Math.atan2(b[1]-a[1],b[0]-a[0])}};
const startOver=()=>{A.P=0;A.z=A.vel=0};

art.addEventListener('pointerdown',e=>{if(e.button)return;e.preventDefault();if(A.all){if(A.open)show(A.open);return}try{art.setPointerCapture(e.pointerId)}catch{}const q=unit(e);touch.set(e.pointerId,q);if(A.lift)A.lift=1e15; /* hold the pause while a finger is down */
 if(touch.size===2){A.live=null;first=null;if(A.S.strokes.length&&!A.lift)two={...pair(),s:pos(A.S),t:twist()};quiet();ask();return}if(touch.size>2)return;
 if(A.open==='rep'&&A.S.strokes.length){const U=half(),k=knobAt(art.clientWidth,art.clientHeight);if(Math.hypot(q[0]*U-k[0],q[1]*U-k[1])<34){drag=true;return}}
 if(A.open){show(A.open);shut=true} /* a tap elsewhere only closes the menu; a drag closes it and draws */
 first=q});
art.addEventListener('pointermove',e=>{if(!touch.has(e.pointerId))return;const q=unit(e);touch.set(e.pointerId,q);
 if(two){if(touch.size===2){const p=pair();tune(two.s+Math.log2(p.d/two.d||1)*.35,two.t+(p.a-two.a)/TAU*(A.S.n/4))}return}
 const U=half();
 if(drag){const dy=q[1]-A.dialY/U;return tune((Math.hypot(q[0],dy)/A.dialK-.22)/.6,(Math.atan2(dy,q[0])+Math.PI/2)/TAU)}
 if(first&&dist(first,q)*U>7){if(!A.lift||A.from===null){note(1);A.from=A.H.i;A.S.strokes=[]}A.grow=0;startOver();A.live=[first];first=null;quiet()} /* a new line after it has grown starts a new drawing; within the pause it adds to this one */
 if(A.live){const l=e.getCoalescedEvents?.()||[];for(const c of l.length?l:[e]){const p=unit(c);if(dist(p,A.live[A.live.length-1])*U>2)A.live.push(p)}A.P=0;ask()}});
const up=e=>{if(!touch.delete(e.pointerId))return;if(two){if(touch.size<1)two=null;return}
 if(A.live){A.S.strokes=[...A.S.strokes,A.live];A.live=null;startOver();A.lift=performance.now();sync();note(1)}
 else if(A.lift)A.lift=performance.now();else if(first&&!shut&&e.type==='pointerup')begin(1);
 first=null;drag=shut=false;ask()};
art.addEventListener('pointerup',up);art.addEventListener('pointercancel',up);
art.addEventListener('wheel',e=>{e.preventDefault();if(!A.S.strokes.length||A.lift||A.live||A.all)return;const v=(e.deltaY||e.deltaX)*(e.deltaMode?16:1);e.shiftKey||e.altKey?tune(pos(A.S),twist()+v/2400):tune(pos(A.S)-v/2400,twist())},{passive:false});
art.addEventListener('contextmenu',e=>e.preventDefault());
addEventListener('keydown',e=>{if(e.key==='Escape'){if(A.open)show(A.open);else if(A.all)flyInto(A.S.mode)}if((e.metaKey||e.ctrlKey)&&e.key==='z'){e.preventDefault();step(e.shiftKey?1:-1)}
 /* the ring, for people without a pointer: up and down for size, left and right for twist */
 const by={ArrowUp:[.04,0],ArrowDown:[-.04,0],ArrowRight:[0,1/36],ArrowLeft:[0,-1/36]}[e.key];if(by&&A.open==='rep'&&A.S.strokes.length&&!A.lift&&!A.live&&!A.all){e.preventDefault();tune(pos(A.S)+by[0],twist()+by[1])}});
