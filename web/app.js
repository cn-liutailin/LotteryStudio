"use strict";
const el=id=>document.getElementById(id);
const currentYear=new Date().getFullYear();
el("year").textContent=currentYear;
const local=location.protocol==="file:";
let list=[],ticket=null,busy=false,copied=false;
const current=()=>list[el("event").selectedIndex];
// A delayed response must never replace the image of a newly selected event.
let selectedBanner=null;
function selectBanner(){
  const event=current();
  selectedBanner?.cancel?.();
  const job={event,ready:Promise.resolve(null)};
  selectedBanner=job;
  TicketArt.banner();
  el("bannerNote").hidden=true;
  if(!event?.banner_url)return;
  let url;
  try{
    url=new URL(event.banner_url);
    if(url.protocol!=="https:"||url.username||url.password)throw Error();
  }catch{el("bannerNote").hidden=false;return}
  job.ready=new Promise(resolve=>{
    const img=new Image();
    function finish(art){
      clearTimeout(timer);
      img.onload=img.onerror=null;
      job.cancel=null;
      resolve(art);
    }
    job.cancel=()=>{finish(null);img.removeAttribute("src")};
    const timer=setTimeout(job.cancel,5000);
    img.crossOrigin="anonymous";
    img.referrerPolicy="no-referrer";
    img.onload=()=>{
      try{finish(TicketArt.cropBanner(img))}
      catch{finish(null)}
    };
    img.onerror=()=>finish(null);
    img.src=url.href;
  });
  job.ready.then(art=>{
    if(job!==selectedBanner)return;
    if(art)TicketArt.banner(art);
    else el("bannerNote").hidden=false;
  });
}
function unavailable(message){
  list=[];
  el("event").disabled=el("issue").disabled=true;
  el("fields").hidden=true;
  el("notice").hidden=false;
  el("notice").textContent=message;
}
// Keep the native selector readable in one line, including on narrow phones.
const measure=document.createElement("canvas").getContext("2d");
function fitEventName(){
  const select=el("event"),label=select.selectedOptions[0]?.text;
  if(!select.clientWidth||!label)return;
  const css=getComputedStyle(select);
  const width=select.clientWidth-parseFloat(css.paddingLeft)-parseFloat(css.paddingRight)-4;
  measure.font=css.fontWeight+" 16px "+css.fontFamily;
  const natural=measure.measureText(label).width;
  select.style.fontSize=Math.max(13,Math.min(16,Math.floor(160*width/natural)/10))+"px";
  select.title=label;
}
if("ResizeObserver" in window)new ResizeObserver(fitEventName).observe(el("event"));
else addEventListener("resize",fitEventName);

function configure(config){
  list=Lottery.events(config);
  if(!list.length)return unavailable("暂无开放活动，请等待主办方通知。");
  const id=new URLSearchParams(location.search).get("event");
  const selected=id!==null?list.find(e=>e.id===id):list.find(e=>Lottery.status(e)==="开放报名")||list[0];
  if(!selected)return unavailable("找不到本场活动，请重新扫描主办方提供的二维码。");
  el("event").replaceChildren(...list.map(e=>new Option(e.name.replace(/[\r\n]/g,""),e.id)));
  el("event").value=selected.id;
  el("event").disabled=el("fields").hidden=false;
  el("local").hidden=el("notice").hidden=true;
  fitEventName();
  selectBanner();
  refresh();
  setInterval(refresh,10000);
}
async function load(){
  if(local){
    unavailable("本地打开时，请先载入活动配置。");
    el("local").hidden=false;
    el("config").onchange=async ev=>{
      const file=ev.target.files[0];
      if(!file)return;
      try{configure(JSON.parse(await file.text()))}
      catch{unavailable("配置无效，请重新选择工作台导出的文件。")}
      ev.target.value="";
    };
    return;
  }
  try{
    const response=await fetch("./config/events.json",{cache:"no-store"});
    if(!response.ok)throw Error();
    configure(await response.json());
  }catch{unavailable("暂时无法载入活动，请刷新页面或联系主办方。")}
}
function refresh(){
  const e=current();
  if(!e)return;
  el("year").textContent=/^\d{4}-\d\d-\d\d$/.test(e.event_date)?e.event_date.slice(0,4):currentYear;
  const state=Lottery.status(e),soon=state==="尚未开始";
  el("state").textContent=state+"  ·  "+(soon?e.start:e.end).slice(0,16)+(soon?" 开始":" 截止")+"（北京时间）";
  el("issue").disabled=busy||state!=="开放报名";
}
el("event").onchange=()=>{el("verified").checked=false;fitEventName();selectBanner();refresh()};
el("form").oninput=ev=>{
  el("err").textContent="";
  if(ev.target!==el("verified")) el("verified").checked=false;
};

