/* The buttons and their menus. Each menu opens beside its own button, and one outline wraps the two together. */
import{clamp}from'../engine/math.js';
import{tokens,stops,rgb,lum}from'../engine/color.js';
import{THEMES,SPECTRUM,NAME,COPIES,STARTS,TIMING,base}from'../engine/design.js';
import{shuffle,starter}from'../engine/shuffle.js';
import{A,$,art,lookOf,still}from'./state.js';
import{ask,begin,settle,quiet}from'./stage.js';
import{note,keep,step,strip}from'./history.js';
import{goHome}from'./camera.js';
import{layGrid,lookAll,flyInto}from'./overview.js';
import{I,ring,ICON,PENS,MIX,BY,spokes,trio,three}from'./icons.js';

const opt=(v,label,icon)=>`<button role="radio" data-v="${v}" aria-label="${label}">${icon}</button>`;
$('mode').innerHTML=Object.keys(ICON).map(k=>opt(k,NAME[k],ICON[k])).join('');
$('turn').innerHTML=COPIES.map(n=>opt(n,n+' copies',spokes(n))).join('');
$('pen').innerHTML=Object.keys(PENS).map(k=>opt(k,NAME[k],PENS[k])).join('');
$('mix').innerHTML=Object.keys(MIX).map(k=>opt(k,NAME[k],MIX[k])).join('');
$('by').innerHTML=Object.keys(BY).map(k=>opt(k,NAME[k],BY[k])).join('');

/* A row of choices is one stop for the Tab key: the choice under focus, or else the chosen one. Arrow keys move along it, and Enter or Space picks */
export const rove=row=>{const all=[...row.querySelectorAll('button')],stop=all.find(b=>b===document.activeElement)||all.find(b=>b.matches('[aria-checked=true]'))||all[0];for(const b of all)b.tabIndex=b===stop?0:-1};
const rowOf=e=>e.target.closest?.('[role=radiogroup]');
$('ui').addEventListener('keydown',e=>{const row=rowOf(e),d={ArrowRight:1,ArrowDown:1,ArrowLeft:-1,ArrowUp:-1}[e.key];if(!row||!d||e.metaKey||e.ctrlKey||e.altKey)return;e.preventDefault();
 const all=[...row.querySelectorAll('button')],b=all[(all.indexOf(e.target.closest('button'))+d+all.length)%all.length];b.focus({preventScroll:true});b.scrollIntoView({inline:'nearest',block:'nearest'})});
$('ui').addEventListener('focusin',e=>{const row=rowOf(e);if(row)rove(row)});
$('ui').addEventListener('focusout',e=>{const row=rowOf(e);if(row&&!row.contains(e.relatedTarget))setTimeout(()=>rove(row))});

/* make the whole interface show the current look */
export function sync(){
 const{S}=A,t=tokens(S),R=document.documentElement.style,L=lum(t[0])>.3;R.setProperty('--g',rgb(t[0]).map(v=>Math.round(v*255)).join(' '));R.setProperty('--ink',t[7]);R.setProperty('--accent',t[4]);R.colorScheme=L?'light':'dark';$('tint').content=t[0];
 const g=L?'l':'d',held=$('themes').contains(document.activeElement)&&document.activeElement.dataset.v;$('themes').innerHTML=opt('rain','Soft rainbow',trio([THEMES.rose[g][4],THEMES.amber[g][4],THEMES.blue[g][4]]))+opt('full','True rainbow',I(SPECTRUM[g].map((c,i)=>`<path d="M${1.5+i*1.35} 18.500a${10.5-i*1.35} ${10.5-i*1.35} 0 0 1 ${21-i*2.7} 0" stroke="${c}" stroke-width="1.450" stroke-linecap="butt"/>`).join('')))+Object.entries(THEMES).map(([k,v])=>{const c=v[g]||v.d;return opt(k,v.n,trio([c[2],c[4],c[5]],c[0]))}).join('');
 if(held)$('themes').querySelector(`[data-v=${held}]`).focus({preventScroll:true});
 const on=(id,v)=>{$(id).querySelectorAll('button').forEach(b=>b.setAttribute('aria-checked',b.dataset.v===String(v)));rove($(id))};
 on('themes',S.rain==='full'?'full':S.rain?'rain':S.theme);on('mix',S.mix);on('by',S.by);on('mode',S.mode);on('turn',S.n);on('pen',S.pen);
 $('b-pal').innerHTML=trio(three(stops(S,t),S.rain));$('b-rep').innerHTML=ICON[S.mode];$('b-pen').innerHTML=PENS[S.pen];
 $('ground').innerHTML=I(L?'<path d="M20 14.500A8.500 8.500 0 1 1 9.500 4a7 7 0 0 0 10.500 10.500Z"/>':'<circle cx="12" cy="12" r="4.300"/>'+ring(8,(i,a)=>`<path transform="rotate(${a} 12 12)" d="M12 4.200V2"/>`));$('ground').hidden=!THEMES[S.theme].l;
 tools();layGrid();place();quiet();ask()}
