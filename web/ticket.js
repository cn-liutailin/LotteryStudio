"use strict";
// One high-resolution print master for the physical animation, screenshots and PNG download.
const TicketArt=(()=>{
  const ink="#162c50", cream="#fffaeb";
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
  const H=BANNER_H+1042, tau=Math.PI*2;
  function metal(g,x,y,w,h,colors=["#9e6431","#ffdf8f","#fffde7","#d69a4c","#fff3bc","#ffe192","#af6d34"]){
    const grad=g.createLinearGradient(x,y,x+w,y+h);
    colors.forEach((c,i)=>grad.addColorStop(i/(colors.length-1),c));
    return grad;
  }
  // Engraved rosettes and a faceted compass underneath the live diffraction layer.
  function seal(g,x,y,r){
    const {circle,star,line,text}=kit(g);
    g.save();g.translate(x,y);g.scale(r/100,r/100);g.rotate(-.22);
    const prism=metal(g,-70,-60,156,135,["#fefcd0","#fb9dee","#b6aeff","#c8fff8","#94dfef","#fff7be","#ff9cf6","#ad89ff"]);
    circle(0,0,100,"#050921");circle(0,0,98,prism);
    for(let i=0;i<84;i++){
      const a=tau*i/84;
      line(Math.sin(a)*82,Math.cos(a)*82,Math.sin(a)*96,Math.cos(a)*96,i%3?"#fff9":"#35296689",1.3);
    }
    circle(0,0,82,"#2a235d");circle(0,0,79,prism);
    for(let i=0;i<36;i++){
      g.beginPath();g.ellipse(0,0,73,42,i*tau/36,0,tau);
      g.strokeStyle="#44367d70";g.lineWidth=.95;g.stroke();
    }
    star(0,0,77,"#221a58");star(0,0,58,prism);star(0,0,30,"#fffdeb");
    star(41,-37,10,"#221a58");star(-41,37,10,"#221a58");
    g.restore();
  }
  function lettering(g,title,cy,foil){
    const chars=Array.from(title),lines=chars.length>12?2:1,per=Math.ceil(chars.length/lines);
    const fs=Math.min(lines===1?92:72,Math.floor(955/per));
    for(let i=0;i<lines;i++){
      const label=chars.slice(i*per,(i+1)*per).join("").trim();
      kit(g).text(label,W/2,cy+(i-(lines-1)/2)*(fs+12),fs,foil,965,900,sans,"center");
    }
  }
  function nightStock(g,top){
    const {rect}=kit(g);
    rect(0,top,W,H-top,metal(g,0,top,W,H-top,["#11142f","#28244d","#10152e","#202a51"]));
    for(let i=0;i<53;i++){
      g.beginPath();
      for(let x=0;x<=W;x+=8)g.lineTo(x,top+98+i*9+Math.sin(x*.006+i*.072)*56);
      g.strokeStyle="rgba(157,168,246,.09)";g.lineWidth=1;g.stroke();
    }
    grain(g,H-top,17,top);
  }
  function reverse(name,when,number){
    const c=document.getElementById("verso");
    c.width=W;c.height=H;
    const g=c.getContext("2d"),{text,line,circle,star}=kit(g),rnd=random(number);
    nightStock(g,0);
    const gold=metal(g,0,0,W,H*.4),prism=metal(g,0,0,W,H,["#fff6ca","#f9adca","#a8c4ff","#8de7f7","#ffdb95","#e7b7ff"]);
    const center=(s,y,px,color=gold,font=mono)=>text(s,W/2,y,px,color,930,750,font,"center");
    for(const inset of [36,49]){
      g.strokeStyle=gold;g.lineWidth=inset===36?3:1;g.strokeRect(inset,inset,W-2*inset,H-2*inset);
    }
    for(let i=0;i<215;i++){
      const x=70+rnd()*950,y=250+rnd()*885;
      if(i%10===0)star(x,y,7+rnd()*10,gold);
      else circle(x,y,1+rnd()*2,"#d4e5ffbb");
    }
    center("L O T T E R Y    /    S T U D I O",139,34);
    center("S O U V E N I R     P A S S",214,28,"#e0d7f6");
    g.save();g.translate(W/2,703);
    for(let i=0;i<136;i++){
      g.beginPath();g.ellipse(0,0,400+35*Math.sin(i*tau/17),186,i*tau/136,0,tau);
      g.lineWidth=1.6;g.strokeStyle=prism;g.globalAlpha=.65;g.stroke();
    }
    g.globalAlpha=1;
    for(let i=0;i<72;i++){
      g.rotate(tau/72);line(0,441,0,i%6?450:464,gold,2);
    }
    g.restore();
    seal(g,544,703,161);
    lettering(g,name,1280,metal(g,100,1200,900,100));
    center(when+"   /   "+number,1414,39,"#f3d698");
    center("此 刻 留 念",1530,35,"#fff1cb",sans);
    cutPaper(g);
  }
  function cutPaper(g){
    const {circle}=kit(g);
    g.save();g.globalCompositeOperation="destination-out";
    for(const x of [0,W])circle(x,1017,35,"#000");
    for(const y of [0,H]){
      g.beginPath();g.moveTo(0,y);
      for(let x=0;x<W;x+=32){g.lineTo(x+16,y===0?14:H-14);g.lineTo(x+32,y)}
      g.fill();
    }
    g.restore();
  }

  function print(event,data,qr,image=null) {
    const canvas=document.createElement("canvas");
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
    nightStock(g,BANNER_H);
    const gold=metal(g,38,701,1000,115);
    rect(0,BANNER_H,W,7,gold);
    const stamp=document.createElement("canvas");
    stamp.width=W;stamp.height=202;
    const type=stamp.getContext("2d");
    lettering(type,event.name,101,metal(type,24,40,1040,124));
    g.save();g.shadowOffsetY=5;g.shadowBlur=3;g.shadowColor="#05061c";g.drawImage(stamp,0,650);g.restore();
    document.getElementById("foil").style.setProperty("--letters","url("+stamp.toDataURL()+")");
    line(60,875,757,875,"#bcab8e99",2);
    star(80,931,17,"#ffda93");
    text((dated?"活动日期":"领票日期")+"   /   "+when,127,932,43,"#ffdda0",630,700);
    seal(g,934,902,104);
    g.setLineDash([17,12]);line(39,1017,1049,1017,"#e9d6b890",3);g.setLineDash([]);
    const white="#fff5da",dim="#cbcfe7";
    text("持票人    /    HOLDER",60,1092,31,dim,465,700);
    text(shown,58,1167,61,white,458,850);
    text(masked,60,1240,43,dim,468,700,mono);
    line(60,1295,510,1295,"#adbaf366",2);
    text("幸运号码    /    NO.",60,1348,33,dim,463,700);
    text(number,57,1419,70,gold,478,900,mono);
    text("备用识别码   "+data.suffix,60,1482,36,dim,470,700);
    if(qr){
      const unit=Math.floor(444/(qr.getModuleCount()+8)),size=(qr.getModuleCount()+8)*unit;
      const ox=Math.floor(804-size/2),oy=Math.floor(1272-size/2);
      rect(582,1050,444,444,"#fff");
      for(let y=0;y<qr.getModuleCount();y++)for(let x=0;x<qr.getModuleCount();x++){
        if(qr.isDark(y,x))rect(ox+(x+4)*unit,oy+(y+4)*unit,unit,unit,"#10192b");
      }
    }else text("请手动查号",804,1272,47,white,400,700,sans,"center");
    line(60,1530,1024,1530,"#bcab8e99",2);
    text("兑奖请出示本票根与本人校园卡",60,1582,35,white,637,700);
    text("LS   ✦   "+when.slice(0,4),1026,1582,33,gold,280,800,mono,"right");
    cutPaper(g);
    reverse(event.name,when,number);

    return canvas.toDataURL("image/png");
  }
  return {banner,cropBanner,print};
})();
