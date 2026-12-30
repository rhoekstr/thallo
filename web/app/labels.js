/* Labels: rest the mouse on a button, or hold a finger on it. A hold only shows the name; it does not press.
   Presses: on a touch screen, lifting the finger presses the button. Safari often sends no click for a tap on a menu that has just opened,
   so its click is not waited for, and is ignored if it does come. */
import{clamp}from'../engine/math.js';
import{A,$}from'./state.js';

const tip=$('tip');let wait,held=false,on=null,down=null,pressed=false;
const hide=()=>{clearTimeout(wait);on=null;tip.classList.remove('on')};
const name=b=>{if(!b.isConnected)return;on=b;tip.textContent=b.getAttribute('aria-label');const q=b.getBoundingClientRect(),w=tip.offsetWidth,h=tip.offsetHeight;const by=A.side&&b.closest('#dock');tip.style.transform=by?`translate(${Math.round(q.right+10)}px,${Math.round(q.top+q.height/2-h/2)}px)`:`translate(${Math.round(clamp(q.left+q.width/2-w/2,8,innerWidth-w-8))}px,${Math.round(b.id==='logo'?q.bottom+9:Math.max(8,q.top-h-9))}px)`;tip.classList.add('on')};
const over=e=>e.target.closest?.('#ui button,#knob');
addEventListener('pointerover',e=>{const b=over(e);if(e.pointerType!=='mouse'||b===on)return;const quick=on;hide();if(b)wait=setTimeout(name,quick?60:450,b)});
document.documentElement.addEventListener('pointerleave',hide);
addEventListener('pointerdown',e=>{hide();held=pressed=false;const b=over(e);down=e.pointerType==='touch'&&e.isPrimary?b:null;if(b&&e.pointerType!=='mouse')wait=setTimeout(()=>{held=true;name(b)},420)},true);
for(const k of['pointerup','pointercancel'])addEventListener(k,e=>{if(e.pointerType==='mouse')return;clearTimeout(wait);if(held)wait=setTimeout(hide,900)},true);
addEventListener('pointercancel',()=>{down=null},true); /* the finger turned out to be scrolling */
addEventListener('pointerup',e=>{const b=down;if(!b||!e.isPrimary)return;down=null;
 if(!held&&document.elementFromPoint(e.clientX,e.clientY)?.closest('button')===b){b.click();pressed=true}});
addEventListener('click',e=>{if(pressed&&e.isTrusted&&e.detail){pressed=false;e.stopPropagation();e.preventDefault();return}
 if(held){held=false;e.stopPropagation();e.preventDefault()}else hide()},true);
addEventListener('focusin',e=>{const b=over(e);if(b?.matches(':focus-visible'))name(b)});addEventListener('focusout',hide);
$('ui').addEventListener('contextmenu',e=>e.preventDefault())
