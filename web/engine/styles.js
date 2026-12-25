/* The nine ways to repeat. Each takes k (the measured drawing), the screen, U (half its shorter side) and
   run (S: the look, P: growth, z: motion, zoom and every: see scene.js), and leaves the number of rounds in run.N.
   A copy holds x, y, scale, rotation, flip, round m, index i of n, and its opacity.
   Copy 0 of round 0 is always the drawing itself, exactly where it was drawn. */
import{TAU,clamp,lerp,ease,dist}from'./math.js';
import{rdp,isClosed}from'./sketch.js';
import{pos,growth,turnBy,phi,period,SEEDS,FLY}from'./motion.js';

const sweep=(P,i,n,A)=>{const p=ease(P*(n+1.5)-i*1);return i?{on:p>0,r:lerp((i-1)*A,i*A,p)}:{on:true,r:0}};
export function bloom(k,w,h,U,run){
 const{S,P,z,zoom}=run;
 const n=S.n,A=TAU/n,g=growth(S),cor=Math.hypot(w,h)/2,tw=turnBy(S),out=[];
 const up=clamp(Math.ceil(Math.log(cor*(S.pen==='fill'?1.8:1.35)/(k.R*U))/Math.log(g)),0,40),down=v=>clamp(Math.ceil(Math.log(k.R*U*v/4)/Math.log(g)),0,40),last=Math.max(up,down(1)),dn=down(zoom);
 run.N=1+last; /* the extra rounds of a close look come with the last one, so the count stays the same */
 /* lines near the center stay on screen however large they get, so the largest round fades out before it goes */
 const whole=Math.floor(z),part=z-whole;
 for(let m=up;m>=-dn-(z>0);m--){const j=Math.abs(m),p=j&&!z?ease(P-Math.min(j,last)):1;if(p<=0)continue;const q=(j?m-Math.sign(m)*(1-p):0)+part;
  for(let i=0;i<n;i++){const a=j?{on:true,r:i*A}:sweep(P,i,n,A);if(a.on)out.push({x:0,y:0,s:U*g**q,r:a.r+q*tw,f:1,m:m-whole,i,n,a:!j?1:z&&m===up?1-part:p})}}
 return out}
export function kaleido(k,w,h,U,run){
 const{S,P,z}=run;
 const n=S.n,A=TAU/n,s1=Math.max(U*(.22+1.2*pos(S)),34/k.R),s=lerp(U,s1,ease(P)),D=k.R*s*1.72,sq=n===4||n===8,cells=[],q=Math.ceil((Math.hypot(w,h)/2+k.R*s)/D)+1,out=[],spin=turnBy(S)*ease(P)+phi(S,z),fr=phi(S,z)/A;let far=0;
 for(let a=-2*q;a<=2*q;a++)for(let b=-2*q;b<=2*q;b++){const x=sq?a*D:(a+b/2)*D,y=sq?b*D:b*D*Math.sqrt(3)/2;if(Math.abs(x)<w/2+k.R*s&&Math.abs(y)<h/2+k.R*s){const m=Math.round(Math.hypot(x,y)/D);cells.push([x,y,m]);far=Math.max(far,m)}}
 run.N=1+far;cells.sort((a,b)=>b[2]-a[2]);
 for(const[x,y,m]of cells){const p=m?ease(P-m):1;if(p<=0)continue;const z=m?(m-1+p)/m:1;
  for(let i=0;i<n;i++)for(const f of[1,-1]){const j=2*i+(f<0),e=m?1:ease(P*(2*n+1.5)-j);if(j&&e<=0)continue;out.push({x:x*z,y:y*z,s,r:(m||f<0?i*A:sweep(P,j,2*n,A/2).r)+f*spin,f,m,i,n,fr,a:m?p:j?e:1})}}
 return out}
export function shrink(k,w,h,U,run){
 const{S,P,z}=run;
 const n=S.n,A=TAU/n,q=.2+.42*pos(S);let nodes=1,lv=0,tot=1;while(lv<6&&(tot+nodes*n)*n<8000&&q**(lv+1)>.008){nodes*=n;tot+=nodes;lv++}
 let reach=0;for(let i=0;i<=lv;i++)reach+=q**i;const s0=Math.min(w*.47,h*.44)/(k.R*reach),out=[];run.N=1+lv;
 const turn=phi(S,z),fr=turn/A;let row=[{x:0,y:0,s:lerp(U,s0,ease(P)),r:turn,b:0}];
 for(let m=0;m<=lv&&P>m-1e-9;m++){const next=[],p=m?ease(P-m):1;if(p<=0)break;for(const o of row)for(let i=0;i<n;i++){const v=m||turn?{on:true,r:o.r+i*A}:sweep(P,i,n,A);if(!v.on)continue;const b=m?o.b:i;out.push({x:o.x,y:o.y,s:o.s*p||1e-3,r:v.r,f:1,m,i:b,n,fr,a:p});
   if(m<lv){const t=o.r+i*A+k.tip;next.push({x:o.x+Math.cos(t)*k.R*o.s,y:o.y+Math.sin(t)*k.R*o.s,s:o.s*q,r:o.r+i*A+turnBy(S)+turn,b})}}row=next}
 return out}
