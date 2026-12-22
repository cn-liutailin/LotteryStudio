// Run with Node 22+ and Playwright. All HTTP requests are handled in memory.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {chromium}=require('playwright'),{pathToFileURL}=require('node:url');
const web=path.resolve(__dirname,'../web');
const out=process.argv[2]||fs.mkdtempSync(path.join(require('node:os').tmpdir(),'ls-tests-'));
const org='http://127.0.0.1:8024';
const event=process.argv[3]?JSON.parse(fs.readFileSync(process.argv[3],'utf8')).events[0]:
  {id:'GALA-TEST',name:'校园星光音乐节',event_date:'2026-12-31',start:'2020-01-01 00:00:00',end:'2099-01-01 00:00:00',form_url:'https://example.org/form',status:'open'};
const config=(...events)=>({v:1,events});
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_PATH||undefined});
 try{
  const ctx=await browser.newContext({viewport:{width:390,height:844},isMobile:true,hasTouch:true});
  let data=null;
  await ctx.route('**/*',route=>{
   const u=new URL(route.request().url());
   if(u.protocol==='file:')return route.continue();
   if(u.origin!==org)return route.fulfill({body:'test-only'});
   if(u.pathname==='/config/events.json'&&data)return route.fulfill({json:data});
   const file=u.pathname==='/'?'index.html':u.pathname.slice(1);
   return fs.existsSync(path.join(web,file))?route.fulfill({path:path.join(web,file)}):route.abort();
  });
  const page=await ctx.newPage(), errors=[];
  page.setDefaultTimeout(5000);
  page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(()=>Object.defineProperty(navigator,'clipboard',{value:{writeText:async text=>{
   if(window.deny)throw Error('denied');
   window.copied=text;
  }}}));
  const shot=async name=>page.screenshot({path:path.join(out,name+'.png'),fullPage:true});
  const disabled=async suffix=>{
   await page.goto(org+'/'+suffix);
   await page.waitForFunction(()=>!document.querySelector('#notice').textContent.startsWith('正在'));
   assert(!await page.isVisible('#printer')&&!await page.isVisible('#fields')&&await page.isDisabled('#issue'));
  };
  await disabled('');await shot('closed');
  data=config({...event,id:'STUDIO-DEMO'},{...event,status:'draft'});await disabled('');
  data=config(event);await disabled('?event=OTHER');
  data=config({...event,status:'closed'});await page.goto(org);
  await page.waitForSelector('#fields');assert(await page.isDisabled('#issue'));
  data=config(event);
  await page.goto(org+'/?event='+event.id);await page.waitForSelector('#fields');await shot('form');
  const print=async()=>{
   assert(!await page.isVisible('#printer'));
   await page.fill('#name','林小满');await page.fill('#id','0000123456');await page.check('#verified');
   await page.click('#issue');await page.waitForSelector('body[data-phase=attached]');
   assert(await page.isVisible('#printer')&&!await page.isVisible('#form'));
  };
  const tear=async()=>{
   await page.click('#tear');await page.waitForSelector('body[data-phase=free]');
   await page.waitForTimeout(670);
   assert(await page.isVisible('#copy'));
   const b=await page.locator('#copy').boundingBox();
   assert(b.y+b.height<=page.viewportSize().height,'copy within first screen');
   assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
  };
  await print();await shot('printing');await tear();await shot('free');
  const dl=page.waitForEvent('download');await page.click('#save');await (await dl).saveAs(path.join(out,'ticket.png'));
  await page.click('#copy');
  const c=JSON.parse(await page.evaluate(()=>window.copied));
  assert.equal(c.event,event.id);assert.equal(c.id,'0000123456');assert.equal(c.name,'林小满');
  assert.equal(c.ticket,await page.textContent('#number'));assert(await page.isVisible('.copied #go'));
  await shot('copied');
  const pop=ctx.waitForEvent('page');await page.click('#go');const form=await pop;await form.waitForLoadState();
  assert.equal(form.url(),event.form_url);await form.close();
  await page.click('#back');assert(!await page.isVisible('#printer'));assert.equal(await page.inputValue('#json'),'');
  await page.emulateMedia({reducedMotion:'reduce'});
  await page.setViewportSize({width:320,height:568});await page.evaluate(()=>window.deny=true);
  await print();await tear();await shot('small');await page.click('#copy');
  assert(await page.isVisible('#fallback'));assert.equal(JSON.parse(await page.inputValue('#json')).ticket,c.ticket);
  await page.setViewportSize({width:1280,height:720});
  await page.goto(pathToFileURL(path.join(web,'index.html')).href);
  await page.setInputFiles('#config',{name:'events.json',mimeType:'application/json',buffer:Buffer.from(JSON.stringify(config({...event,name:'校园音乐节暨迎新晚会'.repeat(3),event_date:''})))});
  await print();await tear();await shot('desktop');
  await page.click('#go');await page.waitForURL(event.form_url);
  assert.deepEqual(errors,[]);console.log('WEB PASS',out);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

