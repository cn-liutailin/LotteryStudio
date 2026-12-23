"use strict";
// Keep the hit box still. Only the single printed face and the reflections move.
const Pass=(()=>{
  const paper=el("paper");
  function clear(){
    paper.classList.remove("lit");
    for(const key of ["--lx","--ly","--az","--pitch","--yaw","--dx","--dy"])paper.style.removeProperty(key);
  }
  function reflect(e){
    if(reducedMotion.matches||!e.isPrimary||document.body.dataset.phase!=="free")return;
    const b=paper.getBoundingClientRect();
    const clamp=t=>Math.max(0,Math.min(1,t));
    const u=clamp((e.clientX-b.left)/b.width),v=clamp((e.clientY-b.top)/b.height);
    paper.classList.add("lit");
    const style=paper.style;
    style.setProperty("--pitch",(v-.5)*17+"deg");
    style.setProperty("--yaw",(.5-u)*23+"deg");
    style.setProperty("--dx",(.5-u)*22+"px");
    style.setProperty("--dy",(1-v)*16+5+"px");
    style.setProperty("--lx",u*100+"%");
    style.setProperty("--ly",v*100+"%");
    style.setProperty("--az",(u-v*.5)*210+"deg");
  }
  paper.addEventListener("pointermove",reflect,{passive:true});
  paper.addEventListener("pointerdown",reflect,{passive:true});
  paper.addEventListener("pointerup",e=>{if(e.pointerType!=="mouse")clear()});
  paper.addEventListener("pointerleave",clear);
  paper.addEventListener("pointercancel",clear);
  window.addEventListener("blur",clear);
  reducedMotion.addEventListener?.("change",clear);
  return {reset(){
    clear();
    el("foil").style.removeProperty("--letters");
  }};
})();