/* Sunflower: seeds pushed out from the middle, each turned by the golden angle from the last. 13 steps later the pattern repeats */
export const GOLD=TAU*(1-1/1.6180339887);
export function sunflower(k,w,h,U,run){
 const{S,P,z}=run;
 const count=30*S.n,cor=Math.hypot(w,h)/2,c=cor*1.06/Math.sqrt(count),turn=GOLD+.12*Math.sin(S.tw.sunflower*TAU),st=z*SEEDS,W=Math.floor(st),f=st-W,back=13*turn-TAU*Math.round(13*turn/TAU),out=[];run.N=9;
 for(let i=count;i>=0;i--){const v=i+f,p=z||!i?1:ease(P-1-7*Math.sqrt(i/count));if(p<=0)continue;const rr=Math.sqrt(v/count),j=i-W,a=j*turn+back/13*st,q=z||i?1:ease(P),s=lerp(U,c*(.75+1.3*pos(S))*(.6+.6*rr)*Math.min(1,.5+v*.25)/k.half*p,q),rot=(a+Math.PI/2)*q,x=c*Math.sqrt(v),C=Math.cos(rot)*s*q,D=Math.sin(rot)*s*q;
  out.push({x:x*Math.cos(a)-(k.M[0]*C-k.M[1]*D),y:x*Math.sin(a)-(k.M[0]*D+k.M[1]*C),s,r:rot,f:1,v:rr*8,i:((j%13)+13)%13,n:13,a:p})}
 return out}

/* Branches: the drawing goes out in every direction, and two smaller ones fork from every tip */
export function branches(k,w,h,U,run){
 const{S,P,z}=run;
 const n=S.n,A=TAU/n,q=.35+.4*pos(S),fork=S.tw.branches*Math.PI,L=dist(k.T,k.B);let lv=0;while(lv<8&&n*(2**(lv+2)-1)<5000&&q**(lv+1)>.012)lv++;run.N=1+lv;
 const s0=Math.min(w*.48,h*.44)/(k.R+L*q/(1-q)*.94),turn=phi(S,z),fr=turn/A,beat=m=>.1*(Math.sin(2*TAU*z/period(S)-m*.7)+Math.sin(m*.7)),out=[];run.limb={lv,q,fork,beat};
 let row=[];for(let i=0;i<n;i++){const v=turn?{on:true,r:i*A}:sweep(P,i,n,A);if(v.on)row.push({x:0,y:0,s:lerp(U,s0,ease(P)),r:v.r+turn,b:i})}
 for(let m=0;m<=lv;m++){const next=[],p=m?ease(P-m):1;if(p<=0)break;const grown=m<lv?ease(P-m-1):0;
  for(const o of row){out.push({x:o.x,y:o.y,s:o.s,r:o.r,f:1,m,i:o.b,n,fr,a:p});if(grown<=0)continue;const C=Math.cos(o.r)*o.s,D=Math.sin(o.r)*o.s,X=o.x+k.T[0]*C-k.T[1]*D,Y=o.y+k.T[0]*D+k.T[1]*C;
   for(const e of[-1,1]){const r=o.r+e*fork+beat(m+1),s=o.s*q*grown,c=Math.cos(r)*s,d=Math.sin(r)*s;next.push({x:X-(k.B[0]*c-k.B[1]*d),y:Y-(k.B[0]*d+k.B[1]*c),s,r,b:o.b})}}row=next}
 return out}

/* Paper dragon: fold a strip of paper in half again and again, then open every fold to a right angle. Each round is the
   whole body so far, swung out from its own tip, so the copies always join end to end */
