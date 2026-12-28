const assert=require("node:assert/strict");
const {chromium}=require("playwright");
const {pathToFileURL}=require("node:url");
const {events}=require("../web/credential.js");
const event={id:"TEST-WJX",name:"报名测试",status:"open",start:"2020-01-01 00:00:00",end:"2099-12-31 23:59:59",
  form_url:"https://tp.wjx.com/vm/YrZQG9Z.aspx",wjx_activity:"YrZQG9Z"};
const config={v:1,events:[event]};
for(const code of ["OTHER","<script>"])assert.throws(()=>events({v:1,events:[{...event,wjx_activity:code}]}));
(async()=>{
 const browser=await chromium.launch({args:["--disable-features=IsolateOrigins,site-per-process","--disable-site-isolation-trials"],executablePath:process.env.CHROME_PATH||undefined});
 try{
  const ctx=await browser.newContext({viewport:{width:360,height:740},reducedMotion:"reduce"});
  let calls=0;
  await ctx.route("**/*",r=>{
    const url=r.request().url();
    if(url.startsWith("file:"))return r.continue();
    if(url==="https://tp.wjx.com/handler/jqemed.ashx?activity=YrZQG9Z&width=750&source=iframe"){
      calls++;
      return r.fulfill({contentType:"application/javascript",body:'document.write("<input id=answer>")'});
    }
    if(url===event.form_url)return r.fulfill({body:"mock survey"});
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
  await p.evaluate(()=>window.deny=true);
  await p.click("#copy");await p.waitForSelector("#fallback");
  await p.click("#manual");await p.waitForSelector("#survey[open]");
  const answer=p.frameLocator("#surveyHost iframe").locator("#answer");
  await answer.fill("draft");
  await p.click("#surveyCopy");await p.waitForSelector("#surveyText");
  await p.click("#surveyClose");
  await p.evaluate(()=>window.deny=false);
  await p.click("#copy");
  await p.waitForSelector("#survey[open]");
  assert.equal(await answer.inputValue(),"draft");
  assert.equal(calls,1);
  assert.equal(await p.evaluate(()=>window.copied),await p.inputValue("#json"));
  const popup=ctx.waitForEvent("page");await p.click("#surveyLink");
  await (await popup).waitForURL(event.form_url);
  await p.click("#surveyClose");await p.click("#back");
  assert.equal(await p.locator("#surveyHost iframe").count(),0);
  console.log("WJX PASS");
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