let playing=null, timer=0, audio=null, sound=true, phase="form";
function phaseTo(next,label){
  phase=next;
  document.body.dataset.phase=phase;
  el("display").textContent=label;
}
function step(ms,fn){
  clearTimeout(timer);
  if(reducedMotion.matches)fn();
  else timer=setTimeout(fn,ms);
}
function say(message){
  el("announce").textContent=message;
}
function focusOn(id){
  el(id).focus({preventScroll:true});
}
// Optional, locally synthesized motor pulses and a short paper rip.
function enableAudio(){
  try{
    if(sound){
      audio ??= new (window.AudioContext||window.webkitAudioContext)();
      audio.resume().catch(()=>{});
    }
  }catch{sound=false;el("sound").hidden=true}
  el("sound").setAttribute("aria-pressed",String(sound));
}
el("sound").onclick=()=>{
  sound=!sound;
  if(!sound&&playing)playing.stop();
  enableAudio();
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
  say("正在抽取幸运号码");
  if(!reducedMotion.matches)foley("motor");
  step(1970,()=>{
    phaseTo("attached","TEAR");
    el("pull").disabled=el("tear").disabled=false;
    el("clue").textContent="点击撕下票根";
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
    Pass.reveal();
    el("tear").hidden=true;
    el("actions").hidden=false;
    say("票根已撕下。"+el("next").textContent);
    focusOn("copy");
  });
}
el("pull").onclick=detach;
// A mouse drag can end in a synthetic click on the same button. Only accept taps.
let tearStart=null;
el("tear").onpointerdown=e=>{tearStart=[e.clientX,e.clientY]};
el("tear").onclick=e=>{
  if(e.detail && tearStart && Math.hypot(e.clientX-tearStart[0],e.clientY-tearStart[1])>10)return;
  detach();
};
el("form").onsubmit=async ev=>{
  ev.preventDefault();
  if(busy||phase!=="form")return;
  const e=current();
  if(!e||Lottery.status(e)!=="开放报名")return refresh();
  const input={name:el("name").value,id:el("id").value};
  enableAudio();
  busy=true;
  el("err").textContent="";
  el("event").disabled=el("name").readOnly=el("id").readOnly=el("verified").disabled=true;
  refresh();
  try{
    ticket=await Lottery.issue(e,input);
    if(selectedBanner?.event!==e)selectBanner();
    el("issueLabel").textContent="正在准备票根…";
    const art=await selectedBanner.ready;
    if(e!==current())throw Error("活动已切换，请重新确认信息。");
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
    img.src=TicketArt.print(e,ticket,code,art);
    Pass.rest();
    if(img.decode)await img.decode();
    if(Lottery.status(e)!=="开放报名")throw Error("报名已截止，请联系工作人员。");
    el("manual").href=e.form_url;
    el("next").textContent="请将完整凭证粘贴到问卷并提交。";
    if(Registration.isFeishu(e)){
      el("next").textContent="问卷链接将包含姓名和学工号，请勿分享。\n请核对预填凭证并提交，以问卷提示为准。";
      el("copyLabel").textContent="前往问卷 · 自动填入凭证";
      el("go").textContent="手动复制凭证";
    }
    el("saveState").textContent=code?"":"二维码未生成，请保存票根，兑奖时可手动查号。";
    document.activeElement?.blur();
    window.scrollTo(0,0);
    el("start").hidden=true;
    phaseTo("arriving","READY");
    step(420,showTicket);
  }catch(err){
    ticket=null;
    el("json").value="";
    el("ticketArt").removeAttribute("src");
    el("err").textContent=err.message||"打印失败，请重试。";
  }finally{
    el("issueLabel").textContent="抽取幸运号码";
    busy=false;
    el("event").disabled=el("name").readOnly=el("id").readOnly=el("verified").disabled=false;
    refresh();
  }
};
el("back").onclick=()=>{
  Pass.reset();
  el("poster").hidden=true;
  el("poster").removeAttribute("src");
  for(const id of ["title","number","suffix","person","saveState"])el(id).textContent="";
  clearTimeout(timer);
  ticket=null;
  copied=false;
  el("actions").classList.remove("copied");
  el("copyLabel").textContent="复制凭证";
  el("go").textContent="复制并前往问卷 →";
  el("next").hidden=el("go").hidden=false;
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
function openForm(){
  if(Lottery.status(current())==="开放报名")return true;
  el("copyState").textContent="报名已截止，请联系工作人员。";
  return false;
}
el("manual").onclick=openForm;
async function copy(go){
  const issued=ticket;
  if(!issued||phase!=="free"||(go&&!openForm()))return;
  try{
    await navigator.clipboard.writeText(el("json").value);
    if(ticket!==issued)return;
    copied=true;
    el("actions").classList.add("copied");
    el("fallback").hidden=el("next").hidden=true;
    el("go").hidden=false;
    el("copyLabel").textContent="再次复制凭证";
    el("copyState").textContent="已复制完整凭证，请在问卷中粘贴并提交。";
    el("go").textContent="前往问卷登记 →";
    if(go&&openForm())location.assign(current().form_url);
  }catch{
    if(ticket!==issued)return;
    copied=false;
    el("actions").classList.remove("copied");
    el("copyLabel").textContent="重新复制凭证";
    el("next").hidden=el("go").hidden=true;
    el("fallback").hidden=false;
    el("copyState").textContent="浏览器未允许自动复制，请手动复制。";
    el("json").focus();el("json").select();
    el("fallback").scrollIntoView({block:"nearest"});
  }
}
function download(url,name) {
  const a=document.createElement("a");a.href=url;a.download=name;
  document.body.append(a);a.click();a.remove();
}
el("go").onclick=()=>{
  if(Registration.isFeishu(current())){
    el("fallback").hidden=false;
    el("json").focus();el("json").select();
    el("copyState").textContent="请复制完整凭证，再打开原问卷粘贴并提交。";
    return;
  }
  if(!copied)return copy(true);
  if(openForm())el("manual").click();
};
el("copy").onclick=()=>{
  if(!Registration.isFeishu(current()))return copy(false);
  if(!ticket||phase!=="free"||!openForm())return;
  const link=document.createElement("a");
  link.target="_blank";link.rel="noopener noreferrer";
  link.href=Registration.link(current(),el("json").value);
  link.click();
  el("copyState").textContent="若未打开或未预填，请选择手动复制凭证。";
};
el("save").onclick=()=>{
  if(phase!=="free"||!ticket)return;
  const poster=el("poster");
  if(!poster.hasAttribute("src"))poster.src=TicketArt.poster(el("ticketArt"));
  poster.hidden=false;
  el("saveState").textContent="如未弹出下载，请长按上方图片保存。";
  download(poster.src,current().id+"_"+ticket.credential.ticket+".png");
};
TicketArt.banner();
load();
