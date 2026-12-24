/* Labels: rest the mouse on a button, or hold a finger on it. A hold only shows the name; it does not press. */
import{clamp}from'../engine/math.js';
import{A,$}from'./state.js';

const tip=$('tip');let wait,held=false,on=null;
const hide=()=>{clearTimeout(wait);on=null;tip.classList.remove('on')};
const name=b=>{if(!b.isConnected)return;on=b;tip.textContent=b.getAttribute('aria-label');const q=b.getBoundingClientRect(),w=tip.offsetWidth,h=tip.offsetHeight;const by=A.side&&b.closest('#dock');tip.style.transform=by?`translate(${Math.round(q.right+10)}px,${Math.round(q.top+q.height/2-h/2)}px)`:`translate(${Math.round(clamp(q.left+q.width/2-w/2,8,innerWidth-w-8))}px,${Math.round(Math.max(8,q.top-h-9))}px)`;tip.classList.add('on')};
const over=e=>e.target.closest?.('#ui button');
addEventListener('pointerover',e=>{const b=over(e);if(e.pointerType!=='mouse'||b===on)return;const quick=on;hide();if(b)wait=setTimeout(name,quick?60:450,b)});
document.documentElement.addEventListener('pointerleave',hide);
addEventListener('pointerdown',e=>{hide();held=false;const b=over(e);if(b&&e.pointerType!=='mouse')wait=setTimeout(()=>{held=true;name(b)},420)},true);
for(const k of['pointerup','pointercancel'])addEventListener(k,e=>{if(e.pointerType==='mouse')return;clearTimeout(wait);if(held)wait=setTimeout(hide,900)},true);
addEventListener('click',e=>{if(held){held=false;e.stopPropagation();e.preventDefault()}else hide()},true);
addEventListener('focusin',e=>{const b=over(e);if(b?.matches(':focus-visible'))name(b)});addEventListener('focusout',hide);
$('ui').addEventListener('contextmenu',e=>e.preventDefault())
