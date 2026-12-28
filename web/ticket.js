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
  // The adhesive, bevel and contact shadow stay on the print. Only the metal
  // inside that rim responds to tilt, independently of the paper coating.
  const sticker={x:934,y:815,r:104};
  function seal(g){
    const {x,y,r}=sticker;
    const {circle}=kit(g);
    g.save();g.translate(x,y);
    g.save();
    g.shadowColor="rgba(2,4,19,.78)";g.shadowOffsetX=3;g.shadowOffsetY=8;g.shadowBlur=10;
    circle(0,2,r,"#11122f");
    g.restore();
    circle(0,3,r,"#78758e");
    circle(0,0,r,metal(g,-69,-72,136,154,["#fffef6","#f1f4ff","#a9a9bf","#faf9ff","#9a96b7"]));
    circle(0,0,r-4,"#363359");
    g.restore();
    const face=document.getElementById("sealLight");
    face.width=face.height=2*r;
    face.style.left=(x-r)*100/W+"%";
    face.style.top=(y-r)*100/H+"%";
    face.style.width=2*r*100/W+"%";
    // Bake the neutral viewing angle into the unanimated and downloadable ticket.
    reflectSeal(face,.5,.5,0);
    g.drawImage(face,x-r,y-r);
  }

  function reflectSeal(face,u,v,energy){
    const g=face.getContext("2d"),{circle,star,line}=kit(g);
    const x=(u-.5)*energy*2,y=(v-.5)*energy*2;
    const slide=76*x+53*y;
    g.clearRect(0,0,face.width,face.height);
    g.save();
    g.translate(sticker.r,sticker.r);g.rotate(-.22);
    // A circular diffraction grating splits the light into opposing fans.
    // The punched rim, the rosette and the central star have different grooves.
    function fan(angle){
      if(!g.createConicGradient){
        const dx=96*Math.cos(angle),dy=96*Math.sin(angle);
        return metal(g,-dx,-dy,2*dx,2*dy,["#fefccc","#ff98ba","#ada1ff","#aefbff","#8ccbb8","#fffdc6"]);
      }
      const spectrum=g.createConicGradient(angle,0,0);
      const stops=[[0,"#e5f4ff"],[.05,"#fcffed"],[.13,"#ffe681"],[.18,"#ffad95"],
        [.25,"#ff93d3"],[.34,"#a5a5ff"],[.46,"#84e6ff"],[.53,"#8ff4cf"],
        [.61,"#f4fbcd"],[.68,"#ffffff"],[.81,"#a2abc9"],[.9,"#c4bbee"],[1,"#e5f4ff"]];
      for(let i=0;i<2;i++)for(const [t,color] of stops)spectrum.addColorStop((i+t)/2,color);
      return spectrum;
    }
    circle(0,0,99,"#181834");
    circle(0,0,97,fan(.6-1.8*x+1.2*y));
    for(let i=0;i<84;i++){
      const a=tau*i/84;
      line(Math.sin(a)*82,Math.cos(a)*82,Math.sin(a)*96,Math.cos(a)*96,i%3?"#fffa":"#31295999",1.25);
    }
    circle(0,0,82,"#28264f");
    circle(0,0,79,fan(-.91+1.24*x+1.64*y));
    for(let i=0;i<36;i++){
      g.beginPath();g.ellipse(0,0,73,42,i*tau/36,0,tau);
      g.strokeStyle="#3834657a";g.lineWidth=.98;g.stroke();
    }
    const core=metal(g,-80-slide,-40,160,80,["#7485d7","#8defff","#c4ffc5","#fffac6","#ff98ba","#ada1ff","#aefbff"]);
    star(0,0,77,"#211e51");star(0,0,58,core);
    const pearl=g.createRadialGradient(0,0,2,0,0,33);
    pearl.addColorStop(0,"#fffef2");pearl.addColorStop(1,"#fffef200");
    star(0,0,58,pearl);
    // A narrow silver reflection crosses the etched ink at grazing angles.
    const glint=g.createLinearGradient(slide-64,-39,slide+8,7);
    for(const [t,c] of [[0,"#adfaff00"],[.33,"#b5efff44"],[.46,"#ffffffe0"],
        [.515,"#fffbee99"],[.68,"#ffd5ab20"],[1,"#ffd5ab00"]])glint.addColorStop(t,c);
    g.globalCompositeOperation="screen";g.globalAlpha=.35+.52*energy;
    circle(0,0,97,glint);
    g.restore();
  }
  // The event selector uses name. A saved print layout only applies to the same title.
  function lettering(g,event,foil){
    const title=event.name.trim();
    const manual=String(event.ticket_title||title).split(/\r?\n/).map(s=>s.trim()).filter(Boolean);
    const flat=title.replace(/[\r\n]/g,"");
    let rows=manual;
    if(manual.length<2||manual.length>3||manual.join("")!==flat){
      const chars=Array.from(flat);
      const count=chars.length<=9?1:chars.length<=24?2:3;
      rows=Array.from({length:count},(_,i)=>chars.slice(Math.ceil(i*chars.length/count),Math.ceil((i+1)*chars.length/count)).join("").trim());
    }
    const width=734;
    g.font="900 100px "+sans;
    const longest=Math.max(...rows.map(row=>g.measureText(row).width));
    const size=Math.min([0,96,84,74][rows.length],Math.floor(width*100/Math.max(longest,1)));
    const leading=Math.min(114,size*1.29);
    const paint=kit(g);
    rows.forEach((row,i)=>{
      const y=165+(i-(rows.length-1)/2)*leading;
      paint.text(row,60,y,size,foil,width,900,sans);
    });
  }
  // Cache only covered pixels. A pressed bevel changes the local normal,
  // while fine wrinkles in the leaf break up the reflected window edges.
  const gilding=[];
  function pressGold(target,plate,top,depth){
    const g=plate.getContext("2d"),w=plate.width,h=plate.height;
    const face=g.getImageData(0,0,w,h),p=face.data;
    const alpha=new Uint8Array(w*h),rnd=random("leaf"+top),facets=[];
    for(let i=0;i<alpha.length;i++)alpha[i]=p[4*i+3];
    for(let y=3;y<h-3;y++)for(let x=3;x<w-3;x++){
      const i=y*w+x,k=i*4;
      const dx=(alpha[i+1]-alpha[i-1]+alpha[i+depth]-alpha[i-depth])/510;
      const dy=(alpha[i+w]-alpha[i-w]+alpha[i+w*depth]-alpha[i-w*depth])/510;
      const slope=Math.max(-1,Math.min(1,dx*.65+dy*.85));
      if(!alpha[i]){
        if(!slope)continue;
        const lip=slope>0?3:235;
        p[k]=lip;p[k+1]=lip*.89;p[k+2]=lip*.73;
        p[k+3]=Math.abs(slope)*(slope>0?200:105);
        continue;
      }
      const grain=rnd()+rnd()-1;
      const wrinkle=.006*Math.sin(.073*x+.11*y)+.003*Math.sin(.29*x-.23*y);
      facets.push(k,(x-W/2)/3900+.092*dx+wrinkle+.012*grain,
        (top+y-H/2)/3900+.095*dy-wrinkle+.008*grain,slope,grain);
    }
    const strip={top,face,facets:new Float32Array(facets)};
    gilding.push(strip);
    shadeGold(strip,pose(.5,.5));
    g.putImageData(face,0,0);
    target.save();
    target.shadowColor="#060516cc";target.shadowBlur=depth;
    target.shadowOffsetX=-1;target.shadowOffsetY=-1;
    target.drawImage(plate,0,top);
    target.restore();
    // The paper lip stays on the print. Repaint only the metal as it turns.
    for(let i=0;i<alpha.length;i++)p[i*4+3]=alpha[i];
  }

  function shadeGold({face,facets},angle){
    const p=face.data;
    // A mirror rotates its reflected direction twice as fast as the sheet.
    const x=Math.tan(angle.yaw*Math.PI/90),y=-Math.tan(angle.pitch*Math.PI/90);
    for(let j=0;j<facets.length;j+=5){
      const k=facets[j],rx=facets[j+1]+x,ry=facets[j+2]+y;
      const slope=facets[j+3],grain=facets[j+4];
      const a=.941*rx+.339*ry,b=.941*ry-.339*rx;
      const pane=fade(Math.abs(a+.26)-.12,.052)*fade(Math.abs(b+.17)-.265,.1);
      const frame=fade(Math.abs(a+.272)-.019,.028);
      const fill=fade(Math.abs(a-.225)-.064,.068);
      const sky=fade(Math.abs(b+.016)-.052,.075);
      const spec=Math.min(1,pane*(1-.75*frame)+.78*fill+.48*sky);
      const rim=Math.max(0,-slope),shadow=Math.max(0,slope);
      const value=1-.61*shadow+.3*rim;
      const reflection=spec*(1-.48*shadow);
      const noise=grain*18;
      p[k]=(210+82*reflection)*value+noise;
      p[k+1]=(139+125*reflection)*(value-.10*shadow)+noise+24*rim;
      p[k+2]=(38+95*reflection+108*reflection**3)*value+noise+62*rim;
    }
  }
  function reflectGold(g,u,v){
    const angle=pose(u,v);
    for(const strip of gilding){
      shadeGold(strip,angle);
      g.putImageData(strip.face,0,strip.top);
    }
  }
  function nightStock(g,top){
    const {rect}=kit(g);
    rect(0,top,W,H-top,metal(g,0,top,W,H-top,["#11142f","#28244d","#10152e","#202a51"]));
  }
  // A static layer of uncoated fibres. The same sheet stays under the varnish
  // as the ticket tilts, including when the event supplies its own artwork.
  const stock=document.getElementById("fibres");
  function paperStock(){
    stock.width=W;stock.height=H;
    const g=stock.getContext("2d"),rnd=random("cotton");
    const pulp=document.createElement("canvas");
    const ctx=pulp.getContext("2d");
    g.fillStyle="#797979";g.fillRect(0,0,W,H);
    // Broad pulp variations, pressed bundles and fine tooth at print scale.
    for(const [spacingX,spacingY,amount] of [[23,15,.065],[6,4,.12],[2,2,.135]]){
      const w=pulp.width=Math.ceil(W/spacingX),h=pulp.height=Math.ceil(H/spacingY);
      const noise=ctx.createImageData(w,h);
      for(let i=0;i<noise.data.length;i+=4){
        const value=(rnd()+rnd())*127;
        noise.data[i]=noise.data[i+1]=noise.data[i+2]=value;
        noise.data[i+3]=255;
      }
      ctx.putImageData(noise,0,0);
      g.globalAlpha=amount;g.drawImage(pulp,0,0,W,H);
    }
    g.globalAlpha=1;
    const {line}=kit(g);
    for(let i=0;i<14500;i++){
      const x=rnd()*W,y=rnd()*H,a=rnd()*Math.PI,len=3+rnd()**2*21;
      line(x,y,x+Math.cos(a)*len,y+Math.sin(a)*len*.6,rnd()<.57?"#18130e2b":"#fff2ce24",.55+rnd());
    }
    // Leave the foil lettering, printed details, QR and sticker untouched.
    g.globalCompositeOperation="destination-in";
    g.globalAlpha=.44;
    g.drawImage(inkMask,0,0);
    g.globalAlpha=1;
    g.drawImage(coat,0,0);
    g.globalCompositeOperation="source-over";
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
    let heading;
    if(image){
      g.drawImage(image,0,0);
    }else{
      g.save();g.scale(W/1080,1);
      landscape(g,BANNER_H,number);
      star(83,138,24,"#ffdb90");
      heading=document.createElement("canvas");
      heading.width=1080;heading.height=BANNER_H;
      const header=kit(heading.getContext("2d"));
      header.text("S O U V E N I R    /    T I C K E T",130,140,31,"#ffe2a7",540,800,mono);
      header.text("活 动 纪 念 票",54,278,83,cream,594,900);
      g.shadowColor="#13244fa6";g.shadowBlur=12;g.shadowOffsetY=4;
      g.drawImage(heading,0,0);
      g.restore();
    }
    nightStock(g,BANNER_H);
    const gold=metal(g,38,701,1000,115);
    rect(0,BANNER_H,W,7,gold);
    const stamp=document.createElement("canvas");
    stamp.width=W;stamp.height=330;
    gilding.length=0;
    const type=stamp.getContext("2d",{willReadFrequently:true});
    lettering(type,event,"#fff");
    pressGold(g,stamp,650,3);
    seal(g);
    g.setLineDash([17,12]);line(39,1017,1049,1017,"#e9d6b890",3);g.setLineDash([]);
    // Render the details once. Their exact glyphs also mask the glitter,
    // so the mask follows different names, ticket formats and fonts.
    const details=document.createElement("canvas");
    details.width=W;details.height=H-1017;
    const info=details.getContext("2d");
    info.translate(0,-1017);
    const label=kit(info);
    const white="#fff5da",dim="#cbcfe7";
    label.text("持票人    /    HOLDER",60,1092,31,dim,465,700);
    label.text(shown,58,1167,61,white,458,850);
    label.text(masked,60,1240,43,dim,468,700,mono);
    label.line(60,1295,510,1295,"#adbaf366",2);
    label.text("幸运号码    /    NO.",60,1348,33,dim,463,700);
    const serial=document.createElement("canvas");
    serial.width=570;serial.height=100;
    const digits=serial.getContext("2d",{willReadFrequently:true});
    kit(digits).text(number,57,50,70,"#fff",478,900,mono);
    pressGold(info,serial,1369,2);
    label.text("备用识别码   "+data.suffix,60,1482,36,dim,470,700);
    if(qr){
      const unit=Math.floor(444/(qr.getModuleCount()+8)),size=(qr.getModuleCount()+8)*unit;
      const ox=Math.floor(804-size/2),oy=Math.floor(1272-size/2);
      label.rect(582,1050,444,444,"#fff");
      for(let y=0;y<qr.getModuleCount();y++)for(let x=0;x<qr.getModuleCount();x++){
        if(qr.isDark(y,x))label.rect(ox+(x+4)*unit,oy+(y+4)*unit,unit,unit,"#10192b");
      }
    }else label.text("请手动查号",804,1272,47,white,400,700,sans,"center");
    label.line(60,1530,1024,1530,"#bcab8e99",2);
    label.text("兑奖请出示截图与本人校园卡",60,1582,35,white,637,700);
    label.text(when,1026,1582,39,"#ffe2a2",295,800,mono,"right");
    g.drawImage(details,0,1017);
    cutPaper(g);
    // Share the die cut with the live reflection and the downloadable print.
    die=emboss(canvas);
    coat=filmMask();
    inkMask=foilMask(stamp,details,heading);
    paperStock();

    return canvas.toDataURL("image/png");
  }
  let coat,inkMask,die;
  function filmMask(){
    const mask=document.createElement("canvas");
    mask.width=W;mask.height=H;
    const g=mask.getContext("2d");
    g.fillRect(0,0,W,H);
    cutPaper(g);
    g.clearRect(582,1050,444,444); // Keep the QR and its quiet zone clear.
    g.globalCompositeOperation="destination-out";
    kit(g).circle(sticker.x,sticker.y,sticker.r+3,"#000");
    return mask;
  }
  function foilMask(stamp,details,heading){
    const mask=document.createElement("canvas");
    mask.width=W;mask.height=H;
    const g=mask.getContext("2d");
    g.fillRect(0,0,W,H);
    g.globalCompositeOperation="destination-out";
    if(heading)g.drawImage(heading,0,0,W,BANNER_H);
    g.drawImage(stamp,0,650); // Keep glitter out of the pressed letters.
    g.drawImage(details,0,1017);
    return mask;
  }
  // The die follows the printed artwork. Cache the four slopes once at the
  // live resolution so even an uploaded banner gets its own raised details.
  function emboss(print){
    const w=W/2,h=H/2;
    const plate=document.createElement("canvas");
    plate.width=2*w;plate.height=2*h;
    const g=plate.getContext("2d");
    g.drawImage(print,0,0,w,h);
    // The code and its white border are flat, even at their outside edge.
    g.fillStyle="#171937";g.fillRect(291,525,222,222);
    const ink=g.getImageData(0,0,w,h).data;
    const height=new Uint8Array(w*h);
    for(let i=0;i<height.length;i++){
      height[i]=(ink[i*4]+2*ink[i*4+1]+ink[i*4+2])/4;
    }
    // Central differences on a smoothed height map keep photographic noise
    // out of the bevel. The foil around the seal has a fine turned finish.
    const normal=g.createImageData(2*w,2*h),p=normal.data;
    for(let y=1;y<h-1;y++)for(let x=1;x<w-1;x++){
      const i=y*w+x;
      const a=height[i+w+1]-height[i-w-1],b=height[i-w+1]-height[i+w-1];
      let dx=(a+b+2*(height[i+1]-height[i-1]))*.31;
      let dy=(a-b+2*(height[i+w]-height[i-w]))*.31;
      if(y>BANNER_H/2){
        const sx=x*2-sticker.x,sy=y*2-sticker.y;
        const r=Math.sqrt(sx*sx+sy*sy);
        if(r>sticker.r){
          const rim=63*Math.sin(r*.67)/(r*(1+r*r/260000));
          dx+=rim*sx;dy+=rim*sy;
        }
      }
      const k=(y*2*w+x)*4,below=k+8*w*h;
      p[k+3]=dx;p[k+w*4+3]=-dx;
      p[below+3]=dy;p[below+w*4+3]=-dy;
    }
    g.putImageData(normal,0,0);
    return plate;
  }

  // Glitter is a fixed screen of tiny metal facets embedded in the print.
  // Store a projection and a normal per facet. Only their light levels change.
  function makeGlitter(){
    const c=document.createElement("canvas");
    const w=c.width=W/2,h=c.height=H/2;
    const ctx=c.getContext("2d"),pixels=ctx.createImageData(w,h);
    const rnd=random("foil dust"),samples=[];
    const palette=[[255,191,79],[255,229,149],[229,251,255],[199,237,255],[249,230,255],[252,251,244]];
    for(let y=2;y<h-2;y++)for(let x=2;x<w-2;x++){
      if(rnd()>.23||Math.abs(y-508)<5)continue;
      if(x>=290&&x<=513&&y>=524&&y<=748)continue;
      const i=(y*w+x)*4;
      // Finer and less dense over the illustration than on the tinted stock.
      const a=(.07+.93*rnd()**2.5)*(y<BANNER_H/2 ? .14 : y<508 ? 1 : .8);
      const tint=palette[Math.floor(rnd()*palette.length)];
      const n=Math.floor(256*rnd());
      const first=Math.round((.866*y-.5*x)*.48)&255;
      const second=Math.round((.5*y-.866*x)*.57)&255;
      function chip(k,weight){
        pixels.data[k]=tint[0];pixels.data[k+1]=tint[1];pixels.data[k+2]=tint[2];
        samples.push(k,n,first,second,weight*255);
      }
      chip(i,a);
      if(rnd()<.28)chip(i+(rnd()<.5?4:w*4),a*.56);
    }
    const grains=new Uint32Array(samples);
    const face=new Float32Array(256),light=new Float32Array(256);
    for(let i=0;i<256;i++)light[i]=(.5+.5*Math.cos(i*tau/256))**3;
    return (g,u,v,energy)=>{
      // Two spectra travel in opposite directions over the same pattern.
      const moveA=Math.round((u*.67+v)*256),moveB=Math.round((v*.76-u)*256);
      for(let i=0;i<256;i++){
        const t=i*tau/256;
        const spec=.5+.5*Math.cos(3*t+7*(u*Math.cos(t)+v*Math.sin(t)));
        face[i]=(.018+spec**8)*(.21+energy*1.48);
      }
      for(let j=0;j<grains.length;j+=5){
        const a=light[(grains[j+2]+moveA)&255],b=light[(grains[j+3]-moveB)&255];
        pixels.data[grains[j]+3]=grains[j+4]*face[grains[j+1]]*(.08+.58*a+.66*b);
      }
      ctx.putImageData(pixels,0,0);
      g.globalCompositeOperation="lighter";g.globalAlpha=1;
      g.drawImage(c,0,0,W,H);
    };
  }
  let glitter;

  // Match rotateX(pitch) rotateY(yaw) on #tilt. A flat ticket has the
  // same lighting whether the pointer is at its centre or outside the sheet.
  function pose(u,v){
    const pitch=(v-.5)*17,yaw=(.5-u)*23;
    return {pitch,yaw,energy:1-Math.exp(-Math.hypot(pitch,yaw)/5.6)};
  }

  // The clear coat reflects one fixed room. Sample it at low resolution
  // because the lacquer diffuses edges. Keep the print and flakes sharp.
  const lighting=document.createElement("canvas");
  lighting.width=W/8;lighting.height=Math.ceil(H/8);
  const lights=lighting.getContext("2d");
  const field=lights.createImageData(lighting.width,lighting.height);
  function fade(d,blur){
    const t=Math.max(0,Math.min(1,.5-d/(2*blur)));
    return t*t*(3-2*t);
  }
  function reflections({pitch,yaw}){
    const ax=pitch*Math.PI/180,ay=yaw*Math.PI/180;
    const cx=Math.cos(ax),sx=Math.sin(ax),cy=Math.cos(ay),sy=Math.sin(ay);
    const nx=sy,ny=-sx*cy,nz=cx*cy;
    const {width:w,height:h,data}=field;
    // In camera-distance units, the ticket spans about 320px at 1150px.
    const span=320/1150;
    for(let j=0;j<h;j++){
      const y=((j+.5)/h-.5)*span*H/W;
      for(let i=0;i<w;i++){
        const x=((i+.5)/w-.5)*span;
        // V = camera - surface. R = 2(N.V)N - V. On a plane N.V is
        // constant. Project R onto the wall facing the ticket.
        const rz=2*nz*nz-1+sx*y-cx*sy*x;
        const rx=(2*nz*nx+cy*x)/rz,ry=(2*nz*ny+cx*y+sx*sy*x)/rz;
        const a=.941*rx+.339*ry,b=.941*ry-.339*rx;
        // Diffuse window, a recessed frame and a weaker bounce off the wall.
        const pane=fade(Math.abs(a+.26)-.12,.053)*fade(Math.abs(b+.17)-.24,.078);
        const frame=fade(Math.abs(a+.272)-.019,.032);
        const bounce=fade(.94*ry-.34*rx-.32,.20)*fade(.175-rx,.14);
        const level=.035+pane*(.875-.51*frame)+.44*bounce+.1*fade(a+.16,.24);
        // Alpha supplies ambient light to the embossed ink even in shade.
        // The premultiplied RGB carries only the direct reflection for screen.
        const ambient=.36+.64*level,gloss=level/ambient;
        const k=4*(j*w+i);
        data[k]=(247+8*bounce)*gloss;data[k+1]=251*gloss;data[k+2]=(255-22*bounce)*gloss;
        data[k+3]=255*ambient;
      }
    }
    lights.putImageData(field,0,0);
    return lighting;
  }

  function laminate(canvas,u,v){
    if(!inkMask)return;
    const g=canvas.getContext("2d");
    g.save();
    g.setTransform(canvas.width/W,0,0,canvas.height/H,0,0);
    const wash=(paint,mode,opacity=1)=>{
      g.globalCompositeOperation=mode;g.globalAlpha=opacity;
      g.fillStyle=paint;g.fillRect(0,0,W,H);
    };
    const ramp=(gradient,stops)=>{
      for(const [at,color] of stops)gradient.addColorStop(at,color);
      return gradient;
    };
    const angle=pose(u,v);
    const light=reflections(angle);
    const strength=.24+.71*angle.energy;
    // Silver relief beneath the film. Opposite edges catch light as the
    // ticket turns. The die never translates with the pointer.
    wash("#000","copy",.13);
    g.globalCompositeOperation="lighter";
    function catchEdge(value,vertical){
      g.globalAlpha=Math.min(1,Math.abs(value));
      g.drawImage(die,value<0?W/2:0,vertical?H/2:0,W/2,H/2,0,0,W,H);
    }
    catchEdge(2.35*(u-.48),false);
    catchEdge(2.35*(v-.55),true);

    // The -33 degree spectrum moves independently of the area lights.
    // A second, vertical spectrum softens the hue transitions.
    const shift=620*(u-.5)+1430*(v-.5);
    const first=-3020-shift+150,last=3020-shift+150;
    const rainbow=g.createLinearGradient(-.545*first,.839*first,-.545*last,.839*last);
    const spectrum=["#fb5345","#7a79ff","#18dada","#4bea8c","#c14aff","#fb5345"];
    for(let cycle=0;cycle<4;cycle++)spectrum.forEach((c,i)=>rainbow.addColorStop((cycle+i/5)*.25,c));
    wash(rainbow,"source-in");
    const pillar=ramp(g.createLinearGradient(0,v*H-1000,0,v*H+1000),[
      [0,"#ff9a93"],[.18,"#ffe98d"],[.35,"#7ffbad"],[.5,"#80f4ff"],
      [.65,"#969dff"],[.82,"#ff86d3"],[1,"#ffb797"]]);
    wash(pillar,"source-atop",.2);

    g.globalCompositeOperation="destination-in";g.globalAlpha=strength;
    g.drawImage(light,0,0,W,H);
    if(!glitter)glitter=makeGlitter();
    glitter(g,u,v,angle.energy);
    // Clip the entire film, including neutral glare, to unprinted paper.
    g.globalCompositeOperation="screen";g.globalAlpha=.165;
    g.drawImage(light,0,0,W,H);
    g.globalCompositeOperation="destination-in";g.globalAlpha=1;
    g.drawImage(inkMask,0,0);
    g.drawImage(coat,0,0);
    g.restore();
  }

  function poster(img){
    const out=document.createElement("canvas");
    renderSky(out);
    const g=out.getContext("2d");
    // 1224 × 2176 leaves the QR at its original integer module size.
    const x=(out.width-W)/2,y=(out.height-H)/2;
    g.save();
    g.shadowColor="#000a";g.shadowOffsetY=26;g.shadowBlur=48;
    g.drawImage(img,x,y);
    g.restore();
    g.globalCompositeOperation="hard-light";
    g.drawImage(stock,x,y);
    const sheen=document.createElement("canvas");
    sheen.width=W;sheen.height=H;
    // Use a fixed lighting pose for consistent downloads at any tilt.
    laminate(sheen,.63,.57);
    g.globalCompositeOperation="screen";
    g.drawImage(sheen,x,y);
    const gold=document.createElement("canvas");
    gold.width=W;gold.height=H;
    reflectGold(gold.getContext("2d"),.63,.57);
    g.globalCompositeOperation="source-over";g.drawImage(gold,x,y);
    return out.toDataURL("image/png");
  }
  return {banner,cropBanner,print,poster,pose,laminate,reflectGold,reflectSeal};
})();
