"use strict";
const reducedMotion=matchMedia("(prefers-reduced-motion: reduce)");
function renderSky(canvas,live=false){
  const ctx=canvas.getContext("2d");
  if(!ctx)return;
  const field=document.createElement("canvas"),base=field.getContext("2d");
  const bands=[[.13,.056,.36],[.22,.016,.32],[.27,.006,.3],[.34,.075,.68],
    [.41,.018,.38],[.47,.042,.52],[.55,.006,.42],[.59,.027,.48],[.7,.078,.71],
    [.76,.016,.51],[.81,.034,.48],[.9,.02,.35]];
  let w,h,scale,dots=[],frame=0,last=0,time=0,point=null,pulses=[];
  function fit(){
    w=live?Math.max(1,innerWidth):408;h=live?Math.max(1,innerHeight):408*16/9;
    scale=live?Math.min(devicePixelRatio||1,1.75,Math.sqrt(2100000/(w*h))):3;
    canvas.width=field.width=Math.ceil(w*scale);
    canvas.height=field.height=Math.ceil(h*scale);
    ctx.setTransform(scale,0,0,scale,0,0);
    base.setTransform(scale,0,0,scale,0,0);
    base.fillStyle="#080b14";base.fillRect(0,0,w,h);
    // Project the light onto x+y, so the beams remain parallel on any screen.
    const span=w+h;
    base.globalCompositeOperation="lighter";
    for(const [offset,width,power] of bands){
      const start=(offset-width)*span/2,end=(offset+width)*span/2;
      const light=base.createLinearGradient(start,start,end,end);
      for(const [at,a] of [[0,0],[.27,.34],[.46,.96],[.54,1],[.78,.28],[1,0]])
        light.addColorStop(at,"rgba(77,107,158,"+a*power*.48+")");
      base.fillStyle=light;base.fillRect(0,0,w,h);
    }
    const falloff=base.createLinearGradient(0,h,w,0);
    falloff.addColorStop(0,"#040813ce");falloff.addColorStop(1,"#12193310");
    base.globalCompositeOperation="source-over";
    base.fillStyle=falloff;base.fillRect(0,0,w,h);
    // Use a repeatable pattern so resizing the mobile keyboard doesn't reshuffle the dust.
    let seed=79;
    const random=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296);
    dots=[];
    const count=Math.min(4400,Math.round(w*h/300)+350);
    for(let i=0;i<count;i++){
      const x=random()*w,y=random()*h,s=(x+y)/span;
      let power=.09;
      for(const [mid,width,a] of bands)power+=a*Math.max(0,1-Math.abs(s-mid)/width);
      dots.push({x,y,z:random(),phase:random()*6.283,power});
    }
    draw();
  }
  function draw(){
    ctx.globalAlpha=1;ctx.globalCompositeOperation="source-over";
    ctx.drawImage(field,0,0,w,h);
    ctx.globalCompositeOperation="lighter";
    const reach=Math.min(205,w*.34);
    if(point){
      const {x,y}=point;
      const bloom=ctx.createRadialGradient(x,y,0,x,y,reach);
      bloom.addColorStop(0,"#f8d9ac2e");bloom.addColorStop(.38,"#9dbbff19");bloom.addColorStop(1,"#8ebaff00");
      ctx.fillStyle=bloom;ctx.fillRect(x-reach,y-reach,2*reach,2*reach);
    }
    for(const d of dots){
      const offset=16*Math.sin(time*.32+d.phase)*d.z;
      let x=d.x+offset,y=d.y-offset;
      const dx=point?x-point.x:0,dy=point?y-point.y:0;
      const near=point?Math.max(0,1-(dx*dx+dy*dy)/(reach*reach)):0;
      let flare=near*near*(.5+.5*Math.sin(time*11+d.phase*9));
      for(const p of pulses){
        const u=x-p.x,v=y-p.y,dist=Math.sqrt(u*u+v*v)||1;
        const age=time-p.start;
        const wave=Math.max(0,1-Math.abs(dist-age*740)/54)*(1-age/1.2);
        flare+=wave; x+=u/dist*wave*14;y+=v/dist*wave*14;
      }
      const twinkle=.65+.35*Math.sin(d.phase+time*(1+d.z));
      const size=.65+d.z*d.z*1.3+flare*1.6;
      ctx.globalAlpha=Math.min(1,d.power*twinkle*(.32+d.z*.85)+flare*.9);
      ctx.fillStyle=d.z>.77?"#ffce83":"#afccff";
      ctx.fillRect(x,y,size,size);
      if(flare>.52&&d.z>.72){
        ctx.globalAlpha*=.54;
        ctx.fillRect(x-size,y+size*.35,size*3,1);
        ctx.fillRect(x+size*.35,y-size,1,size*3);
      }
    }
  }
  function tick(now){
    frame=requestAnimationFrame(tick);
    const elapsed=now-last;
    if(elapsed<(point||pulses.length?15:32))return;
    time+=Math.min(elapsed,80)/1000;last=now;
    pulses=pulses.filter(p=>time-p.start<1.2);
    draw();
  }
  function run(){
    cancelAnimationFrame(frame);
    point=null;pulses=[];
    if(document.hidden)return;
    draw();
    if(!reducedMotion.matches)frame=requestAnimationFrame(tick);
  }
  function aim(e){
    if(!e.isPrimary||reducedMotion.matches)return;
    point={x:e.clientX,y:e.clientY};
    if(e.type==="pointerdown")pulses=[...pulses.slice(-2),{...point,start:time}];
  }
  function leave(){point=null}
  if(!live){
    fit();
    ctx.resetTransform();ctx.globalAlpha=1;ctx.globalCompositeOperation="source-over";
    return;
  }
  addEventListener("pointermove",aim,{passive:true});
  addEventListener("pointerdown",aim,{passive:true});
  addEventListener("pointerup",e=>{if(e.pointerType!=="mouse")leave()},{passive:true});
  addEventListener("pointercancel",leave);
  document.documentElement.addEventListener("pointerleave",leave);
  addEventListener("resize",fit);
  document.addEventListener("visibilitychange",run);
  reducedMotion.addEventListener?.("change",run);
  fit();run();
}
renderSky(document.getElementById("rays"),true);
