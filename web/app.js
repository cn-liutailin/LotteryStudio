"use strict";
const el=id=>document.getElementById(id);
const local=location.protocol==="file:";
const DEMO="STUDIO-DEMO";
let list=[],ticket=null,busy=false;
const current=()=>list[el("event").selectedIndex];
const demo=()=>current()?.id===DEMO;

async function load() {
  try {
    const config=local ? {v:1,events:[{id:DEMO,name:"星愿之夜 · 演示场",status:"open",start:"2020-01-01 00:00:00",end:"2099-12-31 23:59:59",min_year:1900,max_year:2099,form_url:""}]} :
      await (await fetch("./config/events.json",{cache:"no-store"})).json();
    list=Lottery.events(config);
    if(!list.length) throw Error("暂无活动。");
    const id=new URLSearchParams(location.search).get("event");
    const selected=id?list.find(e=>e.id===id):list.find(e=>Lottery.status(e)==="开放报名")||list[0];
    if(!selected) throw Error("此活动不存在，请重新扫描本场二维码。");
    el("event").replaceChildren(...list.map(e=>new Option(e.name,e.id)));
    el("event").value=selected.id;
    el("event").disabled=false;
    refresh();
    setInterval(refresh,10000);
  } catch(e) {
    el("event").replaceChildren(new Option("活动不可用",""));
    el("err").textContent="无法载入活动，请刷新页面或联系工作人员。"+e.message;
  }
}
function refresh() {
  const e=current();
  if(!e) return;
  const state=Lottery.status(e);
  el("state").textContent=demo()?"演示专用，请填写虚构信息。":state+"  ·  "+e.end.slice(0,16)+" 截止（北京时间）";
  el("edition").textContent=demo()?"DEMO  /  演示":"CAMPUS GALA";
  el("issue").disabled=busy||state!=="开放报名";
}
el("event").onchange=()=>{el("verified").checked=false;refresh()};
el("form").oninput=ev=>{
  el("err").textContent="";
  if(ev.target!==el("verified")) el("verified").checked=false;
  const staff=el("form").elements.role.value==="staff";
  el("idlabel").textContent=staff?"工号":"学号";
  el("id").placeholder="10 位数字，前四位为"+(staff?"入职":"入学")+"年份";
};
function drawQR(canvas,data) {
  const qr=qrcode(0,"M");
  qr.addData(data,"Byte");
  qr.make();
  const count=qr.getModuleCount(), unit=12;
  canvas.width=canvas.height=(count+8)*unit;
  const c=canvas.getContext("2d");
  c.fillStyle="#fff";c.fillRect(0,0,canvas.width,canvas.height);
  c.fillStyle="#101828";
  for(let y=0;y<count;y++) for(let x=0;x<count;x++) {
    if(qr.isDark(y,x)) c.fillRect((x+4)*unit,(y+4)*unit,unit,unit);
  }
}
el("form").onsubmit=async ev=>{
  ev.preventDefault();
  if(busy) return;
  const e=current();
  if(!e||Lottery.status(e)!=="开放报名") return refresh();
  busy=true;el("event").disabled=true;refresh();
  try{
    ticket=await Lottery.issue(e,{type:el("form").elements.role.value,name:el("name").value,id:el("id").value});
    const d=ticket.credential;
    el("title").textContent=e.name;
    el("number").textContent=d.ticket;
    el("badge").textContent=demo()?"演 示 凭 证   /   DEMO":"幸 运 凭 证   /   LUCKY TICKET";
    el("suffix").textContent=ticket.suffix;
    el("person").textContent=[d.name,d.type==="student"?"学生":"教职工",d.id.slice(0,4)+"****"+d.id.slice(-2)].join("  ·  ");
    el("json").value=JSON.stringify(d);
    el("qr").hidden=false;
    try{drawQR(el("qr"),ticket.qr);}catch{el("qr").hidden=true;}
    el("manual").hidden=demo();
    if(!demo()) el("manual").href=e.form_url;
    el("next").textContent=demo()?"演示场不会提交问卷。下载后可在 Godot 中练习导入。":"还差一步，请复制凭证并在问卷中粘贴、提交。";
    el("go").textContent=demo()?"下载模拟问卷 CSV":"复制凭证并前往问卷  →";
    el("copyState").textContent=el("qr").hidden?"二维码未生成，兑奖时可手动查号。":"";
    el("start").hidden=true;el("result").hidden=false;
    window.scrollTo(0,0);
  }catch(err){el("err").textContent=err.message;}
  finally{busy=false;el("event").disabled=false;refresh();}
};
el("back").onclick=()=>{
  ticket=null;
  el("verified").checked=false;
  el("result").hidden=true;el("start").hidden=false;
  el("fallback").hidden=true;el("imagePreview").hidden=true;
  el("json").value="";
  refresh();window.scrollTo(0,0);
};
async function copy(go) {
  const e=current();
  const payload=el("json").value;
  try{
    await navigator.clipboard.writeText(payload);
    if(el("json").value!==payload) return;
    el("copyState").textContent="已复制。请在问卷中粘贴完整凭证并提交。";
    if(demo()) el("copyState").textContent="已复制模拟凭证。";
    if(go) location.href=e.form_url;
  }catch{
    el("fallback").hidden=false;
    el("copyState").textContent="无法自动复制，请手动复制下方凭证。";
    el("json").focus();el("json").select();
  }
}
function download(url,name) {
  const a=document.createElement("a");a.href=url;a.download=name;
  document.body.append(a);a.click();a.remove();
}
el("go").onclick=()=>{
  if(Lottery.status(current())!=="开放报名"){
    el("copyState").textContent="报名已截止，请联系工作人员。";return;
  }
  if(!demo()) return copy(true);
  const csv='\uFEFF提交答卷时间,抽奖凭证\r\n2026-12-31 18:00:00,"'+el("json").value.replaceAll('"','""')+'"\r\n';
  const url=URL.createObjectURL(new Blob([csv],{type:"text/csv;charset=utf-8"}));
  download(url,"rehearsal.csv");setTimeout(()=>URL.revokeObjectURL(url),15000);
};
el("copy").onclick=()=>copy(false);
el("save").onclick=()=>{
  const canvas=document.createElement("canvas");canvas.width=1080;canvas.height=1680;
  const g=canvas.getContext("2d");
  const ink="#392560";
  const pill=(x,y,w,h,r,color)=>{
    g.beginPath();
    r=Math.min(r,w/2,h/2);
    g.moveTo(x+r,y);g.arcTo(x+w,y,x+w,y+h,r);g.arcTo(x+w,y+h,x,y+h,r);
    g.arcTo(x,y+h,x,y,r);g.arcTo(x,y,x+w,y,r);g.closePath();
    g.fillStyle=color;g.fill();g.lineWidth=8;g.strokeStyle=ink;g.stroke();
  };
  g.fillStyle="#f5efff";g.fillRect(0,0,1080,1680);
  g.fillStyle="#e5d9f8";
  for(let y=8;y<1680;y+=44) for(let x=8;x<1080;x+=44){
    g.beginPath();g.arc(x,y,3,0,Math.PI*2);g.fill();
  }
  const line=(s,y,fs,col=ink)=>{
    g.fillStyle=col;g.font="800 "+fs+"px system-ui,sans-serif";g.textAlign="center";
    g.fillText(s,540,y,870);
  };
  pill(186,41,708,100,50,"#ffe680");
  line("✦    LotteryStudio   /   "+(demo()?"DEMO":"LUCKY TICKET"),107,44);
  pill(64,196,952,1274,62,ink);
  pill(64,180,952,1274,62,"#fff9ef");
  line(el("title").textContent,305,59);
  line(el("number").textContent,465,128);
  pill(284,506,512,80,40,"#9cebd4");
  line("备用识别码   "+ticket.suffix,560,38);
  const qr=el("qr");
  if(!qr.hidden){
    const side=Math.min(642,qr.width);
    pill(540-side/2-12,942-side/2-12,side+24,side+24,22,"#fff");
    g.imageSmoothingEnabled=false;
    g.drawImage(qr,540-side/2,942-side/2,side,side);
  }
  line(el("person").textContent,1370,46);
  line("兑奖请出示此凭证和本人校园卡",1557,44);
  line("仅生成凭证不等于报名成功",1622,33,"#685681");
  const url=canvas.toDataURL("image/png");
  el("imagePreview").src=url;el("imagePreview").hidden=false;
  el("copyState").textContent="如未弹出下载，请长按下图保存。";
  download(url,current().id+"_"+ticket.credential.ticket+".png");
};
load();
