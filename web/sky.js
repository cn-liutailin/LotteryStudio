"use strict";
const reducedMotion=matchMedia("(prefers-reduced-motion: reduce)");
(()=>{
  const rays=document.getElementById("rays");
  // The two layers drift independently. Move their common light source only slightly.
  function aim(e){
    if(reducedMotion.matches||!e.isPrimary)return;
    const angle=(e.clientY/innerHeight-e.clientX/innerWidth)*5;
    rays.style.setProperty("--lean",angle.toFixed(2)+"deg");
  }
  function center(){rays.style.removeProperty("--lean")}
  addEventListener("pointermove",aim,{passive:true});
  addEventListener("pointerdown",aim,{passive:true});
  document.documentElement.addEventListener("pointerleave",center);
  reducedMotion.addEventListener?.("change",center);
})();
