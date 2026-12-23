"use strict";
// The atmosphere is a separate canvas. No image requests or GPU extensions are required.
const NightSky=(()=>{
  const canvas=document.querySelector("#night"),ctx=canvas.getContext("2d");
  const control=document.querySelector("#motion"),reduce=matchMedia("(prefers-reduced-motion: reduce)");
  const tau=Math.PI*2, clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
  const stars=Array.from({length:450},()=>[Math.random(),Math.random(),Math.random(),Math.random()*tau]);
  const soft=document.createElement("canvas"),fog=soft.getContext("2d");
  let w,h,scale,frame=0,last=0,clock=0,quiet=reduce.matches,flash=null;
  let tx=.5,ty=.5,x=.5,y=.5,base,lights;
  function fit(){
    w=innerWidth;h=innerHeight;
    scale=Math.min(devicePixelRatio||1,1.6,Math.sqrt(1600000/(w*h)));
    canvas.width=Math.round(w*scale);canvas.height=Math.round(h*scale);
    ctx.setTransform(scale,0,0,scale,0,0);
    soft.width=Math.ceil(w/6);soft.height=Math.ceil(h/6);
    fog.setTransform(soft.width/w,0,0,soft.height/h,0,0);
    base=ctx.createLinearGradient(0,0,w*.28,h);
    ["#030818","#0b1030","#100d2a","#050719"].forEach((c,i)=>base.addColorStop(i/3,c));
    lights=[["#34e5ed","#638dff","#a564ff","#ff6cba","#ffa076"],
            ["#ff9d57","#f057aa","#9754fd","#6866ff","#24d0fc"]].map(colors=>{
      const ink=ctx.createLinearGradient(0,0,w,0);
      colors.forEach((c,i)=>ink.addColorStop(i/4,c));
      return ink;
    });
    draw();
  }
  function glow(u,v,rad,color,alpha){
    const g=ctx.createRadialGradient(u,v,0,u,v,rad);
    g.addColorStop(0,color);g.addColorStop(1,color+"00");
    ctx.globalAlpha=alpha;ctx.fillStyle=g;ctx.fillRect(u-rad,v-rad,rad*2,rad*2);
  }
  // Fold two ruled surfaces around a soft horizon. The close spacing at the
  // folds concentrates light without needing a large per-pixel blur.
  function ribbon(layer,t,pulse){
    const n=100,m=w<600?29:42,points=[],sign=layer?1:-1;
    const phase=t*.46+layer*2.3;
    for(let j=0;j<=n;j++){
      const u=j/n,du=u-x;
      const mid=.5+sign*.10+.235*Math.sin(u*5.1+phase*.43+layer*2.9)
        +.076*Math.sin(u*9.8-phase)+.08*(x-.5)*(u*2-1);
      const pull=Math.exp(-du*du*13)*(.19*(y-.5)+.055*Math.sin(du*12+t));
      const ripple=flash?pulse*.076*Math.sin(27*Math.abs(u-flash.x)-flash.age*10)*Math.exp(-4*Math.abs(u-flash.x)):0;
      const span=.20*Math.sin(6.2*u-phase*.42+1.1)+sign*.08;
      points.push([(mid+pull+ripple)*h,span*h,Math.cos(11*u+phase)*h*.045]);
    }
    const curve=(p,pen=ctx)=>{
      pen.beginPath();
      for(let j=0;j<=n;j++){
        const [a,b,c]=points[j],v=a+b*p+c*Math.sin(p*3);
        pen.lineTo(j*w/n,v);
      }
    };
    fog.strokeStyle=lights[layer];fog.lineJoin="round";fog.lineCap="round";fog.globalCompositeOperation="lighter";
    for(const [lw,a] of [[.44,.022],[.27,.034],[.15,.05],[.078,.068],[.033,.085],[.012,.12]]){
      curve(.02,fog);fog.globalAlpha=a*(1+pulse);fog.lineWidth=lw*h;fog.stroke();
    }
    ctx.strokeStyle=lights[layer];ctx.lineJoin="round";
    for(let i=0;i<m;i++){
      const f=i/m;
      curve(f*f*1.14);
      ctx.globalAlpha=(.24+.12*Math.sin(i*.86+t))*(1-f*.88)*(layer?.84:1);
      ctx.lineWidth=i%7===0?1.25:.65;ctx.stroke();
    }
  }
  function draw(){
    if(!ctx)return;
    const t=clock,pulse=flash?Math.exp(-flash.age*2.8):0;
    ctx.globalAlpha=1;ctx.globalCompositeOperation="source-over";ctx.fillStyle=base;ctx.fillRect(0,0,w,h);
    ctx.globalCompositeOperation="lighter";
    const r=Math.min(w,h);
    glow(w*(.14+.08*Math.sin(t*.38)),.25*h,r*.75,"#174298",.35);
    glow(w*.91,h*(.54+.18*Math.cos(t*.44)),r*.86,"#662385",.36);
    glow(x*w,y*h,r*.49,"#7544cf",.23);
    fog.clearRect(0,0,w,h);
    ribbon(0,t,pulse);ribbon(1,t,pulse);
    ctx.globalAlpha=1;
    ctx.drawImage(soft,0,0,w,h);
    if(flash)glow(flash.x*w,flash.y*h,r*(.17+flash.age*.45),"#ffbb93",pulse*.66);
    for(const [u,v,z,a] of stars){
      if(w<600 && z<.55)continue;
      let px=((u+.012*t*z)%1)*w+(x-.5)*z*36,py=v*h+Math.sin(a+t*.46)*12*z+(y-.5)*z*25;
      let flare=0;
      if(flash){
        const dx=px-flash.x*w,dy=py-flash.y*h,d=Math.hypot(dx,dy)||1;
        flare=Math.exp(-(((d-flash.age*r*.84)/(r*.11))**2))*Math.max(0,1-flash.age/1.5);
        px+=dx/d*24*flare;py+=dy/d*24*flare;
      }
      const q=.38+z*z*.95+flare*1.4;
      ctx.globalAlpha=clamp(.39+.24*Math.sin(t*1.65+a)+z*.17+flare,0,1);
      ctx.fillStyle=z>.85?"#ffe9be":"#b9d9ff";
      ctx.beginPath();ctx.arc(px,py,q,0,tau);ctx.fill();
      if(z>.965){
        ctx.beginPath();
        for(let k=0;k<8;k++){
          const rad=q*(k%2?.95:k%4?3.2:4.4);
          ctx.lineTo(px+rad*Math.sin(k*tau/8),py+rad*Math.cos(k*tau/8));
        }
        ctx.fill();
      }
    }
    ctx.globalAlpha=1;
  }
  function tick(now){
    frame=requestAnimationFrame(tick);
    if(now-last<33)return;
    const dt=Math.min(.075,(now-last)/1000);last=now;
    clock+=dt;x+=(tx-x)*dt*5;y+=(ty-y)*dt*5;
    if(flash&&(flash.age+=dt)>1.55)flash=null;
    draw();
  }
  function run(){
    cancelAnimationFrame(frame);
    if(!document.hidden&&!quiet&&ctx)frame=requestAnimationFrame(tick);
  }
  function setQuiet(value){
    quiet=value;flash=null;
    document.body.toggleAttribute("data-calm",quiet);
    control.setAttribute("aria-pressed",String(quiet));
    control.textContent=quiet?"开启动效":"暂停动效";
    if(quiet)draw();
    run();
  }
  function burst(u=.5,v=.5){if(!quiet)flash={x:u,y:v,age:0}}
  addEventListener("pointermove",e=>{if(!quiet){tx=e.clientX/w;ty=e.clientY/h}},{passive:true});
  addEventListener("pointerdown",e=>burst(e.clientX/w,e.clientY/h),{passive:true});
  addEventListener("resize",()=>{if(ctx)fit()});
  document.addEventListener("visibilitychange",run);
  reduce.addEventListener?.("change",()=>setQuiet(reduce.matches));
  control.onclick=()=>setQuiet(!quiet);
  if(ctx)fit();
  setQuiet(quiet);
  return {burst,get quiet(){return quiet}};
})();
