/* Shuffle: a new look for the same drawing. random is any function from 0 to 1, so a test can fix the outcome.
   Styles, line weights and colors that look best most often are listed more than once. */
import{THEMES}from'./design.js';

export function shuffle(S,random=Math.random){
 const any=a=>a[Math.floor(random()*a.length)],R01=(a,b)=>+(a+random()*(b-a)).toFixed(2);
 const mode=any(['bloom','bloom','kaleido','shrink','edges','disk','disk','sunflower','sunflower','whirl','whirl','branches','dragon']);
 return{mode,
  n:mode==='shrink'?any([3,4,5,6]):mode==='edges'||mode==='branches'?any([3,4,5,6]):any([4,5,6,8,8,12]),
  size:{...S.size,[mode]:mode==='edges'?any([.4,.6,.8]):mode==='branches'?R01(.5,.8):R01(.25,.7)},
  tw:{...S.tw,[mode]:mode==='branches'?R01(.1,.4):mode==='sunflower'||mode==='dragon'?any([0,0,0,R01(0,1)]):any([0,.25,.5,.5,R01(0,1)])},
  theme:any(Object.keys(THEMES)),rain:any([false,false,false,true,'full']),ground:any(['dark','dark','light']),
  mix:any(['blend','blend','two']),by:any(['copy','round','round','distance','both']),pen:any(['thin','mid','mid','mid','bold','fill'])}}
export const starter=(all,random=Math.random)=>all[Math.floor(random()*all.length)];
