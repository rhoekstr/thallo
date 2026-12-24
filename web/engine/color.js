import{THEMES,RAINBOW,SPECTRUM}from'./design.js';
import{clamp}from'./math.js';

/* ---------- Color math: mix in OKLab so blends stay clean */
const lin=v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4,gam=v=>v<=.0031308?12.92*v:1.055*v**(1/2.4)-.055;
export const rgb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255);
export const hex=c=>'#'+c.map(v=>Math.round(clamp(v,0,1)*255).toString(16).padStart(2,'0')).join('');
const toLab=h=>{const[r,g,b]=rgb(h).map(lin),l=Math.cbrt(.4122214708*r+.5363325363*g+.0514459929*b),m=Math.cbrt(.2119034982*r+.6806995451*g+.1073969566*b),s=Math.cbrt(.0883024619*r+.2817188376*g+.6299787005*b);
 return[.2104542553*l+.793617785*m-.0040720468*s,1.9779984951*l-2.428592205*m+.4505937099*s,.0259040371*l+.7827717662*m-.808675766*s]};
const fromLab=([L,a,b])=>{const l=(L+.3963377774*a+.2158037573*b)**3,m=(L-.1055613458*a-.0638541728*b)**3,s=(L-.0894841775*a-1.291485548*b)**3;
 return hex([4.0767416621*l-3.3077115913*m+.2309699292*s,-1.2684380046*l+2.6097574011*m-.3413193965*s,-.0041960863*l-.7034186147*m+1.707614701*s].map(v=>gam(Math.max(0,v))))};
export const mixc=(a,b,t)=>{const A=toLab(a),B=toLab(b);return fromLab(A.map((v,i)=>v+(B[i]-v)*t))};
export const lum=h=>{const[r,g,b]=rgb(h).map(lin);return .2126*r+.7152*g+.0722*b};

export function tokens(s){
 const t=THEMES[s.theme],v=t[s.ground==='light'&&t.l?'l':'d'];return[...v,v[6]];
}
export function stops(s,t){ /* a cyclic list of colors */
 const L=lum(t[0])>.3,rain=s.rain==='full'?SPECTRUM[L?'l':'d']:RAINBOW.map(k=>THEMES[k][L?'l':'d'][4]);
 if(s.mix==='one')return[s.rain?rain[0]:t[4]];
 if(s.mix==='two')return s.rain?[rain[0],rain[4]]:[t[4],t[6]===t[4]?t[5]:t[6]];
 return s.rain?rain:[t[2],t[4],t[5],t[6],t[5],t[4]];
}
const cache=new Map();
export function ramp(list,t){const n=list.length;if(n===1)return list[0];t=((t%1)+1)%1*n;const q=Math.round(t*64)/64,i=Math.floor(q)%n,f=q-Math.floor(q),key=list[i]+list[(i+1)%n]+f;
 let c=cache.get(key);if(!c){c=f?mixc(list[i],list[(i+1)%n],f):list[i];if(cache.size>4000)cache.clear();cache.set(key,c)}return c}
