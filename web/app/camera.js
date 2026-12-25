/* The camera: pinch to come closer. It never shows past the edge of the screen, so at 1 the piece sits exactly in the middle.
   zoom is how close it is. x and y are how far the middle of the piece has moved from the middle of the screen. */
import{clamp,ease}from'../engine/math.js';
import{CAMERA}from'../engine/design.js';
import{A,art,still}from'./state.js';
import{ask}from'./stage.js';

export const HOME={zoom:1,x:0,y:0};
/* from this view, zoom while the piece under one spot goes with it to another. Spots are measured from the middle of the screen */
export function aim(from,zoom,at=[0,0],to=at){
 const z=clamp(zoom,1,CAMERA.closest),k=z/from.zoom,hold=(v,side)=>clamp(v,-side/2*(z-1),side/2*(z-1));
 A.cam=z===1?HOME:{zoom:z,x:hold(to[0]-(at[0]-from.x)*k,art.clientWidth),y:hold(to[1]-(at[1]-from.y)*k,art.clientHeight)};A.back=null;ask()}
/* part of the way in, along a straight path: 0 is the whole piece, 1 is this view */
export const toward=(cam,part)=>{if(cam.zoom===1)return HOME;const zoom=cam.zoom**part,k=(zoom-1)/(cam.zoom-1);return{zoom,x:cam.x*k,y:cam.y*k}};
/* back to the whole piece, gently or at once */
export function goHome(now){if(now||still.matches||A.cam.zoom===1){A.cam=HOME;A.back=null}else A.back??={from:A.cam,at:performance.now()};ask()}
export function glide(now){if(!A.back)return;const t=clamp((now-A.back.at)/CAMERA.home,0,1);A.cam=toward(A.back.from,1-ease(t));if(t===1)A.back=null}
