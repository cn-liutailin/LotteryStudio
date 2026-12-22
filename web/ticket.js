"use strict";
// One high-resolution print master for the physical animation, screenshots and PNG download.
const TicketArt=(()=>{
  const ink="#162c50", red="#c84a29", muted="#506076", cream="#fffaeb";
  const sans='"Microsoft YaHei UI","PingFang SC",system-ui,sans-serif';
  const mono='"Cascadia Mono",Consolas,"Courier New",monospace';
  function random(seed) {
    let n=2166136261;
    for(const c of seed) n=Math.imul(n^c.charCodeAt(0),16777619);
    return ()=>((n=Math.imul(n,1664525)+1013904223>>>0)/4294967296);
  }
  function kit(g) {
    function line(x,y,u,v,col,w=1){
      g.strokeStyle=col;g.lineWidth=w;g.beginPath();g.moveTo(x,y);g.lineTo(u,v);g.stroke();
    }
    function rect(x,y,w,h,c){g.fillStyle=c;g.fillRect(x,y,w,h)}
    function circle(x,y,r,c){g.beginPath();g.arc(x,y,r,0,2*Math.PI);g.fillStyle=c;g.fill()}
    function star(x,y,r,c){
      g.fillStyle=c;g.beginPath();g.moveTo(x,y-r);
      g.bezierCurveTo(x+r*.14,y-r*.23,x+r*.21,y-r*.14,x+r,y);
      g.bezierCurveTo(x+r*.21,y+r*.14,x+r*.14,y+r*.23,x,y+r);
      g.bezierCurveTo(x-r*.14,y+r*.23,x-r*.21,y+r*.14,x-r,y);
      g.bezierCurveTo(x-r*.21,y-r*.14,x-r*.14,y-r*.23,x,y-r);
      g.fill();
    }
    function text(s,x,y,px,color,width,weight=700,font=sans,align="left"){
      g.font=weight+" "+px+"px "+font;g.textAlign=align;g.textBaseline="middle";g.fillStyle=color;
      g.fillText(s,x,y,width);
    }
    return {line,rect,circle,star,text};
  }
  // A miniature night fair. Only the sky varies with the ticket number.
  function landscape(g,h,seed){
    const {line,rect,circle,star}=kit(g),rnd=random(seed),fixed=random("shoreline");
    g.save();g.beginPath();g.rect(0,0,1080,h);g.clip();
    const horizon=h*.852;
    const dusk=g.createLinearGradient(0,0,0,h);
    [[0,"#0a2255"],[.34,"#284b9b"],[.53,"#8073bc"],[.69,"#f08d91"],[.8,"#ffc079"],[1,"#f7978d"]].forEach(([p,c])=>dusk.addColorStop(p,c));
    rect(0,0,1080,h,dusk);
    for(let i=0;i<132;i++){
      const x=rnd()*1080,y=rnd()*h*.61;
      circle(x,y,rnd()*1.95+.4,"rgba(255,249,215,"+(.34+.66*rnd())+")");
    }
    for(const [x,y,s] of [[61,.22,9],[323,.12,11],[549,.4,11],[988,.19,14],[1041,.46,8],[447,.56,9],[758,.26,8]]){
      star(x,y*h,s,"#fff1bc");
    }
    for(const [x,y,l] of [[570+rnd()*54,h*.29,210],[730,h*.23,145],[351,.2*h,88]]){
      const trail=g.createLinearGradient(x,y,x+l,y-l*.46);
      trail.addColorStop(0,"#fffccb");trail.addColorStop(1,"#ffe7d000");
      line(x,y,x+l,y-l*.46,trail,3.3);star(x,y,8,"#fff7d8");
    }
    const sunX=695,sunY=h*.70;
    const glow=g.createRadialGradient(sunX,sunY,15,sunX,sunY,170);
    glow.addColorStop(0,"#ffea8aab");glow.addColorStop(1,"#ff935400");
    rect(sunX-170,sunY-170,340,340,glow);
    circle(sunX,sunY,42,"#ffedaa");
    for(let i=0;i<34;i++){
      const y=h*(.54+fixed()*.22),x=fixed()*1080;
      rect(x,y,15+fixed()*130,fixed()*4,"#ffb59d66");
    }
    for(const [d,c] of [[0,"#9f688e"],[1,"#5f598a"],[2,"#384274"]]){
      g.beginPath();g.moveTo(0,horizon);
      for(let x=0;x<=1100;x+=16){
        const y=(.745+.036*d)*h+Math.sin(x*.015+d*5)*9+Math.sin(x*.029+d)*4+fixed()*5+Math.sin(x*.006)*12;
        g.lineTo(x,y);
      }
      g.lineTo(1100,horizon);g.fillStyle=c;g.fill();
    }
    // Windows, towers and the promenade.
    for(let x=-8;x<1080;){
      const width=14+fixed()*42,high=(.03+fixed()*.13)*h;
      const top=horizon-high;
      rect(x,top,width,high+1,"#203260");
      if(fixed()>.77)rect(x+4,top-9,width*.42,12,"#203260");
      if(fixed()>.84)line(x+8,top,x+8,top-22,"#203260",2);
      for(let a=x+5;a<x+width-4;a+=8)for(let y=top+6;y<horizon-3;y+=10){
        if(fixed()>.5)rect(a,y,3.8,4,fixed()>.5?"#ffd382":"#ff9c76");
      }
      x+=width-1;
    }
    const x=878,y=.524*h,r=Math.min(.34*h,149);
    const point=(angle,rad)=>[x+rad*Math.cos(angle),y+rad*Math.sin(angle)];
    function ring(rad,c,w){g.beginPath();g.arc(x,y,rad,0,Math.PI*2);g.lineWidth=w;g.strokeStyle=c;g.stroke()}
    ring(r,"#292854",9);ring(r,"#ffb573",4);ring(r*.89,"#262f64",4);ring(r*.89,"#f8bc98",2);
    for(let i=0;i<36;i++){
      const a=Math.PI*i/18,[u,v]=point(a,r);
      line(x,y,u,v,"#384076",2.2);
      line(...point(a,r*.89),...point(a+Math.PI/18,r),"#ffd9aa",1.9);
      if(i%2===0){
        const [px,py]=point(a,r+8);
        line(u,v,px,py,ink,4);rect(px-10,py-3,20,18,ink);
        rect(px-7,py,14,8,i%4?"#ffca78":"#fff5c9");rect(px-9,py+9,18,4,"#e96449");
      }
    }
    for(let i=0;i<110;i++)circle(...point(i*Math.PI/55,r*.973),2.45,"#fff8b6");
    for(const side of [-1,1]){
      line(x,y,x+side*r*.45,horizon,ink,12);
      line(x,y,x+side*r*.45,horizon,"#ffb46a",3);
    }
    circle(x,y,19,ink);star(x,y,16,"#ffe692");
    rect(0,horizon,1080,h-horizon,"#142e5b");
    for(let i=0;i<440;i++){
      const tx=fixed()*1080,ty=horizon+fixed()*(h-horizon);
      rect(tx,ty,4+fixed()*41,1+fixed()*3,Math.abs(tx-x)<r&&fixed()>.69?"#f3a56b99":"#8d90c74d");
    }
    rect(0,horizon-7,1080,12,"#101e41");
    for(let j=0;j<1080;j+=13)circle(j,horizon-3,2.8,"#ffe697");
    for(const edge of [0,1080]){
      for(let i=0;i<35;i++){
        const d=fixed()*250;
        circle(edge===0?d:1080-d,h+21,Math.max(8,(1-d/250)*95*fixed()+22),"#0e2144");
      }
    }
    const shade=g.createLinearGradient(0,0,740,0);
    shade.addColorStop(0,"#071940aa");shade.addColorStop(.7,"#10245755");shade.addColorStop(1,"#10245700");
    rect(0,0,740,h,shade);
    g.restore();
  }
  function grain(g,height,amount,top=0){
    const pixels=g.getImageData(0,top,g.canvas.width,height),p=pixels.data,rnd=random("vellum");
    for(let i=0;i<p.length;i+=4){
      const v=(rnd()-.5)*amount;
      p[i]+=v;p[i+1]+=v;p[i+2]+=v;
    }
    g.putImageData(pixels,0,top);
  }
  const W=1088, BANNER_H=W*9/16;
  // Center crop once. The same pixels feed both the form and the printable PNG.
  function cropBanner(image){
    const canvas=document.createElement("canvas");
    canvas.width=W;canvas.height=BANNER_H;
    const g=canvas.getContext("2d");
    const w=image.naturalWidth,h=image.naturalHeight;
    if(!w||!h)throw Error("图片无效");
    const scale=Math.max(W/w,BANNER_H/h);
    const sw=W/scale,sh=BANNER_H/scale;
    g.fillStyle=cream;g.fillRect(0,0,W,BANNER_H);
    g.imageSmoothingQuality="high";
    g.drawImage(image,(w-sw)/2,(h-sh)/2,sw,sh,0,0,W,BANNER_H);
    // Keep an unreadable cross-origin canvas away from the QR and download.
    g.getImageData(0,0,1,1);
    return canvas;
  }
  function banner(image=null){
    const c=document.getElementById("scene");
    c.width=image?W:1080;c.height=image?BANNER_H:354;
    const g=c.getContext("2d");
    c.nextElementSibling.classList.toggle("sr",!!image);
    if(image)g.drawImage(image,0,0);
    else{landscape(g,c.height,"welcome");grain(g,c.height,19)}
  }
  function print(event,data,qr,image=null) {
    const canvas=document.createElement("canvas");
    const H=BANNER_H+1042;
    canvas.width=W;canvas.height=H;
    const g=canvas.getContext("2d");
    const {line,rect,circle,star,text}=kit(g);
    const d=data.credential,number=d.ticket;
    const date=new Date(d.ts+8*3600000).toISOString().slice(0,10).replaceAll("-",".");
    const masked=d.id.slice(0,4)+"****"+d.id.slice(-2);
    const name=Array.from(d.name);
    const shown=name.length>9?name.slice(0,8).join("")+"…":d.name;
    rect(0,0,W,H,cream);
    const dated=event.event_date && /^\d{4}-\d\d-\d\d$/.test(event.event_date);
    const when=dated?event.event_date.replaceAll("-","."):date;
    if(image){
      g.drawImage(image,0,0);
    }else{
      g.save();g.scale(W/1080,1);
      landscape(g,BANNER_H,number);
      grain(g,BANNER_H,24);
      star(83,138,24,"#ffdb90");
      text("S O U V E N I R    /    T I C K E T",130,140,31,"#ffe2a7",540,800,mono);
      g.shadowColor="#13244fa6";g.shadowBlur=12;g.shadowOffsetY=4;
      text("活 动 纪 念 票",54,278,83,cream,594,900);
      text("C A M P U S    ✦    "+when.slice(0,4),60,520,36,cream,585,700,mono);
      g.restore();
    }
    grain(g,H-BANNER_H,12,BANNER_H);
    for(let i=0;i<3;i++)rect(0,BANNER_H+i*6,W,6,["#e65639","#fc9456","#f6ca75"][i]);
    // Preserve the original 1080-wide ticket body without scaling any QR modules.
    const dy=BANNER_H-470;
    g.save();g.translate((W-1080)/2,dy);
    const chars=Array.from(event.name);
    const lines=chars.length>12?2:1;
    const per=Math.ceil(chars.length/lines);
    const fs=Math.min(lines===1?94:73,Math.floor(960/per));
    for(let i=0;i<lines;i++){
      const label=chars.slice(i*per,(i+1)*per).join("").trim();
      text(label,540,615+(i-(lines-1)/2)*(fs+14),fs,ink,965,900,sans,"center");
    }
    line(57,779,224,779,red,3);line(856,779,1023,779,red,3);
    for(const x of [260,820])star(x,779,19,red);
    text((dated?"活动日期":"领票日期")+"   /   "+when,540,780,43,red,490,800,sans,"center");
    const cut=875;
    g.setLineDash([17,12]);line(39,cut,1041,cut,"#8b8c88",3);g.setLineDash([]);
    text("持票人    /    HOLDER",60,950,31,muted,465,700);
    text(shown,58,1025,61,ink,458,850);
    text(masked,60,1098,43,muted,468,700,mono);
    line(60,1153,510,1153,"#c8bfa9",2);
    text("幸运号码    /    NO.",60,1206,33,muted,463,700);
    text(number,57,1277,70,ink,478,900,mono);
    text("备用识别码   "+data.suffix,60,1340,36,muted,470,700);
    if(qr){
      // Keep whole modules and a white quiet zone. Do not resample the QR.
      const unit=Math.floor(444/(qr.getModuleCount()+8)),size=(qr.getModuleCount()+8)*unit;
      const ox=Math.floor(800-size/2),oy=Math.floor(1130-size/2);
      rect(578,908,444,444,"#fff");
      for(let y=0;y<qr.getModuleCount();y++)for(let x=0;x<qr.getModuleCount();x++){
        if(qr.isDark(y,x))rect(ox+(x+4)*unit,oy+(y+4)*unit,unit,unit,"#10192b");
      }
    }else text("请手动查号",800,1130,47,ink,400,700,sans,"center");
    line(60,1388,1020,1388,"#b3afa1",3);
    text("兑奖请出示本票根与本人校园卡",60,1440,35,ink,637,700);
    g.save();g.translate(868,1437);g.rotate(-.083);
    g.strokeStyle=red;g.lineWidth=3;
    for(const inset of [0,8]){
      g.beginPath();g.ellipse(0,0,154-inset,47-inset,0,0,Math.PI*2);g.stroke();
    }
    for(const dx of [-109,109])star(dx,0,12,red);
    text("星 光 留 念",0,0,34,red,185,900,sans,"center");
    g.restore();
    g.restore();
    // Die-cut edges and the two inward notches are transparent in the saved image.
    g.globalCompositeOperation="destination-out";
    for(const x of [0,W])circle(x,cut+dy,35,"#000");
    for(const y of [0,H]){
      g.beginPath();g.moveTo(0,y);
      for(let x=0;x<W;x+=32){g.lineTo(x+16,y===0?14:H-14);g.lineTo(x+32,y)}
      g.fill();
    }
    return canvas.toDataURL("image/png");
  }
  return {banner,cropBanner,print};
})();
