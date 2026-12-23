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
  await page.addInitScript(()=>{
   const draw=CanvasRenderingContext2D.prototype.fillText;
   window.labels=[];
   CanvasRenderingContext2D.prototype.fillText=function(value,x,y,...rest){
    if(this.canvas.width===1088)window.labels.push([value,x,y,this.canvas.height]);
    return draw.call(this,value,x,y,...rest);
   };
  });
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
   g.font='bold 152px sans-serif';g.fillText('活力北青',78,353);
   g.font='bold 44px sans-serif';g.fillText('12.31    ✦    NEW YEAR GALA',92,446);
   return c.toDataURL().split(',')[1];
  }),'base64');
  data=config({...event,id:'STUDIO-DEMO'},{...event,status:'draft'});await disabled('');
  data=config(event);await disabled('?event=OTHER');
  data=config({...event,status:'closed'});await page.goto(org);
  await page.waitForSelector('#fields');assert(await page.isDisabled('#issue'));
  data=config(event);
  await page.goto(org+'/?event='+event.id);await page.waitForSelector('#fields');
  await page.waitForFunction(()=>document.querySelector('#scene').height===612);
  assert.equal(await page.locator('#motion,.serial,#corner,#reverse,#turn,#spin,.curl').count(),0);
  assert(await page.evaluate(()=>[...document.querySelectorAll("#form,#scene,#form input,#event,#issue")].every(e=>getComputedStyle(e).borderRadius==="0px")));
  assert.equal(await page.locator('#event option:checked').textContent(),event.name.replace(/[\r\n]/g,""));
  assert(await page.locator("#form").evaluate(e=>getComputedStyle(e).maskImage.includes("conic-gradient")));
  const sample=()=>page.locator("#rays").evaluate(c=>c.toDataURL("image/jpeg",.35));
  const idle=await sample();
  await page.mouse.move(11,169);await page.waitForTimeout(90);
  assert(idle!==await sample(),"active particles respond");
  await page.mouse.click(15,419);
  const checkPrinter=async()=>{
   const geometry=await page.evaluate(()=>{
    const box=s=>document.querySelector(s).getBoundingClientRect();
    const a=box(".brand div"),b=box(".panel"),c=box("#sound"),d=box("#display");
    return [Math.abs(c.width-c.height)<.1,a.right<b.left,b.right<c.left,d.right<b.right,d.left>b.left];
   });
   assert(geometry.every(Boolean),"printer branding, display and round sound button fit");
  };
  if(event.ticket_title)assert(await page.locator("#event").evaluate(select=>{
   const css=getComputedStyle(select),g=document.createElement("canvas").getContext("2d");
   g.font=css.fontWeight+" "+css.fontSize+" "+css.fontFamily;
   return css.whiteSpace==="nowrap"&&g.measureText(select.title).width<=select.clientWidth-parseInt(css.paddingLeft)-parseInt(css.paddingRight);
  }),"sample title fits on one line");
  await shot('form');
  const print=async()=>{
   assert(!await page.isVisible('#printer'));
   await page.fill('#name','林小满');await page.fill('#id','0000123456');await page.check('#verified');
   await page.click('#issue');await page.waitForSelector('body[data-phase=attached]');await checkPrinter();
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
  const labels=await page.evaluate(()=>window.labels);
  if(event.ticket_title)assert.deepEqual(labels.filter(l=>l[3]===330).map(l=>l[0]),event.ticket_title.split("\n"));
  assert(labels.some(l=>l[0]===event.event_date.replaceAll("-",".")&&l[1]===1026&&l[2]===1582));
  assert(!labels.some(l=>/领票日期|活动日期|^LS\s/.test(l[0])));
  const paper=page.locator('#paper');
  const rect=await paper.boundingBox(),x=rect.x+rect.width*.51,y=rect.y+rect.height*.5;
  await page.mouse.move(x+56,y-82);await page.waitForTimeout(350);
  assert(await paper.evaluate(p=>p.style.getPropertyValue('--lx')!==""));
  const tilt=page.locator("#tilt");
  const facing=()=>tilt.evaluate(t=>new DOMMatrix(getComputedStyle(t).transform).m33);
  assert(await facing()<.999&&await facing()>.94,"bounded tilt on hover");
  await page.mouse.move(rect.x+rect.width-16,rect.y+40);
  await page.waitForTimeout(150);await shot("tilted");
  // Both the downloaded file and the live title use this left-aligned print master.
  const left=await page.evaluate(()=>{
   const img=document.querySelector("#ticketArt"),c=document.createElement("canvas");
   c.width=img.naturalWidth;c.height=img.naturalHeight;
   const g=c.getContext('2d');g.drawImage(img,0,0);
   const px=g.getImageData(0,655,c.width,185).data;
   for(let i=0;i<c.width;i++)for(let j=0;j<185;j++)if(px[(j*c.width+i)*4]>150)return i;
  });
  assert(left>=56&&left<=84,"event title begins at the left text margin");
  const dl=page.waitForEvent('download');await page.click('#save');await (await dl).saveAs(path.join(out,'ticket.png'));
  assert.deepEqual(fs.readFileSync(path.join(out,'ticket.png')),Buffer.from((await page.getAttribute('#ticketArt','src')).split(',')[1],'base64'));
  await page.mouse.move(x+62,y);await page.mouse.down();await page.mouse.move(x-63,y,{steps:6});await page.mouse.up();
  await page.tap("#ticketArt");
  assert(await page.isVisible("#ticketArt")&&await page.isVisible("#copy"));
  assert(await facing()>.94,"tap and swipe never turn over");
  await page.mouse.move(5,5);await page.waitForTimeout(430);
  assert.equal(await facing(),1,"returns to flat");
  const inspect=()=>page.evaluate(()=>{
   const img=document.querySelector('#ticketArt'),c=document.createElement('canvas');
   c.width=img.naturalWidth;c.height=img.naturalHeight;
   const g=c.getContext('2d');g.drawImage(img,0,0);
   const pixel=(x,y)=>Array.from(g.getImageData(x,y,1,1).data).slice(0,3);
   return [c.width,c.height,pixel(838,240),pixel(47,25),pixel(47,610),pixel(47,613)];
  });
  const art=await inspect();
  assert.deepEqual(art.slice(0,3),[1088,1654,[255,176,70]]);
  assert.deepEqual(art[5],[158,100,49],"gold trim directly below banner");
  await page.click('#copy');
  const c=JSON.parse(await page.evaluate(()=>window.copied));
  assert.equal(c.event,event.id);assert.equal(c.id,'0000123456');assert.equal(c.name,'林小满');
  assert.equal(c.ticket,await page.textContent('#number'));assert(await page.isVisible('.copied #go'));
  await shot('copied');
  const pop=ctx.waitForEvent('page');await page.click('#go');const form=await pop;await form.waitForLoadState();
  assert.equal(form.url(),event.form_url);await form.close();
  await page.click('#back');assert(!await page.isVisible('#printer'));assert.equal(await page.inputValue('#json'),'');
  await print();
  const grip=await page.locator('#tear').boundingBox();
  await page.mouse.move(grip.x+grip.width-9,grip.y+11);
  await page.mouse.down();await page.mouse.move(grip.x+grip.width-79,grip.y+74,{steps:7});await page.mouse.up();
  assert.equal(await page.getAttribute("body","data-phase"),"attached","dragging the corner does not tear");
  await page.click("#pull");await page.waitForSelector('body[data-phase=free]');
  await page.click("#back");
  await page.emulateMedia({reducedMotion:'reduce'});
  await page.setViewportSize({width:320,height:568});await page.evaluate(()=>window.deny=true);
  await print();await tear();await shot('small');
  const quiet=await sample();
  await page.mouse.move(85,180);await page.waitForTimeout(120);
  assert(quiet===await sample()&&await facing()===1,"reduced motion");
  await page.click('#copy');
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
  await print();
  for(const [width,height] of [[1024,600],[1366,768],[1920,1080],[1280,720]]){
   await page.setViewportSize({width,height});await checkPrinter();
  }
  assert(await page.evaluate(()=>{
   const c=document.createElement("canvas");c.width=1088;c.height=1654;
   const g=c.getContext("2d");g.drawImage(document.querySelector("#ticketArt"),0,0);
   return !g.getImageData(799,680,27,265).data.some((v,i)=>i%4===0&&v>150);
  }),"long title leaves clearance beside the seal");
  const date=new Date(JSON.parse(await page.inputValue('#json')).ts+8*3600000).toISOString().slice(0,10).replaceAll("-",".");
  assert(await page.evaluate(d=>window.labels.some(l=>l[0]===d&&l[1]===1026&&l[2]===1582),date));
  await shot("printer");await tear();await shot('desktop');
  await page.click('#go');await page.waitForURL(event.form_url);
  await page.setViewportSize({width:1440,height:960});
  await page.emulateMedia({reducedMotion:"no-preference"});
  data=config({...event,banner_url:""});
  await page.goto(org);await page.waitForSelector("#fields");
  await page.mouse.move(262,308);await page.waitForTimeout(420);await shot("wide");
  await print();await shot("wide-print");await tear();
  await page.mouse.move(805,242);await page.waitForTimeout(450);await shot("collectible");
  assert(await page.isVisible("#ticketArt"));
  assert.deepEqual(errors,[]);console.log('WEB PASS',out);
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
