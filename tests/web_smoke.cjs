// Run with Node 22+ and Playwright. All HTTP requests are handled in memory.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {chromium}=require('playwright'),{pathToFileURL}=require('node:url');
const web=path.resolve(__dirname,'../web');
const out=process.argv[2]||fs.mkdtempSync(path.join(require('node:os').tmpdir(),'ls-tests-'));
const org='http://127.0.0.1:8024';
const event=process.argv[3]?JSON.parse(fs.readFileSync(process.argv[3],'utf8')).events[0]:
  {id:'GALA-TEST',name:'校园星光音乐节',event_date:'2026-12-31',start:'2020-01-01 00:00:00',end:'2099-01-01 00:00:00',form_url:'https://example.org/form',status:'open'};
const host='https://images.example.org';
event.banner_url??=host+'/gala.png?size=1600&v=2';
const config=(...events)=>({v:1,events});
(async()=>{
 const browser=await chromium.launch({executablePath:process.env.CHROME_PATH||undefined});
 try{
  const ctx=await browser.newContext({viewport:{width:390,height:844},isMobile:true,hasTouch:true});
  let data=null,poster;
  const bars='<svg xmlns="http://www.w3.org/2000/svg" width="900" height="900"><rect width="900" height="900" fill="red"/><rect y="190" width="900" height="520" fill="#146b91"/></svg>';
  await ctx.route('**/*',route=>{
   const u=new URL(route.request().url());
   if(u.origin===host){
    const headers={'access-control-allow-origin':'*'};
    if(u.pathname==='/blocked')return route.fulfill({headers:{'access-control-allow-origin':'https://elsewhere.example.org'},contentType:'image/svg+xml',body:bars});
    if(u.pathname==='/slow')return setTimeout(()=>route.fulfill({headers,body:bars,contentType:'image/svg+xml'}).catch(()=>{}),450);
    if(u.pathname==='/square')return route.fulfill({headers,contentType:'image/svg+xml',body:bars});
    if(u.pathname==='/gala.png')return route.fulfill({headers,contentType:'image/png',body:poster});
    return route.abort();
   }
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
  // A local 16:9 fixture, never published with the web files.
  poster=Buffer.from(await page.evaluate(()=>{
   const c=document.createElement('canvas');c.width=1600;c.height=900;
   const g=c.getContext('2d');
   const bg=g.createLinearGradient(0,0,1400,900);
   bg.addColorStop(0,'#25105f');bg.addColorStop(1,'#983157');g.fillStyle=bg;g.fillRect(0,0,1600,900);
   g.fillStyle='#ffb046';g.beginPath();g.arc(1230,370,272,0,Math.PI*2);g.fill();
   g.lineWidth=9;
   for(let i=0;i<23;i++){
    g.strokeStyle=i%2?'#ff8778':'#ffdc8a';g.beginPath();g.moveTo(-10,630+i*14);
    g.bezierCurveTo(640,160+i*23,790,1210-i*14,1650,250+i*25);g.stroke();
   }
   g.fillStyle='#ffeba8';g.font='bold 40px sans-serif';g.fillText('C A M P U S    /    L I V E     +     2 0 2 6',92,140);
   g.font='bold 152px sans-serif';g.fillText('星光音乐节',78,353);
   g.font='bold 44px sans-serif';g.fillText('12.31    ✦    STARLIGHT FESTIVAL',92,446);
   return c.toDataURL().split(',')[1];
  }),'base64');
  data=config({...event,id:'STUDIO-DEMO'},{...event,status:'draft'});await disabled('');
  data=config(event);await disabled('?event=OTHER');
  data=config({...event,status:'closed'});await page.goto(org);
  await page.waitForSelector('#fields');assert(await page.isDisabled('#issue'));
  data=config(event);
  await page.goto(org+'/?event='+event.id);await page.waitForSelector('#fields');
  await page.waitForFunction(()=>document.querySelector('#scene').height===612);
  await shot('form');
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
  assert.deepEqual(fs.readFileSync(path.join(out,'ticket.png')),Buffer.from((await page.getAttribute('#ticketArt','src')).split(',')[1],'base64'));
  const inspect=()=>page.evaluate(()=>{
   const img=document.querySelector('#ticketArt'),c=document.createElement('canvas');
   c.width=img.naturalWidth;c.height=img.naturalHeight;
   const g=c.getContext('2d');g.drawImage(img,0,0);
   const pixel=(x,y)=>Array.from(g.getImageData(x,y,1,1).data).slice(0,3);
   return [c.width,c.height,pixel(838,240),pixel(47,25),pixel(47,610),pixel(47,613)];
  });
  const art=await inspect();
  assert.deepEqual(art.slice(0,3),[1088,1654,[255,176,70]]);
  assert.deepEqual(art[5],[230,86,57]);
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
  await page.setViewportSize({width:390,height:844});
  const other=(id,banner_url)=>({...event,id,name:id,banner_url});
  data=config(event,other('BLUE',host+'/square'),other('DELAY',host+'/slow'),other('BLOCKED',host+'/blocked'),other('BROKEN',host+'/missing'),other('LEGACY'));
  await page.goto(org+'/?event=DELAY');
  await page.selectOption('#event',event.id);
  await page.waitForTimeout(600);
  await print();assert.deepEqual(await inspect(),art);await tear();
  await page.click('#back');await page.selectOption('#event','BLUE');
  await print();await tear();
  const blue=await inspect();
  for(const color of blue.slice(2,5))assert.deepEqual(color,[20,107,145],'square image center crop');
  assert.equal(JSON.parse(await page.inputValue('#json')).event,'BLUE');
  for(const id of ['BLOCKED','BROKEN','LEGACY']){
   await page.click('#back');await page.selectOption('#event',id);
   await print();await tear();
   const fallback=await inspect();
   assert.notDeepEqual(fallback[2],art[2]);assert.notDeepEqual(fallback[2],blue[2]);
   assert.equal(await page.evaluate(()=>!document.querySelector('#bannerNote').hidden),id!=='LEGACY');
   assert.equal(JSON.parse(await page.inputValue('#json')).event,id);
   await shot(id);
  }
  await page.setViewportSize({width:1280,height:720});
  await page.goto(pathToFileURL(path.join(web,'index.html')).href);
  await page.setInputFiles('#config',{name:'events.json',mimeType:'application/json',buffer:Buffer.from(JSON.stringify(config({...event,name:'校园音乐节暨迎新晚会'.repeat(3),event_date:''})))});
  await print();await tear();await shot('desktop');
  await page.click('#go');await page.waitForURL(event.form_url);
  assert.deepEqual(errors,[]);console.log('WEB PASS',out);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

