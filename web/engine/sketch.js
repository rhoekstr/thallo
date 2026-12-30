import{TAU,clamp,dist,f3,curve}from'./math.js';

/* ---------- Turning raw strokes into clean paths */
export function rdp(p,e){if(p.length<3)return p;const a=p[0],b=p[p.length-1],L=dist(a,b);let m=0,k=0;
 for(let i=1;i<p.length-1;i++){const d=L<1e-9?dist(p[i],a):Math.abs((b[0]-a[0])*(a[1]-p[i][1])-(a[0]-p[i][0])*(b[1]-a[1]))/L;if(d>m){m=d;k=i}}
 return m>e?[...rdp(p.slice(0,k+1),e).slice(0,-1),...rdp(p.slice(k),e)]:[a,b]}
export const isClosed=p=>{if(p.length<4)return false;let L=0;for(let i=1;i<p.length;i++)L+=dist(p[i-1],p[i]);return dist(p[0],p[p.length-1])<Math.min(.16,L*.12)};
function resample(p,step){const o=[p[0]];let c=p[0],need=step;for(let i=1;i<p.length;i++){let d=dist(c,p[i]);while(d>=need){const t=need/d;c=[c[0]+(p[i][0]-c[0])*t,c[1]+(p[i][1]-c[1])*t];o.push(c);d-=need;need=step}need-=d;c=p[i]}
 if(dist(o[o.length-1],p[p.length-1])>1e-6)o.push(p[p.length-1]);return o}
function clean(raw){
 if(raw.length<2||raw.every(q=>dist(q,raw[0])<.01)){const c=raw[0];return{p:curve(t=>[c[0]+.05*Math.cos(t*TAU),c[1]+.05*Math.sin(t*TAU)],10).slice(0,-1),closed:true}}
 const closed=isClosed(raw);let p=resample(raw,.03);if(closed)p.pop();const n=p.length;
 for(let k=0;k<6;k++)p=p.map((q,i)=>{if(!closed&&(i===0||i===n-1))return q;const a=p[(i-1+n)%n],b=p[(i+1)%n];return[(a[0]+2*q[0]+b[0])/4,(a[1]+2*q[1]+b[1])/4]});
 if(closed)p=[...p,p[0]];
 const h=closed?Math.floor(p.length/2):0;
 p=closed?[...rdp(p.slice(0,h+1),.012).slice(0,-1),...rdp(p.slice(h),.012)]:rdp(p,.012);
 if(closed)p=p.slice(0,-1);
 return{p,closed};
}
function pathD({p,closed}){let d='M'+f3(p[0][0])+' '+f3(p[0][1]);const n=p.length,g=i=>closed?p[(i+n)%n]:p[clamp(i,0,n-1)];
 for(let i=0;i<(closed?n:n-1);i++){const a=g(i-1),b=g(i),c=g(i+1),e=g(i+2);
  if(n>2){const k=dist(b,c)/3,u=Math.max(dist(a,c),1e-6),w=Math.max(dist(b,e),1e-6);d+='C'+[b[0]+(c[0]-a[0])/u*k,b[1]+(c[1]-a[1])/u*k,c[0]-(e[0]-b[0])/w*k,c[1]-(e[1]-b[1])/w*k,c[0],c[1]].map(f3).join(' ')}
  else d+='L'+f3(c[0])+' '+f3(c[1])}
 return d+(closed?'Z':'')}

/* the same curve as pathD, as plain points, for the styles that bend space */
function flat({p,closed},cuts=6){const n=p.length,g=i=>closed?p[(i+n)%n]:p[clamp(i,0,n-1)],o=[p[0]];if(n<3)return closed?[...p,p[0]]:p;
 for(let i=0;i<(closed?n:n-1);i++){const a=g(i-1),b=g(i),c=g(i+1),e=g(i+2),k=dist(b,c)/3,u=Math.max(dist(a,c),1e-6),w=Math.max(dist(b,e),1e-6),x=[b[0]+(c[0]-a[0])/u*k,b[1]+(c[1]-a[1])/u*k],y=[c[0]-(e[0]-b[0])/w*k,c[1]-(e[1]-b[1])/w*k];
  for(let j=1;j<=cuts;j++){const t=j/cuts,v=1-t;o.push([0,1].map(d=>v*v*v*b[d]+3*v*v*t*x[d]+3*v*t*t*y[d]+t*t*t*c[d]))}}return o}
/* nearly straight: filling it would show nothing, because the line cut around a filled shape covers what little is inside */
const narrow=({p})=>{const far=a=>p.reduce((m,q)=>dist(q,a)>dist(m,a)?q:m),a=far(p[0]),b=far(a),L=dist(a,b),off=p.map(q=>((b[0]-a[0])*(q[1]-a[1])-(b[1]-a[1])*(q[0]-a[0]))/(L||1));return Math.max(...off)-Math.min(...off)<Math.min(.025,L*.2)};
/* Measure a drawing. live is the line still under the finger, if any. Finished drawings are measured once and remembered */
const known=new WeakMap();
export function sketch(strokes,live){
 const raw=live?[...strokes,live]:strokes;if(!raw.length)return null;
 if(!live&&known.has(strokes))return known.get(strokes);
 const c=raw.map(r=>clean(r)),any=c.some(x=>x.closed);let R=.02,tip=0,T=[0,-.02],B=null,box=[9,9,-9,-9];
 for(const x of c)for(const q of x.p){const r=Math.hypot(...q);if(r>R){R=r;tip=Math.atan2(q[1],q[0]);T=q}if(!B||r<Math.hypot(...B))B=q;box=[Math.min(box[0],q[0]),Math.min(box[1],q[1]),Math.max(box[2],q[0]),Math.max(box[3],q[1])]}
 const M=[(box[0]+box[2])/2,(box[1]+box[3])/2],step=Math.max(.012,R*.06),lines=c.map(x=>{const l=resample(flat(x),step);l.closed=x.closed||!any;return l}),half=Math.max(.03,...lines.flat().map(q=>dist(q,M)));
 const k={body:c.filter(x=>x.closed||!any).map(pathD).join(''),veins:any?c.filter(x=>!x.closed).map(pathD).join(''):'',all:c.map(pathD).join(''),thin:c.filter(x=>x.closed||!any).every(narrow),R,tip,raw,lines,M,half,T,B};
 /* the same lines with four times the points, for a close look */
 let fine;k.fine=()=>fine??=c.map((x,i)=>{const l=resample(flat(x,24),step/4);l.closed=lines[i].closed;return l});
 if(!live)known.set(strokes,k);return k;
}
