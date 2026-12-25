import{TAU,f2,f3}from'../engine/math.js';
import{tokens}from'../engine/color.js';
import{scene}from'../engine/scene.js';
import{pos,turnBy,phi}from'../engine/motion.js';

/* ---------- SVG file: one path, reused; edge fractals get their straight runs joined and doubles dropped */
export function edgePath(segs){let d='',cx=NaN,cy=NaN,run=null;const seen=new Set(),key=(a,b)=>a<b?a+'|'+b:b+'|'+a;
 const flush=()=>{if(!run)return;const[x,y,X,Y]=run,a=f2(x)+' '+f2(y),b=f2(X)+' '+f2(Y);run=null;if(a===b)return;const q=key(a,b);if(seen.has(q))return;seen.add(q);d+=(cx===a?'':'M'+a)+'L'+b;cx=b};
 for(const s of segs){if(run&&run[2]===s[0]&&run[3]===s[1]){const ax=run[2]-run[0],ay=run[3]-run[1],bx=s[2]-s[0],by=s[3]-s[1];if(Math.abs(ax*by-ay*bx)<1e-7*Math.hypot(ax,ay)*Math.hypot(bx,by)&&ax*bx+ay*by>0){run[2]=s[2];run[3]=s[3];continue}}
  flush();run=[s[0],s[1],s[2],s[3]]}flush();return d}
function nested(sc){const{S,z}=sc; /* each level is one rosette plus links to the next level, so thousands of copies cost a few lines */
 const top=sc.put.filter(c=>c.m===0),lv=sc.put[sc.put.length-1].m,q=.2+.42*pos(S),n=top.length,k=sc.k,deg=r=>f2(((r*180/Math.PI)%360+360)%360),paintAs=sc.fill?'fill':'stroke',kid=`translate(${f3(Math.cos(k.tip)*k.R)} ${f3(Math.sin(k.tip)*k.R)})rotate(${deg(turnBy(S)+phi(S,z))})scale(${f3(q)})`;
 /* by copy and round, every arm needs its own set of levels, since both change the color */
 const own=S.by==='copy'&&!sc.far,arms=S.by==='both',id=(m,b)=>`r${m}${arms?'-'+b:''}`,level=(m,b)=>{const c=sc.put.find(c=>c.m===m&&(!arms||!m||c.i===b)),lw=+c.lw.toPrecision(3);let o='';
  for(let i=0;i<n;i++)o+=`<use href="#s" transform="rotate(${deg(i*TAU/n)})" stroke-width="${lw}"${own||arms&&!m?(m?'':` ${paintAs}="${top[i].c}"`):` ${paintAs}="${c.c}"`}/>`;
  if(m<lv)for(let i=0;i<n;i++)o+=`<use href="#${id(m+1,m?b:i)}" transform="rotate(${deg(i*TAU/n)})${kid}"${own&&!m?` ${paintAs}="${top[i].c}"`:''}/>`;return o};
 let defs='';for(let b=0;b<(arms?n:1);b++)for(let m=lv;m>0;m--)defs+=`<g id="${id(m,b)}">${level(m,b)}</g>`;
 return{defs,use:`<g transform="rotate(${deg(top[0].r)})scale(${f2(top[0].s)})">${level(0)}</g>`}}
