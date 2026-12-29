/* Size, twist, and how each style moves. S is the look, z is how far the finished piece has moved. */
import{TAU}from'./math.js';

export const pos=S=>S.size[S.mode];
export const growth=S=>1.16+1.5*pos(S)**1.5; /* how much bigger each round of the bloom is than the last */
export const shrinkBy=S=>.2+.42*pos(S); /* how big each copy in shrink is, next to the one it hangs on */
export const turnBy=S=>S.tw[S.mode]*TAU/S.n;
/* Moving: the bloom zooms and winds forever, some styles turn, and the rest flow, fly or fold. After one period the shape is exactly where it began, so it can loop */
const RATE={kaleido:.35,shrink:.25,edges:.25,branches:.25};
export const SEEDS=3,FLY=.22;
const LOOP={bloom:1,whirl:1,sunflower:13/SEEDS,disk:1/FLY,dragon:4};
export const phi=(S,z)=>z*(RATE[S.mode]||0);
export const period=S=>LOOP[S.mode]||TAU/S.n/RATE[S.mode];
/* the period, or longer where the colors take more time to repeat */
export const loopLength=S=>{const T=period(S);if(S.mix==='one')return T;if(S.by==='distance')return T*Math.max(1,Math.round(4/T));return S.mode==='bloom'&&S.by==='round'?(S.mix==='two'?2:S.rain?7:6):T};