const FOLDS={3:3,4:4,5:5,6:6,8:7,12:8};
export function body(a,b,rounds,open){let p=[a,b];for(let m=1;m<=rounds;m++){const[ex,ey]=p[p.length-1],t=open(m),c=Math.cos(t),d=Math.sin(t);for(let j=p.length-2;j>=0;j--){const x=p[j][0]-ex,y=p[j][1]-ey;p.push([ex+x*c-y*d,ey+x*d+y*c])}}return p}
export function dragon(k,w,h,U,run){
 const{S,P,z}=run;
 const rounds=FOLDS[S.n],beat=(1-Math.cos(TAU*z/period(S)))/2,turn=Math.PI/2+.66*Math.sin(S.tw.dragon*TAU)-.2*beat,now=Math.min(rounds,Math.floor(P)+1),L=Math.max(.02,dist(k.T,k.B)),lie=Math.atan2(k.T[1]-k.B[1],k.T[0]-k.B[0]);run.N=rounds;
 const p=body(k.B,k.T,now,m=>(Math.PI-turn)*(m===now?ease(P-m+1):1));let a=1e9,b=1e9,c=-1e9,d=-1e9;for(const q of p){a=Math.min(a,q[0]);b=Math.min(b,q[1]);c=Math.max(c,q[0]);d=Math.max(d,q[1])}
 const fit=Math.min(w*.88/Math.max(L,c-a),h*.76/Math.max(L,d-b)),f=lerp(Math.min(U,fit),fit,ease(P/3)),q=ease(P/1.5),cx=(a+c)/2*q,cy=(b+d)/2*q,s=f*lerp(1,.55+.9*pos(S),q),mx=(k.B[0]+k.T[0])/2,my=(k.B[1]+k.T[1])/2,count=p.length-1,half=2**(now-1),out=[];
 for(let i=0;i<count;i++){const r=i?Math.atan2(p[i+1][1]-p[i][1],p[i+1][0]-p[i][0])-lie:0,C=Math.cos(r)*s,D=Math.sin(r)*s;
  out.push({x:((p[i][0]+p[i+1][0])/2-cx)*f-(mx*C-my*D),y:((p[i][1]+p[i+1][1])/2-cy)*f-(mx*D+my*C),s,r,f:1,turn:i/2**rounds-z/period(S),i,n:2**rounds,a:i>=half?ease((P-now+1)*2):1})}
 return out}

/* Infinite disk: a tiling of the curved plane, where equal tiles look smaller and smaller toward the rim.
   A move of that plane is z -> (az+b)/(b*z+a*), kept as [a,b]. Flying one tile over brings back the same picture */
const cm=(p,q)=>[p[0]*q[0]-p[1]*q[1],p[0]*q[1]+p[1]*q[0]],cj=q=>[q[0],-q[1]],ca=(p,q)=>[p[0]+q[0],p[1]+q[1]];
const move=([a,b],[c,d])=>[ca(cm(a,c),cm(b,cj(d))),ca(cm(a,d),cm(b,cj(c)))],spinBy=v=>[[Math.cos(v/2),Math.sin(v/2)],[0,0]],slide=d=>[[Math.cosh(d/2),0],[Math.sinh(d/2),0]];
const at0=([a,b],x,y)=>{const nr=a[0]*x-a[1]*y+b[0],ni=a[0]*y+a[1]*x+b[1],er=b[0]*x+b[1]*y+a[0],ei=b[0]*y-b[1]*x-a[1],q=er*er+ei*ei;return[(nr*er+ni*ei)/q,(ni*er-nr*ei)/q]};
const PLANES={};
function plane(p){if(PLANES[p])return PLANES[p];const q={3:8,4:5,5:4,6:4}[p]||3,r=Math.acosh(Math.cos(Math.PI/q)/Math.sin(Math.PI/p)),seen=new Set(),tiles=[[spinBy(0),0]],key=g=>{const c=at0(g,0,0);return Math.round(c[0]*700)+'|'+Math.round(c[1]*700)};seen.add(key(tiles[0][0]));
 let row=tiles.slice();for(let d=1;d<16&&row.length&&tiles.length<900;d++){const next=[];for(const[g]of row)for(let k=0;k<p;k++){const t=move(move(move(g,spinBy(k*TAU/p)),slide(2*r)),spinBy(Math.PI)),id=key(t);if(seen.has(id)||1/(t[0][0]**2+t[0][1]**2)<.006)continue;seen.add(id);next.push([t,d])}tiles.push(...next);row=next}
 return PLANES[p]={r,tiles,deep:tiles[tiles.length-1][1]}}
