import{TAU,f2,f3}from'../engine/math.js';
import{tokens}from'../engine/color.js';
import{scene}from'../engine/scene.js';
import{pos,turnBy,phi}from'../engine/motion.js';

/* ---------- SVG file: one path, reused; edge fractals get their straight runs joined and doubles dropped */
export function edgePath(segs){let d='',cx=NaN,cy=NaN,run=null;const seen=new Set(),key=(a,b)=>a<b?a+'|'+b:b+'|'+a;
 const flush=()=>{if(!run)return;const[x,y,X,Y]=run,a=f2(x)+' '+f2(y),b=f2(X)+' '+f2(Y);run=null;if(a===b)return;const q=key(a,b);if(seen.has(q))return;seen.add(q);d+=(cx===a?'':'M'+a)+'L'+b;cx=b};
 for(const s of segs){if(run&&run[2]===s[0]&&run[3]===s[1]){const ax=run[2]-run[0],ay=run[3]-run[1],bx=s[2]-s[0],by=s[3]-s[1];if(Math.abs(ax*by-ay*bx)<1e-7*Math.hypot(ax,ay)*Math.hypot(bx,by)&&ax*bx+ay*by>0){run[2]=s[2];run[3]=s[3];continue}}
  flush();run=[s[0],s[1],s[2],s[3]]}flush();return d}
/* Styles whose copies hang on each other: a few links stand in for thousands of copies. The screen lays down every copy of one level before
   the next, so each level is drawn on its own. The color and line set around its links reach the copies at the end */
const fine=v=>+v.toFixed(5),angle=r=>fine(((r*180/Math.PI)%360+360)%360); /* a slip here grows with every link */
const levels=(sc,last,draw)=>{const{S,put,fill}=sc,own=S.by==='both'||S.by==='copy'&&!sc.far,top=put.filter(c=>!c.m),inked=(c,art)=>`<g ${fill?'fill':'stroke'}="${c.c}" stroke-width="${+c.lw.toPrecision(3)}">${art}</g>`;let o='';
 for(let m=0;m<=last;m++){const row=put.filter(c=>c.m===m);o+=own?top.map(t=>inked(row.find(c=>c.i===t.i),draw(m,t))).join(''):inked(row[0],top.map(t=>draw(m,t)).join(''))}return o};
function nested(sc){
 const{S,z,put}=sc,top=put.filter(c=>!c.m),n=top.length,last=put[put.length-1].m,k=sc.k,q=.2+.42*pos(S),out=`translate(${fine(Math.cos(k.tip)*k.R)} ${fine(Math.sin(k.tip)*k.R)})rotate(${angle(turnBy(S)+phi(S,z))})scale(${fine(q)})`;
 const part=(i,d)=>`<use href="#${d?'r'+(d-1):'s'}" transform="rotate(${angle(i*TAU/n)})${d?out:''}"/>`;
 /* r0 is one rosette, r1 a rosette of those, and so on */
 let defs='';for(let d=0;d<last;d++)defs+=`<g id="r${d}">${top.map((_,i)=>part(i,d)).join('')}</g>`;
 return{defs,use:`<g transform="rotate(${angle(top[0].r)})scale(${fine(top[0].s)})">${levels(sc,last,(m,t)=>part(t.i,m))}</g>`}}
function tree(sc){
 const{lv,q,fork,beat}=sc.limb,k=sc.k,limb=(m,to)=>m===to?'s':`b${to}-${m}`;let defs=''; /* from level m out to one level */
 for(let to=1;to<=lv;to++)for(let m=to-1;m>=0;m--)defs+=`<g id="${limb(m,to)}">${[-1,1].map(e=>`<use href="#${limb(m+1,to)}" transform="translate(${fine(k.T[0])} ${fine(k.T[1])})rotate(${angle(e*fork+beat(m+1))})scale(${fine(q)})translate(${fine(-k.B[0])} ${fine(-k.B[1])})"/>`).join('')}</g>`;
 return{defs,use:levels(sc,lv,(m,t)=>`<use href="#${limb(0,m)}" transform="rotate(${angle(t.r)})scale(${fine(t.s)})"/>`)}}
export const outline=segs=>{const p=[];for(const s of segs){const q=[s[2],s[3]],b=p[p.length-1],a=p[p.length-2];if(a&&Math.abs((b[0]-a[0])*(q[1]-b[1])-(b[1]-a[1])*(q[0]-b[0]))<1e-6&&(b[0]-a[0])*(q[0]-b[0])+(b[1]-a[1])*(q[1]-b[1])>0)p.pop();p.push(q)}return'M'+p.map(q=>f2(q[0])+' '+f2(q[1])).join('L')+'Z'};
/* the page is the part the camera sees */
export const pageOf=({zoom=1,x=0,y=0},w,h)=>[(-w/2-x)/zoom,(-h/2-y)/zoom,w/zoom,h/zoom].map(v=>+v.toFixed(3));
export function toSVG(run,w,h){
 const[px,py,pw,ph]=pageOf(run,w,h),page=`x="${px}" y="${py}" width="${pw}" height="${ph}"`,S=run.S,linked=S.mode==='shrink'||S.mode==='branches',sc=scene(linked?{...run,every:()=>true}:run,w,h),t=tokens(S);let defs='',art='';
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

const curveSVG=sc=>{const by=new Map(),n1=v=>+v.toFixed(1),d=l=>'M'+l.map(q=>n1(q[0])+' '+n1(q[1])).join('L');let o='';
 if(sc.fill)return sc.curves.map(c=>`<g stroke-width="${f2(c.lw)}"><path fill="${c.c}" d="${c.L.filter(l=>l.closed).map(d).join('')}"/>${c.L.some(l=>!l.closed)?`<path fill="none" d="${c.L.filter(l=>!l.closed).map(d).join('')}"/>`:''}</g>`).join('');
 for(const c of sc.curves){const k=c.c+'" stroke-width="'+c.lw.toFixed(1);by.set(k,(by.get(k)||'')+c.L.map(d).join(''))}for(const[k,v]of by)o+=`<path stroke="${k}" d="${v}"/>`;return o};
