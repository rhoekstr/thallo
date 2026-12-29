/* Draws a scene on a canvas and returns the scene. px is pixels for each point. run may say where the camera is: zoom, and x and y from the middle. layer holds the spare canvas used when color follows distance. */
import{tokens}from'../engine/color.js';
import{scene}from'../engine/scene.js';

const shared={c:null};
export function paint(ctx,run,w,h,px,layer=shared){
 const S=run.S,sc=scene(run,w,h),t=tokens(S);ctx.setTransform(1,0,0,1,0,0);ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';ctx.fillStyle=t[0];ctx.fillRect(0,0,ctx.canvas.width,ctx.canvas.height);if(!sc)return null;
 let g=ctx;if(sc.far){const c=layer.c||(layer.c=document.createElement('canvas'));if(c.width!==ctx.canvas.width||c.height!==ctx.canvas.height){c.width=ctx.canvas.width;c.height=ctx.canvas.height}g=c.getContext('2d');g.setTransform(1,0,0,1,0,0);g.globalAlpha=1;g.globalCompositeOperation='source-over';g.clearRect(0,0,c.width,c.height)}
 g.lineJoin=g.lineCap='round';const{zoom=1,x:mx=0,y:my=0}=run,W=w*px/2,H=h*px/2,X=W+mx*px,Y=H+my*px;px*=zoom;
 const cut=()=>{if(sc.far)g.globalCompositeOperation='destination-out';else g.strokeStyle=t[0]},back=()=>{if(sc.far)g.globalCompositeOperation='source-over'};
 if(sc.edges){const{segs,raw}=sc.edges;
  if(raw>0){g.setTransform(sc.U*px,0,0,sc.U*px,X,Y);g.globalAlpha=raw;g.strokeStyle=sc.col([0,0,0,0,0,0]);g.lineWidth=sc.lw/sc.U;g.stroke(new Path2D(sc.k.all));g.globalAlpha=1-raw}
  g.setTransform(px,0,0,px,X,Y);const sp=sc.edges.spin;if(sp?.a){g.translate(sp.x,sp.y);g.rotate(sp.a);g.translate(-sp.x,-sp.y)}
  if(sc.fill){g.beginPath();g.moveTo(segs[0][0],segs[0][1]);for(const s of segs)g.lineTo(s[2],s[3]);g.fillStyle=sc.far?'rgba(255,255,255,.3)':t[3];g.fill('evenodd')}
  const key=sc.far?0:S.by==='copy'?4:S.by==='both'?6:5;if(segs.key!==key){segs.key=key;const by=segs.by=new Map();for(const s of segs){const c=key===6?s[4]*99+s[5]:key?s[key]:0;let p=by.get(c);if(!p)by.set(c,p={p:new Path2D,s,x:NaN,y:NaN});if(p.x!==s[0]||p.y!==s[1])p.p.moveTo(s[0],s[1]);p.p.lineTo(s[2],s[3]);p.x=s[2];p.y=s[3]}}
  g.lineWidth=sc.lw;for(const p of segs.by.values()){g.strokeStyle=sc.col(p.s);g.stroke(p.p)}g.globalAlpha=1
 }else if(sc.curves){g.setTransform(px,0,0,px,X,Y);
  for(const c of sc.curves){if(zoom>1){const[x,y]=c.L[0][0],edge=4*sc.k.R*c.s*px;if(Math.abs(X+x*px-W)>W+edge||Math.abs(Y+y*px-H)>H+edge)continue}g.globalAlpha=c.a;g.lineWidth=c.lw;const run=want=>{g.beginPath();let some=false;for(const l of c.L)if(want===undefined||!!l.closed===want){some=true;g.moveTo(l[0][0],l[0][1]);for(let i=1;i<l.length;i++)g.lineTo(l[i][0],l[i][1])}return some};
   if(sc.fill){g.fillStyle=c.c;if(run(true))g.fill();cut();run();g.stroke();back()}else{g.strokeStyle=c.c;run();g.stroke()}}g.globalAlpha=1
 }else{const body=new Path2D(sc.k.body),veins=sc.k.veins&&new Path2D(sc.k.veins),all=new Path2D(sc.k.all);
  for(const c of sc.put){const q=c.s*px,edge=sc.k.R*q;if(Math.abs(X+c.x*px-W)>W+edge||Math.abs(Y+c.y*px-H)>H+edge)continue;const a=Math.cos(c.r)*q,b=Math.sin(c.r)*q;g.setTransform(a*c.f,b*c.f,-b,a,X+c.x*px,Y+c.y*px);g.lineWidth=c.lw;g.globalAlpha=c.a;
   if(sc.fill){g.fillStyle=g.strokeStyle=c.c;g.fill(body);cut();g.stroke(body);if(veins)g.stroke(veins);back()}
   else{g.strokeStyle=c.c;g.stroke(all)}}g.globalAlpha=1}
 if(sc.far){g.setTransform(1,0,0,1,0,0);g.globalCompositeOperation='source-in';const r=g.createRadialGradient(X,Y,0,X,Y,sc.cor*px);sc.grad.forEach(s=>r.addColorStop(...s));g.fillStyle=r;g.fillRect(0,0,g.canvas.width,g.canvas.height);ctx.drawImage(g.canvas,0,0)}
 return sc;
}
