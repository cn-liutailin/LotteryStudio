"use strict";
// Use a stable, untransformed hit box for both the hinge and the paper corner.
const Pass=(()=>{
  const paper=el("paper"),spin=el("spin"),corner=el("corner"),turn=el("turn");
  let angle=0,back=false,drag=null,ignoreClick=false;
  const free=()=>document.body.dataset.phase==="free";
  const clamp=(n,lo,hi)=>Math.min(hi,Math.max(lo,n));
  function light(u=.5,v=.5){
    if(NightSky.quiet)u=v=.5;
    paper.style.setProperty("--rx",(v-.5)*-22+"deg");
    paper.style.setProperty("--ry",(u-.5)*26+"deg");
    paper.style.setProperty("--lx",u*100+"%");
    paper.style.setProperty("--ly",v*100+"%");
    paper.style.setProperty("--az",(u-v*.5)*190+"deg");
  }
  function face(reverse,direction=1){
    angle=reverse===back?angle:angle+180*direction;
    spin.style.setProperty("--rotation",angle+"deg");
    back=reverse;
    spin.classList.toggle("flipped",back);
    turn.textContent=back?"回正面":"翻背面";
    turn.setAttribute("aria-label",back?"翻回票根正面":"翻看票根背面");
    el("front").setAttribute("aria-hidden",String(back));
    el("reverse").setAttribute("aria-hidden",String(!back));
  }
  function flip(direction=1){
    if(!free())return;
    face(!back,direction);light();NightSky.burst();
    say(back?"票根背面，保存时仍下载带兑奖码的正面。":"已翻回兑奖码正面。");
  }
  function fold(size){
    paper.style.setProperty("--fold",size+"px");
  }
  function clearDrag(){
    drag=null;paper.classList.remove("dragging");
    paper.style.removeProperty("--fold");paper.style.removeProperty("--swipe");
    light();
  }
  function reset(){
    clearDrag();angle=0;back=false;face(false);ignoreClick=false;
    el("foil").style.removeProperty("--letters");
    el("verso").getContext("2d").clearRect(0,0,1088,1654);
  }
  paper.addEventListener("pointerdown",e=>{
    if(!e.isPrimary||e.button!==0)return;
    ignoreClick=false;
    const peel=e.target===corner;
    if(!peel&&!free())return;
    const rect=paper.getBoundingClientRect();
    drag={id:e.pointerId,x:e.clientX,y:e.clientY,peel,rect};
    if(peel)corner.setPointerCapture(e.pointerId);
    paper.classList.add("dragging");
  });
  paper.addEventListener("pointermove",e=>{
    if(!e.isPrimary||(!free()&&!drag))return;
    const b=drag?.rect||paper.getBoundingClientRect();
    const dx=drag?e.clientX-drag.x:0,dy=drag?e.clientY-drag.y:0;
    if(drag?.peel){
      fold(clamp(b.width*.14+dy-dx,18,b.width*.85));
    }else if(free()){
      if(drag&&Math.abs(dx)>6&&!NightSky.quiet){
        paper.setPointerCapture(e.pointerId);
        paper.style.setProperty("--swipe",clamp(dx/b.width*120,-70,70)+"deg");
      }
      light(clamp((e.clientX-b.left)/b.width,0,1),clamp((e.clientY-b.top)/b.height,0,1));
    }
  });
  paper.addEventListener("pointerup",e=>{
    if(drag?.id!==e.pointerId)return;
    const dx=e.clientX-drag.x,dy=e.clientY-drag.y;
    const swipe=Math.abs(dx)>drag.rect.width*.16 && Math.abs(dx)>Math.abs(dy);
    const peel=drag.peel;
    ignoreClick=Math.hypot(dx,dy)>8;
    clearDrag();
    if(peel&&dy-dx>28)detach();
    else if(!peel&&swipe)flip(Math.sign(dx));
  });
  paper.addEventListener("pointercancel",()=>{ignoreClick=true;clearDrag()});
  paper.addEventListener("pointerleave",()=>{if(!drag)light()});
  paper.addEventListener("click",e=>{
    if(!free()||ignoreClick||e.target===corner||e.target===el("tear"))return;
    flip();
  });
  corner.onclick=e=>{if(!ignoreClick||!e.detail)detach()};
  turn.onclick=()=>flip();
  addEventListener("blur",clearDrag);
  el("motion").addEventListener("click",clearDrag);
  return {reset};
})();
