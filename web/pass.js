"use strict";
// Move only the foil highlights. The printed QR stays flat and unobstructed.
const Pass=(()=>{
  const paper=el("paper");
  function clear(){
    for(const key of ["--lx","--ly","--az"])paper.style.removeProperty(key);
  }
  function reflect(e){
    if(reducedMotion.matches||!e.isPrimary||document.body.dataset.phase!=="free")return;
    const b=paper.getBoundingClientRect();
    const u=(e.clientX-b.left)/b.width,v=(e.clientY-b.top)/b.height;
    paper.style.setProperty("--lx",u*100+"%");
    paper.style.setProperty("--ly",v*100+"%");
    paper.style.setProperty("--az",(u-v*.5)*190+"deg");
  }
  paper.addEventListener("pointermove",reflect,{passive:true});
  paper.addEventListener("pointerleave",clear);
  paper.addEventListener("pointercancel",clear);
  reducedMotion.addEventListener?.("change",clear);
  return {reset(){
    clear();
    el("foil").style.removeProperty("--letters");
  }};
})();
