const {chromium}=require('playwright')
const {pathToFileURL}=require('node:url');
const path=require('node:path');
const assert=require('node:assert/strict');
(async()=>{const browser=await chromium.launch({executablePath:process.env.BROWSER_EXE||undefined,headless:true,args:['--disable-background-networking','--no-first-run','--disable-sync','--disable-extensions']});
try {
const p=await browser.newPage({viewport:{width:390,height:844},hasTouch:true,isMobile:true});
p.setDefaultTimeout(2800);const errors=[];p.on('pageerror',e=>{errors.push(e.message);console.log('Error',e.message)});
await p.goto(pathToFileURL(path.resolve(process.argv[2]||'Momentum-Trainingskompass.html')).href);
const shot=async n=>{if(process.env.KOMPASS_BILDER){await p.waitForTimeout(360);await p.screenshot({path:'Ring-'+n+'.png',fullPage:false})}};
const tap=async n=>p.locator('[data-do="'+n+'"]').last().tap();
const body=async()=>await p.locator('dialog').innerText();
const go=async n=>{let b=await p.locator('[data-do="'+n+'"] text').first().boundingBox();await p.touchscreen.tap(b.x+b.width/2,b.y+b.height/2);await p.waitForTimeout(100)}
const seg=async n=>{assert.equal(await p.locator('main svg.wheel').count(),1);assert.equal(await p.locator('.segment').count(),n)}


const g=k=>go('go:'+k)
const v=s=>p.evaluate(s)
const btn=async k=>p.locator('main [data-do="'+k+'"]').first().tap()
const cta=()=>p.locator('main .cta').tap()
const result=await p.evaluate(()=>{
 const missing=[],bad=[],trim=[],over=[],badJump=[]
 for(const key of Object.keys(N)){
  try{
   historyStack=[];state={tab:'move',keys:[],ring:'move',type:''}
   jump(key)
   if(!kids(state.ring).length||!document.querySelector('.segment'))badJump.push(key)
   if(!paths[key])missing.push(key)
  }catch(e){badJump.push([key,e.message])}
 }
 for(const ring of Object.keys(edges)){
  historyStack=[];state={tab:'move',keys:[],ring,type:''}
  const entries=cells()
  main.innerHTML=wheel(entries)
  const segments=[...main.querySelectorAll('.segment')]
  if(segments.length!==entries.length)bad.push(ring)
  for(const s of segments){
   const f=s.querySelector('path')
   const node=s.dataset.do.split(':')[1]
   if(s.textContent.includes('…'))trim.push(node)
   for(const txt of s.querySelectorAll('text')){
    const bb=txt.getBBox()
    if([bb.x+1,bb.x+bb.width-1].some(x=>[bb.y+2,bb.y+bb.height-2].some(y=>!f.isPointInFill(new DOMPoint(x,y)))))over.push(node)
   }
  }
 }
 return {missing,bad,badJump:badJump.slice(0,8),trimCount:trim.length,trim:trim.slice(0,18),overCount:over.length,over:over.slice(0,30)}
})
console.log(result);assert.equal(result.badJump.length+result.missing.length+result.bad.length+result.overCount+result.trimCount,0)
await v("home('move',false)");await shot('Bewegungen');await seg(5);await g('pull');await seg(3);await g('pull_0');await seg(2);await g('oneArm');await cta()
assert.ok((await body()).includes('Latzug einarmig'));await tap('close')
await go('back');await go('back');await btn('compare:arms');await g('oneArm');await g('pull_0');await cta();assert.ok((await body()).includes('Latzug einarmig'));await tap('close')
await btn('tab:type');await g('stretch');await shot('Dehnfilter');await seg(4);await g('lower');await seg(8);await shot('DehnBeine');await g('calves');await shot('DehnWade');await cta();assert.ok((await body()).includes('Wadendehnung'));assert.ok(!(await body()).includes('Wadenheben'));await tap('close');await g('m2656');await g('m2657');await g('m2659');await cta();assert.ok((await body()).includes('Keine passende Übung'));await tap('close')
await btn('tab:type');await g('strength');await btn('tab:body');await g('upper');await g('triceps');await btn('count');await shot('Kraftprofil');await g('iso');await cta();assert.ok((await body()).includes('Trizepsstrecken'));await tap('close')
await btn('tab:type');await g('mobility');await g('shaft');await g('spineSites');await g('R12');await g('R12_0');await g('active_1');await btn('age');await cta();assert.ok((await body()).includes('BWS strecken'));await tap('close')
await btn('reset');await btn('tab:move');await g('coreMove');await g('active');await g('active_1');await g('bws');await cta();assert.ok((await body()).includes('BWS strecken'));await tap('close')
await btn('search');await p.locator('input').fill('soleus');await p.locator('[data-do="jump:m2660"]').first().tap();await shot('Soleus');await btn('detail:m2660');assert.ok((await body()).includes('WA02'));await tap('close')
await v("home('type',false)")
await g('stretch');await g('lower');await g('calves');await btn('compare:method');await seg(4);await go('back');await seg(2);await btn('clear');assert.equal(await v("state.keys.join()"),"lower,calves")
await btn('tab:move');await g('pull');await btn('compare:work');await g('static');await g('over');await seg(2);await shot('Isometrie')
await btn('tab:body');await g('regionCore');await btn('compare:coreMove');await g('active');await g('active_1');await g('bws');await cta();assert.ok((await body()).includes('BWS strecken'));await tap('close')
await btn('tab:type');await btn('compare:moreType');await seg(7);await g('agility');await seg(3);await go('back');await seg(7)
await btn('tab:move');await g('pull');await g('pull_0');await g('oneArm');await btn('count');assert.equal(await v('stat(state.keys).sets'),4)
await p.selectOption('#span','7');assert.equal(await v('stat(state.keys).val'),0)
await btn('age');assert.equal(await v('stat(state.keys).last'),19);await btn('count');assert.equal(await v('period()'),7);await p.selectOption('#span','30')
for(const width of [320,390,430]){
 await p.setViewportSize({width,height:800})
 const overflow=await v(`(()=>{const bad=[];for(const k of ['upper','lower','m2657','m2041','R12','A05','L09','m2197','m2523','kurs06','reg12','posture','coreMove','type','work','over','moreMove','moreType','oneArm']){home('move',false);jump(k);if(document.body.scrollWidth>innerWidth)bad.push(k)}return bad})()`)
 assert.deepEqual(overflow,[])
}
console.log("320, 390, 430 OK")
await v("home('move',false);compare('course');go('course_2');go('kurs10');select('course:kurs10')")
assert.equal(await v('stat(state.keys).sets'),4)
for(const key of ["'local','R12','active_1'","'bws','active_1'","'mobility','R12','R12_0','active_1'"])assert.deepEqual(await v("stat(["+key+"]).rows.map(r=>r.day)"),[12,26])
assert.equal(await v("stat(['stretch','calves','m2660']).all.length"),0)
assert.equal(await v("stat(['strength','triceps','compound']).sets"),40)
assert.equal(await v("stat(['strength','triceps','iso']).sets"),4)
assert.equal(await v("stat(['forearms']).val"),null)
assert.equal(errors.length,0);console.log('Paths OK')
}finally{await browser.close()}})().catch(e=>{console.error(e.stack);process.exitCode=1});