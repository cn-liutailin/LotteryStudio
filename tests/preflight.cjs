// Run from the source tree before uploading web/.
const fs=require("node:fs"),path=require("node:path"),assert=require("node:assert/strict");
const root=path.resolve(__dirname,"..");
const read=file=>fs.readFileSync(path.resolve(root,file),"utf8").replace(/^\uFEFF/,"");
const version=read("godot/project.godot").match(/config\/version="([^"]+)"/)[1];
for(const page of ["index","entry"]){
 const html=read("web/"+page+".html");
 assert(html.includes(version),page+" 版本不匹配");
 for(const [,name,query] of html.matchAll(/(?:src|href)="([\w./-]+\.(?:css|js))(?:\?v=([^"]+))?"/g)){
   assert(fs.existsSync(path.join(root,"web",name)),name+" 缺失");
   if(query)assert.equal(query,version,name+" 缓存版本不匹配");
 }
}
const data=JSON.parse(read(process.env.EVENTS_FILE||"web/config/events.json"));
const publicKeys=new Set(["id","name","ticket_title","start","end","event_date","banner_url","form_url","wjx_activity","feishu_field","status"]);
assert.deepEqual(Object.keys(data).sort(),["events","v"]);
const list=require("../web/credential.js").events(data);
assert.equal(list.length,data.events.length,"不可发布演练或草稿");
assert(list.length||process.argv.includes("--allow-empty"),"禁止发布空配置，请先导出 events.json");
for(const e of list){
 assert(Object.keys(e).every(k=>publicKeys.has(k)),"配置包含未公开字段");
 assert(["open","closed"].includes(e.status),"活动状态错误");
 if(e.banner_url)assert.equal(new URL(e.banner_url).protocol,"https:");
}
console.log("PASS",version,list.length,"events");
