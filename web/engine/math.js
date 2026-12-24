/* Small helpers shared by the whole engine. */
export const TAU=Math.PI*2;
export const clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
export const lerp=(a,b,t)=>a+(b-a)*t;
export const ease=t=>{t=clamp(t,0,1);return 1-(1-t)**3};
export const dist=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1]);
export const f2=v=>+v.toFixed(2);
export const f3=v=>+v.toFixed(3);
/* a curve as n+1 plain points, from a function of 0 to 1 */
export const curve=(f,n=48)=>Array.from({length:n+1},(_,i)=>f(i/n));
