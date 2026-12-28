const assert=require("node:assert/strict");
const {chromium}=require("playwright");
const {pathToFileURL}=require("node:url");
const {events}=require("../web/credential.js");
const event={id:"TEST-FS",name:"报名测试",status:"open",start:"2020-01-01 00:00:00",end:"2099-12-31 23:59:59",
  form_url:"https://my.feishu.cn/share/base/form/shrcnJ1R7O1Sd5YNDrsY9w108Kb?from=test"};
const config={v:1,events:[event]};
const reg=require("../web/registration.js");
assert(!reg.isFeishu({...event,form_url:event.form_url.replace("cn/","cn.example.org/")}));
assert.equal(new URL(reg.link({...event,feishu_field:"凭证 A"},"+& #")).searchParams.get("prefill_凭证 A"),"+& #");
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_PATH||undefined});
 try{
  const ctx=await browser.newContext({viewport:{width:360,height:740},reducedMotion:"reduce"});
  let calls=0;
  await ctx.route("**/*",r=>{
    const url=r.request().url();
    if(url.startsWith("file:"))return r.continue();
    if(url.startsWith(event.form_url)){
      calls++;
      return r.fulfill({body:"mock"});
    }
    return r.abort();
  });
  const p=await ctx.newPage();
  p.setDefaultTimeout(8000);
  p.on("pageerror",console.error);
  await p.addInitScript(()=>Object.defineProperty(navigator,"clipboard",{value:{writeText:async x=>{
    if(window.deny)throw Error("denied");
    window.copied=x;
  }}}));
  await p.goto(pathToFileURL(require.resolve("../web/index.html")).href);
  await p.setInputFiles("#config",{name:"events.json",mimeType:"application/json",buffer:Buffer.from(JSON.stringify(config))});
  await p.fill("#name","林小满");await p.fill("#id","0000123456");await p.check("#verified");
  await p.click("#issue");await p.waitForSelector("body[data-phase=attached]");
  await p.click("#tear");await p.waitForSelector("body[data-phase=free]");
  assert.equal(calls,0);
  assert.equal(await p.innerText("#next"),"问卷链接将包含姓名和学工号，请勿分享。\n请核对预填凭证并提交，以问卷提示为准。");
  assert.equal(await p.innerText("#copyLabel"),"前往问卷 · 自动填入凭证");
  assert(await p.locator("#next").evaluate(e=>e.scrollWidth<=e.clientWidth));
  await p.evaluate(()=>window.deny=true);
  const opened=ctx.waitForEvent("page");
  await p.click("#copy");
  const target=await opened;
  await target.waitForLoadState();
  const params=new URL(target.url()).searchParams;
  assert.equal(params.get("prefill_抽奖凭证"),await p.inputValue("#json"));
  assert.equal(params.get("from"),"test");
  assert.equal(calls,1);
  await p.click("#go");await p.waitForSelector("#fallback");
  assert.equal(await p.getAttribute("#manual","href"),event.form_url);
  console.log("Feishu PASS");
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
