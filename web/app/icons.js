/* Shapes for the buttons. */
import{f2}from'../engine/math.js';
import{GOLD,body}from'../engine/styles.js';

export const I=(b,v='0 0 24 24')=>`<svg viewBox="${v}" aria-hidden="true">${b}</svg>`;
export const ring=(n,f)=>Array.from({length:n},(_,i)=>f(i,i*360/n)).join('');
const petal='M12 12C8.500 9 9.500 4 12 2.500 14.500 4 15.500 9 12 12Z';
export const ICON={
 bloom:I(ring(6,(i,a)=>`<path transform="rotate(${a} 12 12)" d="M12 12C9 9 9.500 3.500 12 1.500 14.500 3.500 15 9 12 12Z"/>`)+ring(6,(i,a)=>`<path transform="rotate(${a+30} 12 12) translate(12 12) scale(.5) translate(-12 -12)" d="M12 12C9 9 9.500 3.500 12 1.500 14.500 3.500 15 9 12 12Z" stroke-width="2.600"/>`)),
 kaleido:I('<path d="M12 1.500 21 6.750v10.500L12 22.500 3 17.250V6.750ZM12 1.500v21M3 6.750l18 10.500M21 6.750 3 17.250"/>'),
 shrink:I('<circle cx="12" cy="12" r="4.600"/>'+ring(6,(i,a)=>`<g transform="rotate(${a} 12 12)"><circle cx="12" cy="5.200" r="2.200"/><circle cx="12" cy="1.700" r=".9" fill="currentColor" stroke="none"/></g>`)),
 edges:I('<path d="M1 18.500h4.200l2-3.500 2 3.500M9.200 18.500h0L7.200 15M1 18.500h4.200l2.050-3.600L5.200 11.300h4.100L12 6.500l2.700 4.800h4.100l-2.050 3.600 2.050 3.600H23"/>')
};
Object.assign(ICON,{
 disk:I('<circle cx="12" cy="12" r="10.500"/><path d="M4.600 4.600C9 9.500 9 14.500 4.600 19.400M19.400 4.600C15 9.500 15 14.500 19.400 19.400M4.600 4.600C9.500 9 14.500 9 19.400 4.600M4.600 19.400C9.500 15 14.500 15 19.400 19.400M1.800 9.500c1.800 1.600 1.800 3.400 0 5M22.200 9.500c-1.800 1.600-1.800 3.400 0 5M9.500 1.800c1.600 1.800 3.400 1.800 5 0M9.500 22.200c1.600-1.800 3.400-1.800 5 0" stroke-width="1.400"/>'),
 sunflower:I(Array.from({length:34},(_,i)=>{const r=1.850*Math.sqrt(i+.4),a=i*GOLD;return`<circle cx="${(12+r*Math.cos(a)).toFixed(1)}" cy="${(12+r*Math.sin(a)).toFixed(1)}" r="${(.55+r*.055).toFixed(2)}" fill="currentColor" stroke="none"/>`}).join('')),
 whirl:I(['','rotate(180 12 12)'].map(t=>`<path transform="${t}" d="M12 12C12 7 9.500 5.500 7 5.500a5.200 5.200 0 0 0 0 10.400 3.600 3.600 0 0 0 .2-7.100 2.200 2.200 0 0 0-.4 4.300"/>`).join('')),
 dragon:I((p=>{let a=9,b=9,c=-9,d=-9;for(const q of p){a=Math.min(a,q[0]);b=Math.min(b,q[1]);c=Math.max(c,q[0]);d=Math.max(d,q[1])}const f=20/Math.max(c-a,d-b);return`<path stroke-width="1.900" d="M${p.map(q=>f2(12+(q[0]-(a+c)/2)*f)+' '+f2(12+(q[1]-(b+d)/2)*f)).join('L')}"/>`})(body([0,0],[1,0],5,()=>Math.PI*.54))),
 branches:I(ring(5,(i,a)=>`<path transform="rotate(${a} 12 12)" d="M12 12V6.300M12 6.300 9.300 3.600M12 6.300l2.700-2.700M9.300 3.600 9.500 1.500M9.300 3.600 7.300 3.400M14.700 3.600l-.2-2.100M14.700 3.600l2-.2" stroke-width="1.350"/>`))
});
export const spokes=n=>I(ring(n,(i,a)=>`<path transform="rotate(${a} 12 12)" d="M12 ${n>10?8:9.500}V2"/>`)+'<circle cx="12" cy="12" r="1" fill="currentColor" stroke="none"/>');
export const PENS={thin:I('<path stroke-width="1" d="M2.500 15C6 5 9.500 5 12 12s6 7 9.500-3"/>'),mid:I('<path stroke-width="2.400" d="M2.500 15C6 5 9.500 5 12 12s6 7 9.500-3"/>'),bold:I('<path stroke-width="5" d="M3.500 15C6.500 6 9.500 5.500 12 12s5.500 6 8.500-3"/>'),fill:I(`<path fill="currentColor" d="M12 22C4.500 16 6 6 12 2c6 4 7.500 14 0 20Z"/>`)};
export const trio=(c,g)=>I(`${g?`<circle cx="12" cy="12" r="13.500" fill="${g}" stroke="none"/>`:''}<g stroke="none" fill-opacity=".72"><circle cx="12" cy="8.300" r="5.600" fill="${c[0]}"/><circle cx="8.200" cy="14.800" r="5.600" fill="${c[1]}"/><circle cx="15.800" cy="14.800" r="5.600" fill="${c[2]}"/></g>`);
export const three=(l,rain)=>l.length===1?[l[0],l[0],l[0]]:l.length===2?[l[0],l[1],l[0]]:rain?[l[0],l[2],l[5]]:[l[0],l[1],l[3]];
export const MIX={one:()=>I('<circle cx="12" cy="12" r="6" fill="currentColor" stroke="none"/>'),two:()=>I('<circle cx="12" cy="12" r="8.500"/><path d="M12 3.500a8.500 8.500 0 0 1 0 17Z" fill="currentColor"/>'),blend:()=>I([.2,.4,.6,.8,1].map((o,i)=>`<path stroke="none" fill="currentColor" fill-opacity="${o}" transform="rotate(${i*72} 12 12)" d="M12 12V3a9 9 0 0 1 8.560 6.219Z"/>`).join(''))};
export const BY={copy:I(ring(6,(i,a)=>`<path transform="rotate(${a} 12 12)" d="${petal}" ${i%2?'fill="currentColor"':''} stroke-width="1.300"/>`)),round:I('<circle cx="12" cy="12" r="2.500" fill="currentColor" stroke="none"/><circle cx="12" cy="12" r="6"/><circle cx="12" cy="12" r="10" stroke-width="2.600"/>'),distance:I('<defs><radialGradient id="rg"><stop offset="0" stop-color="currentColor"/><stop offset="1" stop-color="currentColor" stop-opacity=".08"/></radialGradient></defs><circle cx="12" cy="12" r="10.500" fill="url(#rg)" stroke="none"/>'),
 both:I('<circle cx="12" cy="12" r="10.500" stroke-width="2"/>'+ring(6,(i,a)=>`<path transform="rotate(${a} 12 12) translate(12 12) scale(.72) translate(-12 -12)" d="${petal}" ${i%2?'fill="currentColor"':''} stroke-width="1.700"/>`))};