export function tools(){const{S,H,all}=A;$('knob').hidden=A.open!=='rep'||!S.strokes.length||!!all;$('undo').disabled=H.i<1;$('redo').disabled=H.i>=H.line.length-1;$('reset').disabled=H.move===!still.matches&&lookOf(S)===lookOf(base);$('spin').setAttribute('aria-pressed',H.move);$('many').disabled=!S.strokes.length;$('many').setAttribute('aria-pressed',!!all&&!all.to);for(const i of['gif','svg','mp4','dance'])$(i).disabled=!!all}

/* u runs along the row of buttons and v away from its edge of the screen, so one outline serves both the bottom and the side */
const MENUS=['hist','pal','rep','pen','out'];
const IPHONE=CSS.supports('-webkit-touch-callout','none');
/* the buttons take the shorter side, where round art leaves room: along the bottom of a tall screen, down the left of a wide one */
export function dockSide(){const w=innerWidth,h=innerHeight,put=(k,on)=>document.body.classList.toggle(k,on);A.side=w>h;put('side',A.side);put('slim',A.side||w<460);
 const d=$('dock').getBoundingClientRect(),q=$('title').getBoundingClientRect();A.clear=A.side?{left:d.right+14,right:w-q.left+6,top:0,foot:0}:{left:0,right:0,top:q.bottom+6,foot:h-d.top+14};
 /* Safari on an iPhone leaves room for its bars. Make the canvas as tall as the whole screen, still centered on the page.
    Installed on the home screen there are no bars, so this comes out as 0 */
 A.bleed=IPHONE&&!A.side&&w<560?Math.max(0,Math.round((screen.height-h)/2)):0;art.style.top=-A.bleed+'px';art.style.height=A.bleed?h+2*A.bleed+'px':''}
export function place(){const{open,side}=A,o=$('wrap');o.toggleAttribute('hidden',!open);if(!open)return;const t=$('t-'+open);t.style.left=t.style.top=t.style.bottom='';const b=$('b-'+open).getBoundingClientRect(),long=side?innerHeight:innerWidth,tu=side?t.offsetHeight:t.offsetWidth,tv=side?t.offsetWidth:t.offsetHeight,
  bu=side?b.top+b.height/2:b.left+b.width/2,bv=side?b.left+b.width/2:innerHeight-b.top-b.height/2,h=Math.min(b.width/2+6,bu-1,long-bu-1),r=24,f=11,m=8;
 let x=clamp(bu-tu/2,m,Math.max(m,long-m-tu));
 /* the outline needs room to curve on both sides of the button, or the button right at its end */
 if(bu-h-x<r+f)x=Math.max(0,bu-h+tu<=long?bu-h:bu-h-r-f);if(x+tu-bu-h<r+f)x=bu+h>=tu?bu+h-tu:Math.min(long-tu,bu+h+r+f-tu);x=Math.round(x);
 const X=x+tu,lo=Math.round(bv+b.width/2+18),hi=lo+tv,a=bu-h,c=bu+h,L=a-x<r,R=X-c<r;t.style.left=(side?lo:x)+'px';t.style.top=side?x+'px':'';t.style.bottom=side?'':lo+'px';
 A.dialX=A.dialY=0;A.dialK=1;if(open==='rep'){const across=side?innerWidth:innerHeight-A.clear.top,U=Math.min(innerWidth,innerHeight)/2*.82;A.dialK=clamp(((across-hi)/2-24)/U,.25,1);const past=Math.max(0,hi+U*A.dialK+22-(side?innerWidth:innerHeight)/2);if(side)A.dialX=past;else A.dialY=-past}
 const p=(u,v)=>side?`${v} ${u}`:`${u} ${innerHeight-v}`,to=(u,v)=>'L'+p(u,v),arc=(q,u,v,w=1)=>`A${q} ${q} 0 0 ${w} ${p(u,v)}`;
 o.firstElementChild.setAttribute('d','M'+p(x+r,hi)+to(X-r,hi)+arc(r,X,hi-r)+(R?to(X,bv):to(X,lo+r)+arc(r,X-r,lo)+to(c+f,lo)+arc(f,c,lo-f,0)+to(c,bv))+arc(h,L?x:a,bv)+(L?to(x,hi-r):to(a,lo-f)+arc(f,a-f,lo,0)+to(x+r,lo)+arc(r,x,lo+r)+to(x,hi-r))+arc(r,x+r,hi)+'Z')}
