"use strict";
// The printed face and every optical layer share one smoothed orientation.
// Keep the pointer target fixed while its contents rotate.
const Pass=(()=>{
  const paper=el("paper"),prism=el("prism"),seal=el("sealLight");
  const gold=el("goldLeaf").getContext("2d");
  let frame=0,last=0,start=null,tracking=false;
  let u=.5,v=.5,tx=.5,ty=.5;
  function render(){
    const {pitch,yaw,energy}=TicketArt.pose(u,v);
    const style=paper.style;
    style.setProperty("--pitch",pitch+"deg");
    style.setProperty("--yaw",yaw+"deg");
    style.setProperty("--dx",(.5-u)*22+"px");
    style.setProperty("--dy",(1-v)*16+5+"px");
    TicketArt.laminate(prism,u,v);
    TicketArt.reflectGold(gold,u,v);
    seal.hidden=energy===0;
    if(energy>0)TicketArt.reflectSeal(seal,u,v,energy);
  }
  function rest(){
    cancelAnimationFrame(frame);
    frame=last=0;start=null;tracking=false;
    u=v=tx=ty=.5;
    render();
  }
  function paint(now){
    frame=0;
    if(start!==null){
      const t=Math.min(1,(now-start)/1450);
      if(t>=1)return rest();
      // A single small rock on release, with zero speed at either end.
      const envelope=Math.sin(t*Math.PI)**2;
      u=.5+.36*envelope*Math.sin(2*Math.PI*(t-.21));
      v=.5-.23*envelope*Math.cos(2*Math.PI*(t-.21));
    }else{
      const blend=1-Math.exp(-Math.min(64,now-last)/52);
      u+=(tx-u)*blend;v+=(ty-v)*blend;
      if(Math.abs(tx-u)+Math.abs(ty-v)<.002){
        if(!tracking)return rest();
        u=tx;v=ty;
        render();
        return;
      }
    }
    render();
    last=now;frame=requestAnimationFrame(paint);
  }
  function reflect(e){
    if(reducedMotion.matches||!e.isPrimary||document.body.dataset.phase!=="free")return;
    const b=paper.getBoundingClientRect();
    // Integer pointer coordinates can straddle a fractional layout centre.
    const axis=(d,size)=>Math.abs(d-size/2)<1 ? .5 : Math.max(0,Math.min(1,d/size));
    tx=axis(e.clientX-b.left,b.width);ty=axis(e.clientY-b.top,b.height);
    start=null;tracking=true;
    if(!frame){last=performance.now()-16;frame=requestAnimationFrame(paint)}
  }
  function clear(){
    if(!tracking)return;
    tracking=false;
    tx=ty=.5;
    if(!frame){last=performance.now();frame=requestAnimationFrame(paint)}
  }
  function reveal(){
    if(reducedMotion.matches)return;
    start=performance.now();
    frame=requestAnimationFrame(paint);
  }
  paper.addEventListener("pointermove",reflect,{passive:true});
  paper.addEventListener("pointerdown",reflect,{passive:true});
  paper.addEventListener("pointerup",e=>{if(e.pointerType!=="mouse")clear()});
  paper.addEventListener("pointerleave",clear);
  paper.addEventListener("pointercancel",clear);
  window.addEventListener("blur",clear);
  reducedMotion.addEventListener?.("change",rest);
  return {rest,reveal,reset:rest};
})();