export const outline=segs=>{const p=[];for(const s of segs){const q=[s[2],s[3]],b=p[p.length-1],a=p[p.length-2];if(a&&Math.abs((b[0]-a[0])*(q[1]-b[1])-(b[1]-a[1])*(q[0]-b[0]))<1e-6&&(b[0]-a[0])*(q[0]-b[0])+(b[1]-a[1])*(q[1]-b[1])>0)p.pop();p.push(q)}return'M'+p.map(q=>f2(q[0])+' '+f2(q[1])).join('L')+'Z'};
/* the page is the part the camera sees */
export const pageOf=({zoom=1,x=0,y=0},w,h)=>[(-w/2-x)/zoom,(-h/2-y)/zoom,w/zoom,h/zoom].map(v=>+v.toFixed(3));
export function toSVG(run,w,h){
 const[px,py,pw,ph]=pageOf(run,w,h),page=`x="${px}" y="${py}" width="${pw}" height="${ph}"`,S=run.S,sc=scene(run,w,h),t=tokens(S);let defs='',art='';
 if(sc){const cut=sc.far?'#000':t[0];
  if(sc.edges){const sp=sc.edges.spin;if(sc.fill)art+=`<path d="${outline(sc.edges.segs)}" fill="${sc.far?'#4d4d4d':t[3]}" fill-rule="evenodd"/>`;
   const by=new Map();for(const s of sc.edges.segs){const c=sc.col(s);by.has(c)?by.get(c).push(s):by.set(c,[s])}
   art+=`<g fill="none" stroke-width="${f2(sc.lw)}" stroke-linecap="round" stroke-linejoin="round">${[...by].map(([c,s])=>`<path stroke="${c}" d="${edgePath(s)}"/>`).join('')}</g>`;if(sp?.a)art=`<g transform="rotate(${f2(sp.a*180/Math.PI)} ${f2(sp.x)} ${f2(sp.y)})">${art}</g>`}
  else if(sc.curves)art+=`<g stroke-linecap="round" stroke-linejoin="round" ${sc.fill?`stroke="${cut}"`:'fill="none"'}>${curveSVG(sc)}</g>`;
  else{defs+=sc.fill?`<g id="s"><path d="${sc.k.body}"/>${sc.k.veins?`<path fill="none" d="${sc.k.veins}"/>`:''}</g>`:`<path id="s" d="${sc.k.all}"/>`;
   const nest=S.mode==='shrink'?nested(sc):S.mode==='branches'&&tree(sc);if(nest)defs+=nest.defs;
   art+=`<g stroke-linecap="round" stroke-linejoin="round" ${sc.fill?`stroke="${cut}"`:'fill="none"'}>`+(nest?nest.use:sc.put.map(c=>`<use href="#s" transform="${c.x||c.y?`translate(${f2(c.x)} ${f2(c.y)})`:''}rotate(${f2(((c.r*180/Math.PI)%360+360)%360)})scale(${f2(c.s*c.f)}${c.f<0?' '+f2(c.s):''})" ${sc.fill?'fill':'stroke'}="${c.c}" stroke-width="${+c.lw.toPrecision(3)}"${c.a<1?` opacity="${f3(c.a)}"`:''}/>`).join(''))+'</g>'}
  if(sc.far){defs+=`<radialGradient id="g" gradientUnits="userSpaceOnUse" cx="0" cy="0" r="${f2(sc.cor)}">${sc.grad.map(s=>`<stop offset="${f3(s[0])}" stop-color="${s[1]}"/>`).join('')}</radialGradient><mask id="m" maskUnits="userSpaceOnUse" ${page}>${art}</mask>`;art=`<rect ${page} fill="url(#g)" mask="url(#m)"/>`}}
 return`<svg xmlns="http://www.w3.org/2000/svg" viewBox="${px} ${py} ${pw} ${ph}" width="${w}" height="${h}"><defs>${defs}</defs><rect ${page} fill="${t[0]}"/>${art}</svg>`}

function tree(sc){ /* the same trick for branches: a limb is one drawing plus two links to the next limb */
 const S=sc.S,{lv,q,fork,beat}=sc.limb,k=sc.k,top=sc.put.filter(c=>!c.m),deg=r=>f2(r*180/Math.PI),as=sc.fill?'fill':'stroke',own=S.by==='copy'&&!sc.far,arms=S.by==='both',id=(m,b)=>`b${m}${arms?'-'+b:''}`;let defs='';
 for(let b=0;b<(arms?top.length:1);b++)for(let m=lv,any=false;m>=0;m--){const c=sc.put.find(c=>c.m===m&&(!arms||c.i===b));if(!c)continue;defs+=`<g id="${id(m,b)}"><use href="#s" stroke-width="${+c.lw.toPrecision(3)}"${own?'':` ${as}="${c.c}"`}/>${any?[-1,1].map(e=>`<use href="#${id(m+1,b)}" transform="translate(${f3(k.T[0])} ${f3(k.T[1])})rotate(${deg(e*fork+beat(m+1))})scale(${f3(q)})translate(${f3(-k.B[0])} ${f3(-k.B[1])})"/>`).join(''):''}</g>`;any=true}
 return{defs,use:top.map((c,b)=>`<use href="#${id(0,arms?c.i:b)}" transform="rotate(${deg(c.r)})scale(${f2(c.s)})"${own?` ${as}="${c.c}"`:''}/>`).join('')}}
const curveSVG=sc=>{const by=new Map(),n1=v=>+v.toFixed(1),d=l=>'M'+l.map(q=>n1(q[0])+' '+n1(q[1])).join('L');let o='';
 if(sc.fill)return sc.curves.map(c=>`<g stroke-width="${f2(c.lw)}"><path fill="${c.c}" d="${c.L.filter(l=>l.closed).map(d).join('')}"/>${c.L.some(l=>!l.closed)?`<path fill="none" d="${c.L.filter(l=>!l.closed).map(d).join('')}"/>`:''}</g>`).join('');
 for(const c of sc.curves){const k=c.c+'" stroke-width="'+c.lw.toFixed(1);by.set(k,(by.get(k)||'')+c.L.map(d).join(''))}for(const[k,v]of by)o+=`<path stroke="${k}" d="${v}"/>`;return o};