export function disk(k,w,h,U,run){
 const{S,P,z,zoom,every}=run;
 const p=S.n,A=TAU/p,{r,tiles,deep}=plane(p),Rd=Math.min(w,h)*.485,odd=p%2?Math.PI/p:0,fly=z*FLY,e=fly-Math.round(fly),view=move(move(spinBy(-odd/2),slide(2*r*e)),spinBy(odd*(e+.5))),size=lerp(U/Rd,Math.tanh(r/2)*(.62+.8*pos(S))/k.R,ease(P)),lean=S.tw.disk*A*ease(P),out=[],late=Math.min(1,7/deep);run.N=1+Math.min(7,deep);
 for(const[j,[g,m]]of tiles.entries()){const grown=m&&!z?ease(P-1-(m-1)*late):1;if(grown<=0)continue;const G=move(view,g),big=1/(G[0][0]**2+G[0][1]**2),px=big*size*k.R*Rd*zoom;if(px<1.3&&!every)continue;const o=at0(G,0,0),v=Math.atanh(Math.min(.9999,Math.hypot(...o)))/r,skip=fewer(px,zoom);
  for(let i=0;i<p;i++){if(every&&!every(j*p+i))continue;const t=m||z?{on:true,r:i*A}:sweep(P,i,p,A);if(!t.on)continue;const C=Math.cos(t.r+lean)*size*grown,D=Math.sin(t.r+lean)*size*grown,to=(x,y)=>{const q=at0(G,x*C-y*D,x*D+y*C);return[q[0]*Rd,q[1]*Rd]},mid=to(k.T[0]*.6,k.T[1]*.6);
   out.push({...(every?{id:j*p+i,to,seen:px>=1.3}:{L:bend(k,to,skip)}),v,turn:Math.atan2(mid[1],mid[0])/TAU,s:big*size*Rd*grown,a:grown})}}
 return out.reverse()}
/* small copies need only some of the drawing's points, and large ones up close need the finer lines, which is 0 */
const fewer=(size,zoom)=>size<7?5:size<16?3:size<40?2:zoom>1&&size>70?0:1;
const bend=(k,to,few)=>(few?k.lines:k.fine()).map(l=>{const o=[],skip=few||1;for(let i=0;i<l.length;i+=skip)o.push(to(l[i][0],l[i][1]));if((l.length-1)%skip)o.push(to(...l[l.length-1]));o.closed=l.closed;return o});

/* Two whirlpools: rows of copies wind out of one point and into the other, with the drawing itself in the middle */
export function whirl(k,w,h,U,run){
 const{S,P,z,zoom,every}=run;
 const n=Math.max(4,S.n),A=TAU/n,tall=h>w*1.15,Rw=Math.max(w,h)/2*.618,gap=.92*A,size=A*(.3+.52*pos(S))/k.half,f=z-Math.floor(z),W=Math.floor(z),lean=S.tw.whirl,rows=Math.ceil((4.6+Math.log(zoom))/gap),out=[],q0=ease(P);run.N=1+Math.min(8,Math.ceil(4.6/gap));
 for(let m=-rows;m<=rows;m++)for(let i=0;i<n;i++){const id=(m+rows)*n+i;if(every&&!every(id))continue;let c=i>n/2?i-n:i;const first=!m&&!i,p=first||z?1:ease(P-Math.min(8,Math.abs(m)*.8+Math.abs(c)*.6));if(p<=0)continue;
  const u0=(m+f)*gap,v0=(c+(m+f)*lean)*A,g=size*p,to=(x,y)=>{let a=x-k.M[0],b=y-k.M[1];if(tall)[a,b]=[b,-a];const e=Math.exp(u0+a*g),t=v0+b*g,X=e*Math.cos(t),Y=e*Math.sin(t),d=(X+1)**2+Y*Y||1e-9;let r=[(X*X+Y*Y-1)/d*Rw,2*Y/d*Rw];if(tall)r=[-r[1],r[0]];return first&&!z&&q0<1?[lerp(x*U,r[0],q0),lerp(y*U,r[1],q0)]:r};
  const mid=to(k.M[0],k.M[1]),far=Math.hypot(...mid),e=Math.exp(u0),s=g*2*e/((e*Math.cos(v0)+1)**2+(e*Math.sin(v0))**2)*Rw,span=s*k.half,near=span*zoom;const seen=!(far>Math.hypot(w,h)/2+span*2.2||span>Math.max(w,h)*1.6||near<1);if(!seen&&!every)continue;
  out.push({...(every?{id,to,seen}:{L:bend(k,to,fewer(near,zoom))}),v:m+f,i,n,s:first&&!z?lerp(U,s,q0):s,a:p})}
 return out}
