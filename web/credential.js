"use strict";
const Lottery = (() => {
  const alphabet = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
  function normalized(name, id) {
    const clean = name.normalize("NFC").trim();
    const number = id.normalize("NFKC").trim();
    if (!clean || [...clean].length>60 || /[\x00-\x1f\x7f]/.test(clean)) throw Error("请按校园卡填写姓名。");
    if (!/^[0-9]{10}$/.test(number)) throw Error("请填写 10 位数字学工号。");
    return {name:clean,id:number,type:"campus"};
  }
  async function issue(e, input, time=Date.now()) {
    const {name,id,type} = normalized(input.name,input.id);
    if (!globalThis.crypto?.subtle) throw Error("此浏览器不支持安全摘要，请使用 HTTPS 在系统浏览器中打开。");
    const source = ["LS1",e.id,type,id].join("|");
    const raw = new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(source)));
    const key = Array.from(raw,b=>b.toString(16).padStart(2,"0")).join("").toUpperCase();
    let code="", left=0, buffer=0;
    for (const b of raw) {
      buffer = (buffer<<8)|b;
      left+=8;
      while (left>=5) {
        left-=5;
        code+=alphabet[(buffer>>>left)&31];
      }
      if (code.length>=12) break;
      buffer&=(1<<left)-1;
    }
    const ticket=code.slice(0,4)+"-"+code.slice(4,8);
    const credential={v:1,event:e.id,type,name,id,ticket,ts:time};
    return {credential,key,qr:"LS1:"+e.id+":"+key,suffix:code.slice(8,12)};
  }
  function period(value) {return Date.parse(value.replace(" ","T")+"+08:00");}
  function status(e,now=Date.now()) {
    if(e.status!=="open" || now>=period(e.end)+1000) return "报名已截止";
    if(now<period(e.start)) return "尚未开始";
    return "开放报名";
  }
  function events(config) {
    if(config.v!==1 || !Array.isArray(config.events)) throw Error("活动配置版本不匹配。");
    const seen=new Set();
    const list=config.events.filter(e=>e.status!=="draft" && e.id!=="STUDIO-DEMO");
    for (const e of list) {
      if(!/^[A-Z0-9][A-Z0-9_-]{2,47}$/.test(e.id) || seen.has(e.id) || typeof e.name!=="string" ||
         !e.name.trim() ||
         !(period(e.start)<period(e.end)) || new URL(e.form_url).protocol!=="https:")
        throw Error("活动配置不完整，请联系工作人员。");
      if(e.wjx_activity){
        const u=new URL(e.form_url), match=u.pathname.match(/^\/(?:vm|vj)\/([\w-]+)\.aspx$/i);
        if(typeof e.wjx_activity!=="string"||! /^[\w-]{1,64}$/.test(e.wjx_activity)||
           !/^(?:[\w-]+\.)*wjx\.(cn|com)$/.test(u.hostname)||u.username||u.password||
           (match&&match[1]!==e.wjx_activity))throw Error("问卷星活动码与链接不匹配。");
      }
      seen.add(e.id);
    }
    return list.sort((a,b)=>period(b.start)-period(a.start));
  }
  return {issue,events,status,normalized};
})();
if(typeof module!=="undefined") module.exports=Lottery;
