// Run with Node 22+ from the source repository root. Only synthetic data.
const fs=require("node:fs");
const assert=require("node:assert/strict");
const {issue,events,status}=require("../web/credential.js");
const e=require("../web/config/events.json").events.find(e=>e.id==="STUDIO-DEMO")||{id:"STUDIO-DEMO"};
const csv=s=>'"'+s.replaceAll('"','""')+'"';
const str=JSON.stringify;
const time="2026-12-31 18:30:00";
const date=1798713000000;
(async()=>{
 const sample=await issue({...e,id:"TEST-001"},{id:"２０２３０４７１１４",name:" 测试甲 "},date);
 assert.equal(sample.credential.type,"campus");
 const anyId=await issue(e,{id:"0000112233",name:"示例甲"});
 assert.equal(anyId.credential.id,"0000112233");
 for(const legacy of ["student","staff"]){
   assert.equal((await issue(e,{id:"0000112233",type:legacy,name:"示例甲"})).key,anyId.key);
 }
 const alt=await issue({...e,id:"TEST-001"},{id:"2023047114",name:"测试乙"},date+9000);
 assert.equal(alt.key,sample.key);
 await assert.rejects(issue(e,{name:"某",id:"20230001"}));
 const sampleEvent={...e,form_url:"https://example.org/form",start:"2026-12-30 18:00:00",end:"2026-12-31 19:00:00",status:"open"};
 const rows=events({v:1,events:[sampleEvent,{...sampleEvent,id:"TEST-002",start:"2026-12-31 17:00:00"}]});
 assert.equal(rows[0].id,"TEST-002");
 assert.equal(status(rows[0],Date.parse("2026-12-31T19:00:00+08:00")),"开放报名");
 assert.equal(status(rows[0],Date.parse("2026-12-31T19:00:01+08:00")),"报名已截止");
 const sampleList=[sample];
 const lines=["序号,提交答卷时间,1.抽奖凭证"];
 function add(c,t=time){lines.push([lines.length,t,csv(typeof c==="string"?c:str(c))].join(","));}
 for(let i=1;i<=100;i++){
   const issued=await issue(e,{name:"演示嘉宾 "+String(i).padStart(3,"0"),id:"2025"+String(i).padStart(6,"0")},date+i);
   if(i<=10)sampleList.push(issued);
   add(issued.credential);
 }
 const c=sampleList[1].credential;
 add({...c,ts:date+500});
 add({...c,ticket:"0000-0000"});
 add({...c,event:"OTHER"});
 add(c,"2019-01-01 10:00:00");
 add(c,"无效时间");
 add("{未完整复制");
 const conflict=(await issue(e,{name:'样例,甲',id:"2025999999"},date)).credential;
 add(conflict);add({...conflict,name:'样例"乙'});
 add({...c,v:2});
 fs.writeFileSync("tests/rehearsal.csv","\uFEFF"+lines.join("\r\n")+"\r\n");
 fs.writeFileSync("tests/vectors.json",JSON.stringify(sampleList,null,2));
 console.log("JS checks passed · 11 vectors · 109 CSV records");
})().catch(e=>{console.error(e);process.exitCode=1});