function motif(k){ /* the longest stroke, simplified to a few straight pieces, running from 0,0 to 1,0 */
 let p=k.raw.reduce((a,b)=>b.length>a.length?b:a);if(p.length<2)return null;
 if(isClosed(p)){let j=0;p.forEach((q,i)=>{if(dist(q,p[0])>dist(p[j],p[0]))j=i});p=p.slice(0,j+1)}
 let e=.03,q=rdp(p,e);while(q.length>7){e*=1.25;q=rdp(p,e)}
 if(q[q.length-1][0]<q[0][0])q=q.slice().reverse();
 const a=q[0],b=q[q.length-1],L2=dist(a,b)**2;if(L2<1e-4||q.length<3)return null;const dx=b[0]-a[0],dy=b[1]-a[1];
 let u=q.map(c=>[((c[0]-a[0])*dx+(c[1]-a[1])*dy)/L2,((c[1]-a[1])*dx-(c[0]-a[0])*dy)/L2]);
 const tall=Math.max(...u.map(c=>Math.abs(c[1])));if(tall<.2)u=u.map(c=>[c[0],c[1]*.2/tall]); /* a nearly straight line still needs a bump to grow from */
 for(let t=0;t<40&&Math.max(...u.slice(1).map((c,i)=>dist(c,u[i])))>.72;t++)u=u.map(c=>[c[0]*.94+c[0]*.06*(c[0]>1||c[0]<0?0:1),c[1]*.93]);
 u[u.length-1]=[1,0];return{u,shown:q}}
function build(v,n,d,t){ /* n sides, d rounds, the last round risen by t from flat to full */
 const j=v.length-1;let segs=[];for(let i=0;i<n;i++){const a=i*TAU/n-Math.PI/2-Math.PI/n,b=a+TAU/n;segs.push([Math.cos(a),Math.sin(a),Math.cos(b),Math.sin(b),i,0])}
 for(let r=0;r<d;r++){const f=r===d-1?t:1,o=[];for(const[x,y,X,Y,i,q]of segs){const dx=X-x,dy=Y-y;let px=x,py=y;for(let c=1;c<=j;c++){const vx=lerp(c/j,v[c][0],f),vy=v[c][1]*f,nx=c===j?X:x+vx*dx-vy*dy,ny=c===j?Y:y+vx*dy+vy*dx;o.push([px,py,nx,ny,i,r?q:c-1]);px=nx;py=ny}}segs=o}
 return segs}
let fitted={};
export function edges(k,w,h,U,run){
 const{S,P,z}=run;
 const M=motif(k);if(!M)return null;const n=Math.min(S.n,12),v=M.u,j=v.length-1,want=1+Math.round(pos(S)*5);let d=1;while(d<want&&n*j**(d+1)<=50000)d++;run.N=d;
 const key=[n,d,w,h].join();if(fitted.k!==k||fitted.key!==key){let a=1e9,b=1e9,c=-1e9,e=-1e9;for(const s of build(v,n,d,1)){a=Math.min(a,s[0]);b=Math.min(b,s[1]);c=Math.max(c,s[0]);e=Math.max(e,s[1])}fitted={k,key,f:Math.min(w*.9/(c-a||1),h*.82/(e-b||1)),x:(a+c)/2,y:(b+e)/2}}
 const F=fitted,at=(x,y)=>[(x-F.x)*F.f,(y-F.y)*F.f],full=Math.min(d,Math.floor(P)+1);
 const spin={a:phi(S,z),x:-F.x*F.f,y:-F.y*F.f,fr:phi(S,z)/(TAU/n)};
 if(P>=d&&F.segs)return{segs:F.segs,n,spin};
 const segs=build(v,n,full,P>=d?1:P<1?1:ease(P-Math.floor(P))).map(s=>[...at(s[0],s[1]),...at(s[2],s[3]),s[4],s[5]]);
 if(P>=d)F.segs=segs;if(P>=1)return{segs,n,spin};
 const q=ease(P*2),part=segs.filter(s=>s[4]===0||P*2-1>(s[4]-1)/(n-1||1)).map(s=>{if(s[4])return s;const a=M.shown[s[5]],b=M.shown[s[5]+1];return[lerp(a[0]*U,s[0],q),lerp(a[1]*U,s[1],q),lerp(b[0]*U,s[2],q),lerp(b[1]*U,s[3],q),0,s[5]]});
 return{segs:part,n,raw:1-ease(P*5),young:true}}
