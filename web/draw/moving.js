/* The finished piece as an SVG file that moves, and loops without a jump. No scripts, so it plays wherever a picture can go.
   A look moves through one stretch at a time. After a stretch every copy has taken the place of the next, so the shapes start over
   while the colors may need several stretches to come around. */
import{TAU,lerp,clamp,f2,f3}from'../engine/math.js';
import{tokens,rgb}from'../engine/color.js';
import{rdp}from'../engine/sketch.js';
import{scene}from'../engine/scene.js';
import{TIMING}from'../engine/design.js';
import{period,loopLength,turnBy,shrinkBy,SEEDS,FLY}from'../engine/motion.js';
import{edgePath,outline,pageOf}from'./svg.js';

/* moments noted down in a stretch. Between them everything moves in straight lines */
const STEPS={bloom:24,kaleido:8,shrink:8,edges:8,sunflower:12,branches:24,dragon:48,whirl:12,disk:32};
const LARGEST=4e6; /* characters. The bent styles draw their lines with fewer points rather than pass it */
const deg=r=>f2(r*180/Math.PI),thick=v=>+v.toPrecision(3);

export function toMovingSVG(S,w,h,cam={}){
 const{zoom=1}=cam,f1=zoom>2?f2:v=>+v.toFixed(1); /* what is a small slip from afar shows up close */
 const stretch=S.mode==='sunflower'?1/SEEDS:period(S),loop=loopLength(S),rounds=Math.max(1,Math.round(loop/stretch)),from=S.mode==='disk'?.5/FLY:0; /* the disk starts halfway between two tiles, so it never switches tiles on the way */
 /* every length is a whole number of stretches, so nothing drifts apart */
 const beat=+(stretch/TIMING.roundsPerSecond).toFixed(4),whole=+(beat*rounds).toFixed(4),steps=STEPS[S.mode];
 const at=(z,every)=>scene({S,P:1e3,z,zoom,every},w,h),all=()=>true;
 /* from just after the stretch starts to just before it ends */
 const times=(k=0)=>Array.from({length:steps+1},(_,i)=>from+stretch*k+1e-7+(stretch-2e-7)*i/steps);
 const first=at(times()[0],all),far=first.far,t=tokens(S),fill=first.fill,paint=fill?'fill':'stroke',cut=far?'#000':t[0];

 const timing=dur=>`dur="${dur}s" repeatCount="indefinite"`;
 const animate=(name,values,dur,jump)=>values.every(v=>v===values[0])?'':`<animate attributeName="${name}" values="${values.join(';')}"${jump?' calcMode="discrete"':''} ${timing(dur)}/>`;
 const move=(type,values,dur,{add,jump}={})=>`<animateTransform attributeName="transform" type="${type}" values="${values.join(';')}"${jump?' calcMode="discrete"':''}${add?' additive="sum"':''} ${timing(dur)}/>`;
 /* as few of the moments as will do, evenly spaced, with nothing further off than slack in between */
 const few=(rows,far)=>{const slack=far/zoom,n=rows.length-1;for(let k=1;k<n;k++){if(n%k)continue;const gap=n/k;
   if(rows.every((r,i)=>{const lo=Math.min(k-1,Math.floor(i/gap))*gap,a=rows[lo],b=rows[lo+gap],f=(i-lo)/gap;return r.every((v,j)=>Math.abs(v-lerp(a[j],b[j],f))<slack)}))return gap}
  return 1};
 const thin=(rows,slack)=>{const gap=few(rows,slack);return rows.filter((_,i)=>i%gap===0)};
 /* a color that changes along each stretch, from one stretch to the next, or both. rows: for each stretch, the color at each moment */
 const color=(name,all)=>{const rows=all.map(r=>{if(r.every(v=>v===r[0]))return r;const gap=few(r.map(rgb),.02);return r.filter((_,i)=>i%gap===0)}),same=(a,b)=>a.length===b.length&&a.every((v,i)=>v===b[i]);
  if(rows.every(r=>same(r,rows[0])))return animate(name,rows[0],beat);
  if(rows.every(r=>r.every(v=>v===r[0])))return animate(name,rows.map(r=>r[0]),whole,true);
  return`<animate attributeName="${name}" values="${rows.flat().join(';')}" keyTimes="${rows.flatMap((r,k)=>r.map((_,i)=>+((k+i/(r.length-1))/rows.length).toFixed(4))).join(';')}" ${timing(whole)}/>`};
 const slim=(name,rows,slack,say)=>animate(name,thin(rows,slack).map(say),beat);
 /* where a copy goes, how it turns and how large it is, all to a quarter of a pixel at its edge */
 const travel=(places,turns,sizes)=>{const edge=Math.max(...sizes.flat())*first.k.R,fine=edge>100?f2:f1;return move('translate',thin(places,.25).map(p=>f1(p[0])+' '+f1(p[1])),beat)+move('rotate',thin(turns,.25/edge*180/Math.PI).map(r=>fine(r[0])),beat,{add:1})+move('scale',thin(sizes,.25/first.k.R).map(s=>+s[0].toPrecision(edge>100?4:3)),beat,{add:1})};
 const still=(rows,slack)=>rows.every(r=>r.every((v,j)=>Math.abs(v-rows[0][j])<slack));
 const line=art=>`<g stroke-linecap="round" stroke-linejoin="round" ${fill?`stroke="${cut}"`:'fill="none"'}>${art}</g>`;
 const drawing=()=>fill?`<g id="s"><path d="${first.k.body}"/>${first.k.veins?`<path fill="none" d="${first.k.veins}"/>`:''}</g>`:`<path id="s" d="${first.k.all}"/>`;
 const track=(list,i)=>list.map(put=>put[i]);
 const ink=tr=>({now:` ${paint}="${tr[0].c}"`,then:color(paint,[tr.map(c=>c.c)])});

 /* copies that move on their own */
 function loose(){
  const tracks=times().map(z=>at(z,all).put),later=far?[]:Array.from({length:rounds-1},(_,k)=>times(k+1).map(z=>at(z,all).put)),R=first.k.R;let art='';
  for(let i=0;i<tracks[0].length;i++){const tr=track(tracks,i),c=tr[0];if(S.mode!=='sunflower'&&!tr.some(c=>Math.abs(c.x)<w/2+R*c.s&&Math.abs(c.y)<h/2+R*c.s))continue;
   const places=tr.map(c=>[c.x,c.y]),turns=tr.map(c=>[deg(c.r)]),sizes=tr.map(c=>[c.s]);
   const only=still(places,.05)&&still(sizes,c.s*1e-3),tint=color(paint,[tracks,...later].map(t=>track(t,i).map(c=>c.c)))+slim('stroke-width',tr.map(c=>[c.lw]),c.lw*.01,v=>thick(v[0]))+slim('opacity',tr.map(c=>[c.a]),.005,v=>f2(v[0]));
   const base=only?` transform="${c.x||c.y?`translate(${f2(c.x)} ${f2(c.y)})`:''}rotate(${turns[0][0]})scale(${f2(c.s)})"`:'';
   const go=only?(still(turns,.01)?'':move('rotate',thin(turns,.02).map(r=>f2(r[0]-turns[0][0])),beat,{add:1})):travel(places,turns,sizes);
   art+=`<use href="#s"${base} ${paint}="${c.c}" stroke-width="${thick(c.lw)}"${go+tint?`>${go}${tint}</use>`:'/>'}`}
  /* after each stretch the sunflower is the same picture, turned */
  if(S.mode==='sunflower')art=`<g>${move('rotate',Array.from({length:rounds},(_,k)=>deg(at(times(k)[0],all).put[0].r-tracks[0][0].r)),whole,{jump:1})}${art}</g>`;
  return[drawing(),line(art)]}

 /* kaleidoscope: every place in a ring holds the same turning rosette */
 function rosettes(){
  const tracks=times().map(z=>at(z,all).put),n=2*S.n,made=new Set();let defs=drawing(),art='';
  for(let i=0;i<tracks[0].length;i+=n){const{m,x,y}=tracks[0][i];
   if(!made.has(m)){made.add(m);let g='';for(let j=i;j<i+n;j++){const tr=track(tracks,j),c=tr[0],o=ink(tr),turns=[0,f2(deg(tr[steps].r-c.r)*c.f)];
     g+=`<use href="#s" transform="rotate(${deg(c.r)})scale(${f2(c.s*c.f)}${c.f<0?' '+f2(c.s):''})"${o.now} stroke-width="${thick(c.lw)}">${move('rotate',turns,beat,{add:1})}${o.then}</use>`}defs+=`<g id="k${m}">${g}</g>`}
   art+=`<use href="#k${m}"${x||y?` transform="translate(${f2(x)} ${f2(y)})"`:''}/>`}
  return[defs,line(art)]}

 /* copies that hang on each other. The screen lays down every copy of one level before the next, so each level is drawn on its own:
    links lead out to it, and the color and line set around them reach the copies at the end */
 const fine=v=>+v.toFixed(5),angle=r=>fine(r*180/Math.PI); /* a slip here grows with every link */
 const own=S.by==='copy'&&!far,arms=S.by==='both',step=angle(TAU/(S.mode==='edges'?first.edges?.n:S.n));
 const inked=(tr,art)=>{const o=ink(tr);return`<g stroke-width="${thick(tr[0].lw)}"${o.now}>${o.then}${art}</g>`};
 function shrink(){
  const list=times().map(z=>at(z,all).put),n=S.n,k=first.k,last=Math.max(...list[0].map(c=>c.m)),find=(m,i)=>track(list,list[0].findIndex(c=>c.m===m&&(i===undefined||c.i===i))),lean=angle(turnBy(S)),q=shrinkBy(S);
  const each=f=>Array.from({length:n},(_,i)=>f(i)),around=i=>`rotate(${fine(i*360/n)})`,copy=i=>`<use href="#s" transform="${around(i)}"/>`;
  const link=(i,out)=>`<g transform="${around(i)}translate(${fine(Math.cos(k.tip)*k.R)} ${fine(Math.sin(k.tip)*k.R)})"><g>${move('rotate',[lean,fine(lean+step)],beat)}<use href="#r${out}" transform="scale(${fine(q)})"/></g></g>`;
  /* r0 is one rosette, r1 a rosette of those, and so on */
  let defs=drawing(),art='';for(let d=0;d<last;d++)defs+=`<g id="r${d}">${each(i=>d?link(i,d-1):copy(i)).join('')}</g>`;
  for(let m=0;m<=last;m++){const part=i=>m?link(i,m-1):copy(i);art+=own||arms?each(i=>inked(find(m,i),part(i))).join(''):inked(find(m),each(part).join(''))}
  return[defs,line(`<g>${move('rotate',[0,step],beat)}<g transform="scale(${fine(list[0][0].s)})">${art}</g></g>`)]}
 function branches(){
  const scenes=times().map(z=>at(z,all)),list=scenes.map(s=>s.put),{k}=first,{lv,q,fork}=first.limb,top=list[0].filter(c=>!c.m),find=(m,i)=>track(list,list[0].findIndex(c=>c.m===m&&(i===undefined||c.i===i)));let defs=drawing(),art='';
  const sway=Array.from({length:lv},(_,m)=>[-1,1].map(e=>move('rotate',thin(scenes.map(s=>[angle(e*fork+s.limb.beat(m+1))]),.1).map(r=>r[0]),beat)));
  const limb=(m,to)=>m===to?'s':`b${to}-${m}`; /* from level m out to one level */
  for(let to=0;to<=lv;to++){
   for(let m=to-1;m>=0;m--)defs+=`<g id="${limb(m,to)}">${sway[m].map(turn=>`<g transform="translate(${fine(k.T[0])} ${fine(k.T[1])})"><g>${turn}<use href="#${limb(m+1,to)}" transform="scale(${fine(q)})translate(${fine(-k.B[0])} ${fine(-k.B[1])})"/></g></g>`).join('')}</g>`;
   const arm=c=>`<use href="#${limb(0,to)}" transform="rotate(${angle(c.r)})scale(${fine(c.s)})"/>`;
   art+=own||arms?top.map(c=>inked(find(to,c.i),arm(c))).join(''):inked(find(to),top.map(arm).join(''))}
  return[defs,line(`<g>${move('rotate',[0,step],beat)}${art}</g>`)]}

 function edges(){
  const list=times().map(z=>at(z,all)),{segs,spin}=first.edges,by=new Map(),mid=`${f2(spin.x)} ${f2(spin.y)}`,tints=new Map();
  for(const s of segs){const name=s[4]+' '+s[5];if(!tints.has(name)){const v=list.map(sc=>sc.col(s));tints.set(name,`stroke="${v[0]}">${color('stroke',[v])}`)}const key=tints.get(name);by.has(key)?by.get(key).push(s):by.set(key,[s])}
  const area=fill?`<path d="${outline(segs)}" fill="${far?'#4d4d4d':t[3]}" fill-rule="evenodd"/>`:'';
  return['',`<g>${move('rotate',[`0 ${mid}`,`${step} ${mid}`],beat)}${area}<g fill="none" stroke-width="${f2(first.lw)}" stroke-linecap="round" stroke-linejoin="round">${[...by].map(([key,s])=>`<path d="${edgePath(s)}" ${key}</path>`).join('')}</g></g>`]}

 /* bent copies. Space bends little across a small one, so it can reuse the drawing like any other copy. A large one has every line written out at every moment */
 function bent(){
  const{M,R}=first.k,[vx,vy,vw,vh]=pageOf(cam,w,h);
  /* up close most copies are off the page, so only those on it, or about to be, are written */
  const inView=c=>{if(!c.seen||zoom===1)return c.seen;const[x,y]=c.to(M[0],M[1]),e=c.s*R*2+vw*.1;return x+e>vx&&x-e<vx+vw&&y+e>vy&&y-e<vy+vh};
  const curves=(z,some)=>at(z,some).curves.map(c=>({...c,seen:inView(c)}));
  const seen=new Set();for(const z of times())for(const c of curves(z,all))if(c.seen)seen.add(c.id);
  const lines=zoom>1?first.k.fine():first.k.lines,list=times().map(z=>curves(z,i=>seen.has(i))),e=1e-3;let used=false;
  const poses=tr=>{let last=0;return tr.map(({to})=>{const p=to(M[0],M[1]),a=to(M[0]-e,M[1]),b=to(M[0]+e,M[1]),x=(b[0]-a[0])/2/e,y=(b[1]-a[1])/2/e;last+=((Math.atan2(y,x)-last)%TAU+TAU*1.5)%TAU-Math.PI;return{p,r:last,x,y,s:Math.hypot(x,y)}})};
  const close=(tr,pose)=>tr.every(({to,seen},i)=>!seen||lines.every(l=>l.every((q,j)=>{if(j%4)return true;const{p,x,y}=pose[i],u=q[0]-M[0],v=q[1]-M[1],t=to(q[0],q[1]);return Math.abs(p[0]+x*u-y*v-t[0])<.7/zoom&&Math.abs(p[1]+y*u+x*v-t[1])<.7/zoom})));
  /* the points of a line that make a visible difference at some moment */
  const shape=(l,tr,slack)=>{const keep=new Set();for(let i=0;i<=steps;i+=steps/4)if(tr[i].seen)for(const p of rdp(l.map((q,j)=>[...tr[i].to(q[0],q[1]),j]),slack))keep.add(p[2]);return l.filter((_,j)=>keep.has(j)||!j||j===l.length-1)};
  const write=rough=>list[0].map((c,i)=>{const tr=track(list,i),size=Math.max(...tr.map(c=>c.seen?c.s:0))*R,show=size<40?'':animate('visibility',tr.slice(0,-1).map(c=>c.seen?'visible':'hidden'),beat,true),tint=color(paint,[tr.map(c=>c.c)]),pose=poses(tr);
   if(close(tr,pose)){used=true;const wide=tr.map((c,i)=>[c.lw/pose[i].s]);return`<use href="#s" ${paint}="${c.c}" stroke-width="${thick(wide[0][0])}">${travel(pose.map(o=>o.p),pose.map(o=>[deg(o.r)]),pose.map(o=>[o.s]))}${slim('stroke-width',wide,wide[0][0]*.1,v=>thick(v[0]))}${tint}${show}</use>`}
   const wide=slim('stroke-width',tr.map(c=>[c.lw]),.1,v=>f1(v[0]));
   const d=want=>{const some=lines.filter(l=>want===undefined||!!l.closed===want).map(l=>shape(l,tr,.3*rough/zoom)),rows=thin(tr.map(({to})=>some.flatMap(l=>l.flatMap(p=>to(p[0],p[1]).map(v=>clamp(v,-9999,9999))))),.4);
    const v=rows.map(r=>{let j=0;return some.map(l=>'M'+l.map(()=>f1(r[j++])+' '+f1(r[j++])).join(' ')).join('')});return`d="${v[0]}">${animate('d',v,beat)}`};
   return fill?`<g stroke-width="${f1(c.lw)}">${wide}${show}<path fill="${c.c}" ${d(true)}${tint}</path>${lines.some(l=>!l.closed)?`<path fill="none" ${d(false)}</path>`:''}</g>`:`<path stroke="${c.c}" stroke-width="${f1(c.lw)}" ${d()}${tint}${wide}${show}</path>`}).join('');
  let art=write(1);for(let rough=1.5;art.length>LARGEST&&rough<6;rough*=1.5)art=write(rough);
  return[used?drawing().replace(' id="s"',` id="s" transform="translate(${f3(-M[0])} ${f3(-M[1])})"`):'',line(art)]}

 let[defs,art]=first.edges?edges():first.curves?bent():S.mode==='kaleido'?rosettes():S.mode==='shrink'?shrink():S.mode==='branches'?branches():loose();
 const[px,py,pw,ph]=pageOf(cam,w,h),page=`x="${px}" y="${py}" width="${pw}" height="${ph}"`;
 if(far){const grads=Array.from({length:49},(_,i)=>scene({S,P:0,z:from+1e-7+loop*i/48},w,h).grad);
  defs+=`<radialGradient id="g" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="${f2(first.cor)}">${first.grad.map((s,i)=>`<stop offset="${f3(s[0])}" stop-color="${grads[0][i][1]}">${animate('stop-color',grads.map(g=>g[i][1]),whole)}</stop>`).join('')}</radialGradient><mask id="m" maskUnits="userSpaceOnUse" ${page}>${art}</mask>`;art=`<rect ${page} fill="url(#g)" mask="url(#m)"/>`}
 return`<svg xmlns="http://www.w3.org/2000/svg" viewBox="${px} ${py} ${pw} ${ph}" width="${w}" height="${h}"><defs>${defs}</defs><rect ${page} fill="${t[0]}"/>${art}</svg>`}
