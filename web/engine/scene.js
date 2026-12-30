/* One scene description, used by the screen, the saved pictures and the SVG file. Pure math: the same input always gives the same scene.
   S: the look and its strokes. live: a line still being drawn. P: rounds grown. z: how far it has moved. bolder: line weight multiplier.
   zoom: how close the camera will be. Nothing moves, but the smallest copies appear and lines are drawn finer.
   every: for following each copy through its motion. Copies out of sight are kept too. It is a function that takes a bent copy's number and says whether to keep it.
   The result's N is how many rounds there are. */
import{clamp,lerp,ease}from'./math.js';
import{tokens,stops,ramp}from'./color.js';
import{sketch}from'./sketch.js';
import{growth,period}from'./motion.js';
import{PEN}from'./design.js';
import{bloom,kaleido,shrink,sunflower,branches,dragon,disk,whirl,edges}from'./styles.js';

export function scene({S,live=null,P,z=0,bolder=1,zoom=1,every},w,h){
 const k=sketch(S.strokes,live);if(!k)return null;const run={S,P,z,zoom,N:0,every};const t=tokens(S),list=stops(S,t),far=S.by==='distance',cor=Math.hypot(w,h)/2,U=Math.min(w,h)/2,filled=S.pen==='fill',full=PEN[S.pen]*bolder;
 const step=v=>S.mix==='two'?list[((Math.round(v)%2)+2)%2]:ramp(list,v/list.length);
 const nth=(j,n)=>S.mix==='two'?step(j):ramp(list,j/n*Math.max(1,Math.round(n/list.length)));
 const through=(i,n,fr,at)=>{const v=(((i+fr)%n)+n)%n,lo=Math.floor(v)%n,f=v-Math.floor(v);return f?ramp([at(lo),at((lo+1)%n)],f/2):at(lo)};
 /* color by copy and round: the hues go once around the copies, and turn a step with every round q. Like through, it colors the place, so loops stay short.
    Copy i of n has moved fr of the way to the next place. half is 1 for a mirrored copy, which sits between two others. tw is the turn each round makes */
 const both=S.by==='both',cycles=n=>Math.max(1,Math.round(n/list.length)),between=(v,at)=>{const lo=Math.floor(v),f=v-lo;return f?ramp([at(lo),at(lo+1)],f/2):at(lo)};
 const spiral=(i,n,fr,q,tw=0,half=0)=>S.mix==='two'?through(i,n,fr,j=>between(q,m=>step(j+m+half))):ramp(list,cycles(n)*(i+fr+half/2+q*tw)/n-q/list.length);
 const pickBoth=c=>c.turn!==undefined?ramp(list,3*c.turn):S.mode==='bloom'?spiral(c.i,c.n,0,Math.log(c.s/U)/Math.log(growth(S)),S.tw.bloom):S.mode==='kaleido'?spiral(c.i,c.n,c.f*c.fr,c.m,0,+(c.f<0)):spiral(c.i,c.n,c.fr||0,c.v??c.m);
 const pick=c=>both?pickBoth(c):S.by!=='copy'?c.turn!==undefined?ramp(list,c.turn):(c.v!==undefined?ramp(list,c.v/list.length):step(c.m)):S.mode==='kaleido'?through(c.i,c.n,c.f*c.fr,j=>nth(2*j+(c.f<0),2*c.n)):through(c.i,c.n,c.fr||0,j=>nth(j,c.n));
 const grad=Array.from({length:49},(_,i)=>[i/48,ramp(list,i/48*(S.rain?1.15:1.5)-(z?z/(period(S)*Math.max(1,Math.round(4/period(S)))):0))]);
 if(S.mode==='edges'){const e=edges(k,w,h,U,run);if(e){
  const sideC=j=>S.mix==='two'?step(j):ramp(list,j/e.n),col=s=>far?'#ffffff':both?spiral(s[4],e.n,e.spin?.fr||0,s[5]):S.by==='copy'?through(s[4],e.n,e.spin?.fr||0,sideC):step(s[5]);
  return{S,z,N:run.N,t,far,cor,grad,k,U,edges:e,col,fill:filled&&!e.young,lw:lerp(full,full*.55,ease(P-1))}}}
 /* a drawing with nothing to fill is drawn as a thin line instead */
 const fill=filled&&!k.thin,W=filled&&k.thin?PEN.thin*bolder:full;
 const flow=v=>ramp(list,v/list.length),curved={disk,whirl}[S.mode];
 if(curved){const curves=curved(k,w,h,U,run);for(const c of curves){c.c=far?'#ffffff':both?(c.turn!==undefined?ramp(list,c.turn*(S.mix==='two'?Math.max(1,S.n>>1):cycles(S.n))-c.v/list.length):spiral(c.i,c.n,0,c.v)):S.by==='copy'?(c.turn!==undefined?ramp(list,c.turn*(S.mix==='two'?Math.max(1,S.n>>1):1)):nth(c.i,c.n)):flow(c.v);c.lw=clamp(W*(c.s/U)**.75,.5/zoom,fill?6:W*1.7)*(fill?.6:1)}return{S,z,N:run.N,t,far,cor,grad,k,curves,fill}}
 const put={bloom,kaleido,shrink,sunflower,branches,dragon}[S.mode]||bloom,all=put(k,w,h,U,run).filter(c=>every||Math.abs(c.x)<w/2+k.R*c.s&&Math.abs(c.y)<h/2+k.R*c.s);
 for(const c of all){c.c=far?'#ffffff':pick(c);c.lw=clamp(W*(c.s/U)**(S.mode==='sunflower'||S.mode==='dragon'?.45:.75),.6/zoom,fill?8:W*1.7)*(fill&&S.mode==='sunflower'?.6:1)/c.s}
 return{S,z,N:run.N,limb:run.limb,t,far,cor,grad,k,put:all,fill}
}
