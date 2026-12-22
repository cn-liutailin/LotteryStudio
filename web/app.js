"use strict";
const el=id=>document.getElementById(id);
const local=location.protocol==="file:";
const DEMO="STUDIO-DEMO";
let list=[],ticket=null,busy=false;
const current=()=>list[el("event").selectedIndex];
const demo=()=>current()?.id===DEMO;

async function load() {
  try {
    const config=local ? {v:1,events:[{id:DEMO,name:"星愿之夜 · 演示场",status:"open",start:"2020-01-01 00:00:00",end:"2099-12-31 23:59:59",form_url:""}]} :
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
  el("edition").textContent=demo()?"DEMO   /   演示场":"CAMPUS   /   LUCKY TICKET";
  el("issue").disabled=busy||state!=="开放报名";
}
el("event").onchange=()=>{el("verified").checked=false;refresh()};
el("form").oninput=ev=>{
  el("err").textContent="";
  if(ev.target!==el("verified")) el("verified").checked=false;
};
const reduced=matchMedia("(prefers-reduced-motion: reduce)");
let playing=null, timer=0, audio=null, sound=false, phase="form";
function phaseTo(next,label){
  phase=next;
  document.body.dataset.phase=phase;
  el("display").textContent=label;
}
function step(ms,fn){
  clearTimeout(timer);
  if(reduced.matches)fn();
  else timer=setTimeout(fn,ms);
}
function say(message){
  el("announce").textContent=message;
}
function focusOn(id){
  el(id).focus({preventScroll:true});
}
// Optional, locally synthesized motor pulses and a short paper rip.
el("sound").onclick=()=>{
  sound=!sound;
  if(!sound&&playing)playing.stop();
  try{
    if(sound){
      audio ??= new (window.AudioContext||window.webkitAudioContext)();
      audio.resume().catch(()=>{});
    }
  }catch{sound=false;el("sound").hidden=true}
  el("sound").setAttribute("aria-pressed",String(sound));
  if(sound)foley("on");
};
function foley(action){
  if(!sound||!audio||audio.state!=="running")return;
  const motor=action==="motor",length=motor?1.96:action==="tear" ? .36 : .07;
  const buf=audio.createBuffer(1,Math.ceil(length*audio.sampleRate),audio.sampleRate);
  const samples=buf.getChannelData(0);
  let noise=0;
  for(let i=0;i<samples.length;i++){
    const t=i/audio.sampleRate,u=t/length;
    noise=noise*.62+(Math.random()-.5)*.38;
    const edge=Math.min(1,90*u,45*(1-u));
    if(motor){
      const pulse=(u*5+.02)%1;
      samples[i]=pulse>.87?0:edge*(.055*noise+.013*Math.sin(t*1200)+.06*noise*(i%920<160));
    }else if(action==="tear"){
      samples[i]=edge*noise*(.13+.15*Math.pow(Math.sin(t*113),4))*(1-.6*u);
    }else samples[i]=.044*edge*Math.sin(4500*t);
  }
  const node=audio.createBufferSource();
  node.buffer=buf;node.connect(audio.destination);node.start();
  playing=node;
  node.onended=()=>{node.disconnect();if(playing===node)playing=null};
}

function showTicket(){
  el("start").hidden=true;
  el("result").hidden=false;
  el("prompt").hidden=false;
  el("pull").disabled=el("tear").disabled=true;
  el("tear").hidden=false;
  el("clue").textContent="正在打印…";
  phaseTo("printing","PRINT");
  say("正在打印纪念票根");
  if(!reduced.matches)foley("motor");
  step(1970,()=>{
    phaseTo("attached","TEAR");
    el("pull").disabled=el("tear").disabled=false;
    el("clue").textContent="点击撕下纪念票根";
    say("打印完成，点击票根撕下");
    focusOn("tear");
  });
}
function detach(){
  if(phase!=="attached") return;
  phaseTo("tearing","DONE");
  el("tear").disabled=el("pull").disabled=true;
  el("prompt").hidden=true;
  el("sound").disabled=true;
  foley("tear");
  step(590,()=>{
    phaseTo("free","DONE");
    el("tear").hidden=true;
    el("actions").hidden=false;
    say("票根已撕下，可以保存。"+el("next").textContent);
    focusOn("save");
  });
}
el("pull").onclick=el("tear").onclick=detach;
el("form").onsubmit=async ev=>{
  ev.preventDefault();
  if(busy||phase!=="form")return;
  const e=current();
  if(!e||Lottery.status(e)!=="开放报名")return refresh();
  const input={name:el("name").value,id:el("id").value};
  busy=true;
  el("err").textContent="";
  el("event").disabled=el("name").readOnly=el("id").readOnly=el("verified").disabled=true;
  refresh();
  try{
    ticket=await Lottery.issue(e,input);
    const d=ticket.credential;
    let code=null;
    try{
      const qr=qrcode(0,"M");
      qr.addData(ticket.qr,"Byte");qr.make();code=qr;
    }catch{/* Manual redemption remains available. */}
    el("title").textContent=e.name;
    el("number").textContent=d.ticket;
    el("suffix").textContent=ticket.suffix;
    el("person").textContent=d.name+" · "+d.id.slice(0,4)+"****"+d.id.slice(-2);
    el("json").value=JSON.stringify(d);
    const img=el("ticketArt");
    img.src=TicketArt.print(e,ticket,demo(),code);
    if(img.decode)await img.decode();
    el("manual").hidden=demo();
    if(!demo())el("manual").href=e.form_url;
    el("next").textContent=demo()?"演示场 · 可下载模拟问卷，在工作台练习导入。":"还差一步，请将凭证粘贴到问卷并提交。";
    el("go").textContent=demo()?"下载模拟问卷 CSV":"复制凭证并前往问卷 →";
    el("saveState").textContent=demo()?"也可长按票根保存，或直接截图。":"请先保存或截图，再提交报名问卷。";
    el("copyState").textContent=code?"":"二维码未生成，兑奖时可手动查号。";
    document.activeElement?.blur();
    window.scrollTo(0,0);
    phaseTo("retract","PRINT");
    step(320,showTicket);
  }catch(err){
    ticket=null;
    el("err").textContent=err.message||"打印失败，请重试。";
  }finally{
    busy=false;
    el("event").disabled=el("name").readOnly=el("id").readOnly=el("verified").disabled=false;
    refresh();
  }
};
el("back").onclick=()=>{
  clearTimeout(timer);
  ticket=null;
  el("verified").checked=false;
  el("actions").hidden=el("result").hidden=el("fallback").hidden=true;
  el("start").hidden=false;
  el("ticketArt").removeAttribute("src");
  el("json").value="";
  el("copyState").textContent="";
  el("sound").disabled=false;
  phaseTo("form","READY");
  refresh();window.scrollTo(0,0);
  focusOn("name");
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
    if(el("json").value!==payload)return;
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
  if(phase!=="free"||!ticket)return;
  el("saveState").textContent="如未弹出下载，请长按上方票根保存。";
  download(el("ticketArt").src,current().id+"_"+ticket.credential.ticket+".png");
};
TicketArt.banner();
load();