/* open a menu, or close it if it is the open one */
export function show(k){const was=A.open;if(was&&($('t-'+was).contains(document.activeElement)||document.activeElement===$('knob')))$('b-'+was).focus({preventScroll:true});A.open=A.open===k?null:k;for(const i of MENUS){$('t-'+i).hidden=A.open!==i;$('b-'+i).setAttribute('aria-expanded',A.open===i)}if(A.open==='hist'){note(1);strip()}tools();place();quiet();ask()}
/* the menus come before the buttons on the page, so a menu opened by keyboard takes the focus. A click from a key has no detail */
for(const i of MENUS)$('b-'+i).addEventListener('click',e=>{show(i);if(A.open&&e.isTrusted&&!e.detail){const t=$('t-'+i);(t.querySelector('[aria-checked=true]')||t.querySelector('button:not(:disabled)'))?.focus({preventScroll:true})}});
for(const i of['spin','dice','many'])$(i).addEventListener('click',()=>{if(A.open)show(A.open)});

export const look=o=>{if(o.mode&&o.mode!==A.S.mode)goHome();Object.assign(A.S,o);sync();if(!A.lift)settle();note(1)}; /* change how it looks, in place */
const again=o=>{Object.assign(A.S,o);sync();note(1);if(!A.lift)begin(TIMING.replayFaster)}; /* change its shape, and grow it again */
const tray=(id,f)=>$(id).addEventListener('click',e=>{const b=e.target.closest('button');if(b)f(b.dataset.v)});
tray('themes',v=>look(v==='rain'||v==='full'?{rain:v==='full'?v:true,...(A.S.mix==='one'?{mix:'blend'}:{})}:{rain:false,theme:v}));
tray('mix',v=>look({mix:v}));tray('by',v=>look({by:v}));tray('pen',v=>look({pen:v}));
tray('mode',v=>{if(A.all){show(A.open);flyInto(v)}else again({mode:v})});tray('turn',v=>again({n:+v}));
$('ground').addEventListener('click',()=>look({ground:A.S.ground==='light'?'dark':'light'}));
/* the awryLabs page, over everything else. A click outside it closes it */
$('logo').addEventListener('click',()=>$('about').showModal());$('shut').addEventListener('click',()=>$('about').close());
$('about').addEventListener('click',e=>{if(e.target===$('about'))$('about').close()});
$('spin').addEventListener('click',()=>{const{H}=A;H.move=!H.move;A.rest=H.move?-1e9:A.rest;keep();ask()});
$('many').addEventListener('click',()=>A.all&&!A.all.to?flyInto(A.S.mode):lookAll());
$('grid').addEventListener('click',e=>{const b=e.target.closest('button');if(!b)return;if(A.open)return show(A.open);flyInto(b.dataset.v)}); /* with a menu open, a tap only closes it */
$('undo').addEventListener('click',()=>step(-1));$('redo').addEventListener('click',()=>step(1));
$('reset').addEventListener('click',()=>{A.H.move=!still.matches;again(JSON.parse(lookOf(base)));keep()});
$('dice').addEventListener('click',()=>{const o=shuffle(A.S);if(!A.S.strokes.length)o.strokes=starter(STARTS);A.lift=0;again(o)});
