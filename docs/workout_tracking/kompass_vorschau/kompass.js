const icon=(k='right')=>'<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+({search:'M18 10a7.8 7.8 0 1 1-15.6 0 7.8 7.8 0 1 1 15.6 0M16 16l5 5',back:'M21 12H3m7-7-7 7 7 7',right:'m9 6 6 6-6 6',close:'M6 6l12 12M6 18 18 6',info:'M12 11v5m0-9v.4M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0',arrow:'M3 12h17m-7-7 7 7-7 7',swap:'M3 7h17l-4-4M21 17H4l4 4'}[k])+'"/></svg>';
const act=(d,t,c='')=>'<button type="button" class="'+c+'" data-do="'+d+'">'+t+'</button>';
const row=(d,h,b='',n='',extra='')=>act(d,'<span><b>'+h+'</b>'+(b?'<small>'+b+'</small>':'')+'</span>'+(n?'<span class="num">'+n+(extra?'<small>'+extra+'</small>':'')+'</span>':'')+icon(),'item');
const {N,roots,edges,also,profile,categories,records,typeStart}=catalogData
const main=document.querySelector('main'),dlg=document.querySelector('dialog')
const distinct=a=>[...new Set(a)], esc=v=>String(v??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const name=id=>id?N[id].name:'',label=id=>esc(name(id)),kids=k=>edges[k]||[],dim=k=>N[k]?.axis
const rootTabs=['move','body','type'], parents={},paths={}
function walk(k,path=[]){
 if(!paths[k]||path.length<paths[k].length)paths[k]=path
 for(const x of kids(k)){
  (parents[x]??=new Set()).add(k)
  walk(x,[...path,k])
 }
}
for(const k of Object.values(categories).flat())walk(k)
for(const n of Object.values(N))if(n.atlas&&!paths[n.atlas])walk(n.atlas)
const up=k=>[...(parents[k]||[])].filter(x=>dim(x)===dim(k)&&x!=='all')
function expanded(keys){
 const result=new Set(keys)
 for(const x of result)for(const p of up(x))result.add(p)
 return result
}
for(const rec of records){
 // Nur explizite Synonyme werden zusammengeführt. Kein Rückschluss von einer Region auf einen Muskel.
 const tags=rec.tag.slice()
 if(tags.includes('triceps'))tags.push('m2471')
 if(tags.includes('biceps'))tags.push('m2464')
 rec.all=expanded(tags)
}
const tagged=(rec,id)=>rec.all.has(id)
let count=false,days=30,recent=0,historyStack=[],state,searchTerm=''
const period=()=>count?days:recent
function stat(keys){
 const all=records.filter(r=>keys.every(k=>tagged(r,k)))
 const rows=all.filter(r=>!period()||r.day<period())
 const last=rows.length?Math.min(...rows.map(r=>r.day)):null
 const sets=rows.reduce((s,r)=>s+r.sets,0)
 const val=!count?last:sets?sets:!rows.length&&all.some(r=>r.sets>0)?0:null
 return {rows,all,val,last,sets}
}
const ago=d=>d===null?'–':d===0?'Heute':d===1?'Gestern':d+' Tage'
const setText=n=>n+(n===1?' Satz':' Sätze')
function metric(s){
 if(s.val===null)return count&&s.rows.length?'Ohne Sätze':'–'
 return count?setText(s.val):ago(s.val)
}
function describe(s){
 if(!s.all.length)return 'Kein passender Eintrag'
 if(!s.rows.length)return 'Außerhalb des Zeitraums'
 if(count)return ago(s.last)
 const total=s.all.filter(r=>!days||r.day<days).reduce((a,r)=>a+r.sets,0)
 return s.all.some(r=>r.sets>0)?setText(total)+' · '+(days?days+' Tage':'Gesamt'):'Ohne Satzangabe'
}
const sorted=items=>items.slice().sort((a,b)=>a.s.val===null?b.s.val===null?0:1:b.s.val===null?-1:count?a.s.val-b.s.val:b.s.val-a.s.val)
function save(next,keep=true){
 if(keep)historyStack.push(state)
 state=next;render();window.scrollTo(0,0)
}
function back(i=historyStack.length-1){
 if(i<0){home(state.tab,false);return}
 const s=historyStack[i];historyStack.length=i;save(s,false)
}
function home(tab,keep=true){
 const t=keep&&tab!=='type'?state?.type:''
 historyStack=t?[{tab:'type',ring:'type',keys:[],type:''}]:[]
 save({tab,ring:tab,keys:t?[t]:[],type:t},false)
}
function startType(t){
 const ring=typeStart[t][0]
 save({tab:['body','site'].includes(ring)?'body':'move',keys:[t],type:t,ring})
}
function current(s=state){return s.keys.at(-1)}
function anchor(keys,axis){return keys.findLast(k=>dim(k)===axis)}
function add(keys,k){
 if(k==='all')return keys
 return distinct([...keys,k])
}
function autoNext(k,keys){
 const axis=dim(k),has=a=>anchor(keys,a),mv=has('move')
 if(k==='local')return 'site'
 if(kids(k).length)return k
 if(axis==='arms'&&['pull','push'].includes(mv))return mv
 if(['push','pull'].includes(mv?.split('_')[0])&&axis==='move'&&!has('arms'))return 'arms'
 if(['hinge','squat','bridge','press'].includes(k)&&!has('legs'))return 'legs'
 if(k==='oneLeg'&&!has('help'))return 'help'
 if(['active','resist'].includes(k.split('_')[0])&&axis==='move'&&!has('spine')&&!has('site'))return 'spine'
 if(axis==='spine'&&(!has('move')||has('move')==='coreMove'))return 'coreMove'
 if(axis==='body'&&N[k].atlas){
  if(['biceps','triceps'].includes(k)&&(!has('type')||has('type')==='strength')&&!has('role'))return 'role'
  return N[k].atlas
 }
 if(also[k]?.length&&['accel','brake','change','jump','land','throw','catch','grip_2','lunge_0'].includes(k))return also[k][0]
 return ''
}
function go(k,base=state){
 if(dim(k)==='type'){
  if(!base.keys.length)return startType(k)
  const keys=[k,...base.keys.filter(id=>dim(id)!=='type')]
  return save({...base,keys,type:k,selected:'',ring:k==='stretch'?'method':k==='strength'?'work':typeStart[k][0]})
 }
 const keys=add(base.keys,k),next=autoNext(k,keys)
 if(base.selected===k&&!next)return back()
 const s={...base,keys,ring:next||base.ring,selected:next?'':k}
 if(!next&&base.selected&&historyStack.length)return save(s,false)
 save(s)
}
function compare(ring){
 if(ring===state.ring)return
 if(ring==='type'||ring==='moreType'){
  save({...state,ring,keys:state.keys.filter(id=>dim(id)!=='type'),type:'',selected:''});return
 }
 const a=dim(ring)
 let keys=state.keys.slice()
 if(['coreMove','spine'].includes(ring)&&keys.at(-1)==='regionCore')keys=keys.filter(k=>dim(k)!=='body')
 if(['pull','push','coreMove'].includes(ring))keys=keys.filter(k=>dim(k)!=='move'||k===ring)
 if(ring==='spine'&&keys.includes('coreMove')&&!keys.some(id=>id.startsWith('active')||id.startsWith('resist')))keys=keys.filter(k=>dim(k)!=='move')
 if(['push','pull','coreMove','active','resist','travel','speed','flight','grip_2','own'].includes(ring)&&!keys.includes(ring))keys.push(ring)
 if(roots[ring]||['moreMove'].includes(ring))keys=keys.filter(k=>dim(k)!==a)
 if(a==='anatomy')keys=keys.filter(k=>dim(k)!=='anatomy')
 if(ring==='move')keys=keys.filter(k=>dim(k)!=='site')
 if(ring==='body')keys=keys.filter(k=>dim(k)!=='anatomy')
 save({...state,ring,keys,selected:''})
}
function baseKeys(){
 const {keys,selected}=state
 return selected?keys.filter(k=>k!==selected):keys
}
function cells(){
 const base=baseKeys()
 return kids(state.ring).map(k=>{
  const s=stat(add(base,k))
  let hint=''
  if(k==='all')hint='Überblick'
  else if(['upper','lower','regionCore'].includes(k)){
   const tips=sorted(kids(k).map(child=>({k:child,s:stat([...base,child])})))
   if(tips[0].s.val!==null){hint=name(tips[0].k);return {k,s:tips[0].s,hint}}
  }
  return {k,s,hint}
 })
}
function choices(){
 const {ring,keys,type}=state,sel=current(),last=anchor(keys,'move'),b=anchor(keys,'body'),a=N[b]?.atlas
 const opt=[ring]
 if(b&&a){
  opt.push(a)
  if(type==='stretch')opt.push('method','side')
  if(!type||type==='strength')opt.push('role','joints')
  if(['back','lumbar','neck'].includes(b))opt.push('spine')
  if(!type)opt.push('type')
 }
 if(ring==='regionCore')opt.push('coreMove','spine')
 if(ring==='moreType')opt.push('type')
 if(ring==='type')opt.push('moreType')
 if(sel)opt.push(...(also[sel]||[]))
 if(last){
  if(last.startsWith('pull_')||last.startsWith('push_'))opt.push('arms','work')
  if(last==='pull'||last==='push')opt.push(last,'arms','work')
  if(last.startsWith('active')||last.startsWith('resist')||last==='coreMove')opt.push('spine','direction')
  if(last==='hinge')opt.push('legs','help')
  if(['squat','stair','lunge'].includes(last))opt.push('legs','stand')
 }
 if(type)opt.push(...typeStart[type])
 if(sel&&dim(sel)==='site')opt.push('when','side')
 if(sel&&dim(sel)==='anatomy')opt.push('side','muscleTask','contraction')
 return distinct(opt).filter(k=>kids(k).length&&(!keys.includes(k)||k===ring||['pull','push'].includes(k)))
}
function ringLabel(k){
 if(k===N[anchor(state.keys,'body')]?.atlas)return 'Anatomie'
 return ({push:'Richtung',pull:'Richtung',role:'Übungsart',regionCore:'Muskeln',coreMove:'Rumpfaufgabe',travel:'Fortbewegung',method:'Methode',work:'Kraftaufgabe',joints:'Gelenke',site:'Gelenke',move:'Bewegung',anatomy:'Anatomie'})[k]||name(k)
}


// Derselbe Ring bleibt auch bei leeren Vergleichen benutzbar.
const pt=(r,a)=>[180+r*Math.sin(a),180-r*Math.cos(a)]
const measure=document.createElement('canvas').getContext('2d')
function width(txt,size){measure.font='600 '+size+'px "Segoe UI",Roboto,Arial,sans-serif';return measure.measureText(txt).width}
function wrapTitle(title,max,fs,lines=3){
 for(let f=fs;f>=11;f-=0.5){
  const res=[];let current=''
  if(f>11&&title.split(' ').some(w=>width(w,f)>max))continue
  for(let w of title.split(' ')){
   if(current&&width(current+' '+w,f)>max){res.push(current);current=''}
   while(width(w,f)>max&&w.length>2){
    let idx=w.length-1
    while(idx>1&&width(w.slice(0,idx)+'-',f)>max)idx--
    res.push(w.slice(0,idx)+'-');w=w.slice(idx)
   }
   current=(current+' '+w).trim()
  }
  if(current)res.push(current)
  if(res.length<=lines)return {text:res,size:f}
 }
 return {text:[title.slice(0,Math.floor(max/7)-1)+'…'],size:12}
}
function svgText(x,y,t,size,color='#f7f6fc',w=600){
 return '<text x="'+x+'" y="'+y+'" font-size="'+size+'" fill="'+color+'" font-weight="'+w+'">'+esc(t)+'</text>'
}
const brief={
 m2043:'Gerade unten',m2045:'Gerade außen',m2048:'Schräg oben',m2096:'Leiste & Tragus',m2196:'Hinten · Ring & Stell',m2197:'Schildhorn & Ring',m2198:'Seitlich · Ring & Stell',m2311:'Interkostal außen',m2373:'Schräg innen',m2497:'ECRL',m2499:'ECRB',m2500:'Fingerstrecker',
 m2097:'Pyramidalis',m2119:'Kleines Horn',m2169:'Omohyoideus',m2191:'Tube & Rachen',m2199:'Schild & Stell',m2461:'Manschette',m2486:'FDS',m2487:'Oberarm & Elle',m2523:'Oberflächlich',m2527:'Schräger Kopf',m2533:'Dorsale Gruppe',reg11_4:'Kleiner Ballen',
 regionCore:'Core',quads:'Oberschenkel vorn',hams:'Oberschenkel hinten',oblique:'Seitl. Bauch',floor:'Beckenboden',m2655:'Wade',m2657:'Gastrocnemius',m2472:'Langer Kopf',m2473:'Äußerer Kopf',m2474:'Innerer Kopf',m2465:'Langer Kopf',m2466:'Kurzer Kopf',m2302:'Schlüsselbein',m2303:'Brustbein & Rippen',m2304:'Bauchanteil',m2456:'Rotatorenmanschette',m2597:'Oberflächlich',m2603:'Tiefe Gruppe',m2609:'Vorderseite',m2626:'Innenseite',m2637:'Rückseite',m2643:'Vorderseite',m2651:'Außenseite',m2654:'Rückseite',m2664:'Tiefe Gruppe'}
function wheel(entries){
 const {ring,selected}=state,n=entries.length,turn=2*Math.PI/n
 const ranked=sorted(entries.filter(e=>e.s.val!==null&&e.k!=='all'))
 const diff=ranked.length>1&&ranked[0].s.val!==ranked.at(-1).s.val
 let svg='<svg class="wheel appear" viewBox="0 0 360 360" role="group" aria-label="'+label(ring)+' · Kompass">'
 for(let i=0;i<80;i++){let a=i*Math.PI/40;svg+='<path d="M'+pt(i%4?175:172,a)+'L'+pt(178,a)+'" stroke="'+(i%4?'#49475e':'#9996ad')+'" stroke-width="1.4"/>'}
 entries.forEach(({k,s,hint},i)=>{
  const a=turn*i,b=a-turn/2+.014,c=a+turn/2-.014,chosen=selected===k
  const val=s.val,blank=val===null&&!hint,level=blank?0:!diff||k==='all'?1:val===ranked[0].s.val?2:val===ranked.at(-1).s.val?0:1
  const r=[153,158,163][level],arc=rad=>'M'+pt(rad,b)+'A'+rad+' '+rad+' 0 '+(n===1?1:0)+' 1 '+pt(rad,c)+'L'+pt(61,c)+'A61 61 0 '+(n===1?1:0)+' 0 '+pt(61,b)+'Z'
  const rim=(rad,col,w)=>'<path d="M'+pt(rad,b+.01)+'A'+rad+' '+rad+' 0 '+(n===1?1:0)+' 1 '+pt(rad,c-.01)+'" fill="none" stroke="'+col+'" stroke-width="'+w+'" pointer-events="none"/>'
  let [x,y]=pt(n===8&&(i===2||i===6)?107:110,a)
  if(n===3&&i!==0)[x,y]=pt(110,(i===1?133:227)*Math.PI/180)
  let sw=({8:[82,62,85,62,82,62,85,62],7:[85,64,78,65,65,78,64],6:[96,69,69,96,69,69],5:[104,80,75,75,80],4:[116,81,116,81],3:[126,88,88]})[n]?.[i]||153
  const title=brief[k]||N[k].short||name(k)
  const {text,size}=wrapTitle(title,sw,n>=6?14:n<=2?17:15,n>=6?3:4)
  const col=chosen?'#58586c':blank?'#2b2a3e':['#383750','#454361','#535270'][level]
  const sub=hint&&k!=='all'?hint+' · '+metric(s):hint||metric(s)
  const subLines=wrapTitle(sub,sw,n>=6?12:13,hint?2:1)
  const gap=size*1.1,gh=subLines.size*1.1
  const start=y-(text.length*gap+subLines.text.length*gh+3)/2
  svg+='<g class="segment" role="button" tabindex="0" aria-label="'+label(k)+' · '+esc(sub)+'" data-do="go:'+k+'"><title>'+label(k)+' · '+esc(sub)+'</title><path fill="'+col+'" d="'+arc(r)+'"/><path fill="transparent" d="'+arc(171)+'"/>'+
   (level===2?rim(r-1,'#b7cc76',1.8):'')+(chosen?rim(63,'#d7fd67',3):'')+
   text.map((l,j)=>svgText(x,start+size+j*gap,l,size,blank?'#d1d0df':'#fff')).join('')+
   subLines.text.map((l,j)=>svgText(x,start+text.length*gap+3+subLines.size+j*gh,l,subLines.size,level===2||chosen?'#e4fda4':'#c8c7dc',500)).join('')+'</g>'
 })
 let back=historyStack.length>0,lead=ranked[0],root=!back&&!current(),s=stat(state.keys)
 const heading=root&&lead&&diff?name(lead.k):name(current()||ring)
 const h=wrapTitle(heading,99,15,2)
 const display=root&&lead&&diff?lead.s:s
 const value=(root&&!diff)?'Überblick':metric(display)
 const hub=back?'back':'axes'
 svg+='<g class="hub" data-do="'+hub+'" role="button" tabindex="0" aria-label="'+(back?'Eine Ebene zurück':'Alle Vergleiche')+'"><circle cx="180" cy="180" r="58" stroke="#5d5974" fill="#222132"/>'
 svg+=h.text.map((t,i)=>svgText(180,(back?163:160)+(i-(h.text.length-1)/2)*15,t,h.size)).join('')
 if(!back&&display.val!==null&&diff){
  svg+=svgText(180,195,display.val,30,'#f1f3cf',650)+svgText(180,214,count?(display.val===1?'Satz':'Sätze'):(display.val===1?'Tag':'Tage'),13)
 }else{
  svg+=svgText(180,189,value,width(value,14)>95?12:14,'#e1e0f6',500)
  svg+='<rect x="141" y="199" rx="12" width="78" height="24" fill="#44425b"/>'+svgText(180,215,back?'← Zurück':'Alle Filter',12,'#e5f8ac')
 }
 return svg+'</g></svg>'
}


function historyLine(s){
 if(!s.rows.length)return ''
 const n=period()||Math.max(...records.map(r=>r.day))+1
 const buckets=Array.from({length:Math.min(n,42)},()=>[])
 for(const r of s.rows)buckets[Math.floor((n-r.day-1)*buckets.length/n)].push(r)
 return '<div class="chron"><div class="tiny"><span>'+distinct(s.rows.map(r=>r.day)).length+' Trainingstage</span><span>'+n+' Tage</span></div><div class="bars">'+buckets.map(b=>'<i class="'+(b.length?'yes':'')+'" style="height:'+(b.length?Math.min(17,7+b.reduce((a,r)=>a+r.sets,0))+'px':'3px')+'"></i>').join('')+'</div><div class="tiny"><span>'+describe(s)+'</span><span>Heute</span></div></div>'
}
function pivot(k){
 return '<button aria-pressed="'+(state.ring===k)+'" data-do="compare:'+k+'">'+esc(ringLabel(k))+'</button>'
}
function context(){
 const {keys,type}=state
 let h=type?act('clear',label(type)+icon('close'),'chip'):''
 const shown=keys.filter(k=>k!==type)
 if(shown.length>3)h+=act('path','…','chip')
 for(const k of shown.slice(-3)){
  if(h&&k!==shown[0])h+='<span class="divider">›</span>'
  const index=historyStack.findIndex(s=>current(s)===k)
  h+=index>=0&&k!==current()?act('trail:'+index,label(k)):act('detail:'+k,'<b>'+label(k)+'</b>')
 }
 return h?'<div class="context">'+h+'</div>':''
}
function selectBox(){
 return '<select aria-label="Zeitraum" id="span">'+[7,14,28,30,60,90,0].map(n=>'<option value="'+n+'" '+(n===period()?'selected':'')+'>'+(n?n+' Tage':'Gesamt')+'</option>').join('')+'</select>'
}
const titleRow=(text,action='',link='')=>'<div class="quickHead"><h2>'+esc(text)+'</h2>'+(action?act(action,esc(link)+icon(),'link'):'')+'</div>'
function displayRow(e,action='go:'){
 return row(action+e.k,label(e.k),e.hint?esc(e.hint):describe(e.s),metric(e.s))
}
const shortcuts=['pull_0 oneArm','pull_0 twoArms','pull_1 twoArms','pull_2 oneArm','pull_2 twoArms','push_0 oneArm','push_0 twoArms','push_1 twoArms','push_2 oneArm','push_2 twoArms','hinge oneLeg','hinge twoLegs','squat','lunge','stair','active_1','active_3','resist_1','resist_2','resist_3']
function quick(){
 const {ring,type,keys}=state
 const list=(ring==='move'||ring==='push'||ring==='pull')?shortcuts.map(x=>x.split(' ')):
 ring==='body'||ring==='all'?['upper','lower','regionCore'].flatMap(zone=>kids(zone).map(k=>[k])):kids(ring).map(k=>[k])
 const base=baseKeys()
 return sorted(list.map(ids=>{
  const k=ids[0],parts=distinct([...base,...ids]),s=stat(parts)
  const p=up(k).find(id=>['push','pull','resist','active'].includes(id))
  const title=[...(p&&!base.includes(p)?[p]:[]),...ids].map(name).join(' › ')
  return {title,s,parts,k,group:p||k}
 }).filter(t=>t.s.all.length))
}
function shortcutsHtml(arr,limit=false){
 const groups=new Set()
 return arr.filter(t=>{if(limit&&['move','body','all'].includes(state.ring)&&groups.has(t.group))return false;groups.add(t.group);return true}).slice(0,limit?3:Infinity).map(t=>row('list:'+t.parts.join(','),esc(t.title),describe(t.s),metric(t.s))).join('')
}
function detailsBtn(k){
 const node=N[k]
 return node&&(node.info||node.position||node.link||node.related?.length||node.profiles)?act('detail:'+k,label(k)+icon('info')):'<b class="wrap">'+label(k)+'</b>'
}
function render(){
 const {ring,keys,selected,tab,type}=state,k=current(),orig=keys.length===0&&rootTabs.includes(ring)
 const list=cells(),s=stat(keys)
 const nav=rootTabs.map(id=>'<button data-do="tab:'+id+'" aria-pressed="'+(id===tab)+'">'+label(id)+'</button>').join('')
 const toggle=(id,n,active)=>'<button data-do="'+id+'" aria-pressed="'+active+'">'+n+'</button>'
 let h='<header><div style="flex:1"><h1>Kompass</h1><p class="tiny">'+(count?'Erfasste Sätze':'42 Demotrainings')+'</p></div>'+selectBox()+'<button aria-label="Katalog durchsuchen" class="info" data-do="search">'+icon('search')+'</button><button class="info" aria-label="Hinweise" data-do="info">'+icon('info')+'</button></header><nav class="nav">'+nav+'</nav>'+context()
 h+='<div class="tabs">'+toggle('age','Zuletzt',!count)+toggle('count','Häufigkeit',count)+'</div>'
 const opts=choices()
 if(!orig){
  let short=opts.slice(0,3)
  if(short.reduce((n,id)=>n+ringLabel(id).length,0)>24)short=short.slice(0,2)
  h+='<div class="pivot">'+short.map(pivot).join('')+act('axes',icon('swap')+' Filter','more')+'</div>'
 }
 h+=wheel(list)
 const hasCTA=keys.length&&ring!=='all'
 if(!hasCTA){
  h+='<div class="dash">'+(['body','all'].includes(ring)?'Je Bereich · '+(count?'wenigste Sätze':'längste Pause'):count?'Weiter außen · weniger Sätze':'Weiter außen · länger her')+'</div>'
 }else{
  h+='<div class="strap"><span>'+detailsBtn(k)+'</span><span>'+metric(s)+'</span></div>'
  h+=act('list:'+keys.join(','),'Übungen anzeigen '+icon('arrow'),'cta')
 }
 if(['type','move','body'].includes(ring)){
  const more={type:'moreType',move:'moreMove',body:'anatomy'}[ring]
  h+='<div class="line">'+act('compare:'+more,label(more)+icon(),'link')+(orig?act('axes',icon('swap')+' Alle Filter','link'):'')+'</div>'
 }
 if(!orig&&!keys.length)h+='<p class="dash">Wähle ein Segment für die nächste Ansicht.</p>'
 if(['regionCore','coreMove'].includes(ring))h+=act('compare:spine','HWS · BWS · LWS '+icon(),'link')
 const related=distinct([...(N[k]?.related||[]),...(N[ring]?.related||[]),...(N[k]?.link?[N[k].link]:[])])
 if(k&&N[k].shortcut)h+=act('course:'+k,'Passende Bewegungen '+icon(),'outline')
 if(related.length)h+='<div class="chooser">'+related.map(id=>act('jump:'+id,label(id)+icon())).join('')+'</div>'
 if(!s.all.length&&hasCTA)h+='<p class="notes">Keine passende Angabe in den Demodaten. Allgemeinere Einträge bleiben in der übergeordneten Ansicht erhalten.</p>'
 const ranked=sorted(list.filter(e=>e.k!=='all'))
 const qs=quick()
 if(qs.length&&!selected)h+=titleRow('Direkt zu Übungen',qs.length>3?'quick':'','Alle')+shortcutsHtml(qs,true)
 
 if(!orig||!qs.length){
  const hasHidden=list.some(e=>!e.s.all.length||e.k==='all')||qs.length!==list.length||qs.length>3||selected||['push','pull'].includes(ring)
  if(hasHidden)
  h+=titleRow('Im Vergleich')+ranked.map(e=>displayRow(e)).join('')
  if(keys.length&&!selected&&s.all.length&&!['all','body'].includes(ring)){
   const rest=s.all.filter(r=>!kids(ring).some(id=>tagged(r,id)))
   if(rest.length)h+=act('open','Ohne genauere Zuordnung · '+rest.length+' '+icon(),'link')
  }
 }
 if(['body','all'].includes(ring))h+='<p class="notes">Der Wert gilt jeweils für die genannte Gruppe. Ein Strich bedeutet, dass eine Zuordnung fehlt.</p>'
 h+=historyLine(s)
 if(N[k]?.code?.startsWith('TA2')&&N[k].profiles?.length)h+=act('detail:'+k,'Funktion und Anatomie '+icon(),'outline')
 if(k&&N[k].position)h+=act('detail:'+k,'Richtungen und Gelenkstellung '+icon(),'outline')
 h+='<div class="line">'+act('compare:course','Kraftkurs '+icon(),'link')+act('reset','Zur Übersicht','link')+'</div>'
 h+='<p class="foot">Klickvorschau · 42 Demotrainings · 29.12.2026</p>'
 main.innerHTML=h
}


function openDialog(title,html){
 dlg.innerHTML='<header><h2 id="modalTitle">'+esc(title)+'</h2><button class="info" aria-label="Schließen" data-do="close">'+icon('close')+'</button></header>'+html
 if(!dlg.open)dlg.showModal()
 dlg.scrollTop=0
}
function exerciseList(keys,missing=false){
 const s=stat(keys)
 const rows=missing?s.all.filter(r=>!kids(state.ring).some(id=>tagged(r,id))):s.all
 const items=distinct(rows.map(r=>r.name))
 const desc=keys.map(label).join(' › ')
 openDialog(missing?'Ohne Zuordnung':'Passende Übungen','<p>'+desc+'</p>'+(items.length?
  items.map(n=>{
   const all=rows.filter(r=>r.name===n),active=all.filter(r=>!period()||r.day<period())
   const sets=active.reduce((a,r)=>a+r.sets,0)
   return '<details><summary><b>'+esc(n)+'</b><br><span class="thin">'+(active.length?(sets?setText(sets):'Ohne Satzangabe')+' · '+ago(Math.min(...active.map(r=>r.day))):'Außerhalb des Zeitraums')+'</span></summary>'+all.map(r=>'<p class="thin">'+ago(r.day)+' · '+(r.sets?setText(r.sets):'Ohne Satzangabe')+'<br>'+r.tag.map(label).join(' · ')+'</p>').join('')+'</details>'
  }).join(''):'<p>Keine passende Übung in den 42 Demotrainings. Du kannst im Kompass eine Ebene zurückgehen oder eine andere Gruppe wählen.</p>')+
  '<p class="soft">Übungen aus dem gesamten Demoverlauf. Die Kennzahlen gelten für den gewählten Zeitraum. Die Beispielprofile veranschaulichen die Filter.</p>')
}
function detail(k){
 const n=N[k]
 const paragraphs=v=>v.split('\n').map(l=>'<p class="wrap">'+esc(l)+'</p>').join('')
 let h=paragraphs(n.info)
 if(n.position)h+='<h3>Gelenkstellung</h3>'+paragraphs(n.position)
 if(n.profiles?.length)h+='<h3>Mögliche Funktionen</h3><p class="soft">Angaben zum jeweiligen Profil. Eine mögliche Funktion ist kein Nachweis für die Ausführung.</p>'+n.profiles.map(id=>'<details><summary>'+id+' · '+esc(profile[id][0].split('\n')[0])+'</summary>'+paragraphs(profile[id][0].split('\n').slice(1).join('\n'))+'</details>').join('')
 if(!n.info)h+='<p>'+[...paths[k]||[],k].map(label).join(' › ')+'</p>'
 if(n.related?.length)h+='<h3>Verwandte Zugänge</h3>'+n.related.map(id=>row('jump:'+id,label(id))).join('')
 if(n.link)h+=act('jump:'+n.link,'Bewegung · '+label(n.link),'outline')
 if(n.atlas)h+=row('jump:'+n.atlas,'Zum Muskelverzeichnis',label(n.atlas))
 if(n.position)h+=act('compare:when','Zeitpunkt vergleichen','outline')
 openDialog(name(k),h)
}
const norm=v=>v.toLowerCase().replaceAll('ß','ss').normalize('NFD').replace(/[\u0300-\u036f]/g,'').trim()
const aliases={oneArm:'unilateral einseitig',twoArms:'bilateral beidseitig',oneLeg:'unilateral',twoLegs:'bilateral',hws:'Halswirbelsäule',bws:'Brustwirbelsäule',lws:'Lendenwirbelsäule',resist_1:'antiextension',resist_0:'antiflexion',resist_2:'antilateralflexion',active_1:'strecken extension',active_0:'beugen flexion',active_3:'drehen',push:'druck',pull:'zug',legs:'beine',m2655:'wade wadenmuskulatur',local:'gelenkbewegung',H23:'iliocapsularis'}
const searchable=Object.entries(N).map(([k,n])=>{
 const path=paths[k]||[]
 const own=norm(n.name+' '+(aliases[k]||'')+' '+(n.code||''))
 const text=norm(own+' '+path.map(name).join(' ')+' '+n.info+' '+(n.position||'')+' '+(n.profiles||[]).map(id=>id+' '+profile[id][0]).join(' '))
 return {k,own,text,path}
})
function searchResults(q){
 const words=norm(q).split(/\s+/)
 if(!norm(q))return '<p>Direkt zum Begriff springen. Eine aktive Trainingsart bleibt erhalten.</p><div class="chooser">'+['pull','calves','m2660','bws','m2456','L09','work','over','course'].map(k=>act('jump:'+k,label(k))).join('')+'</div>'+act('axes','Alle Kategorien öffnen','outline')
 const result=searchable.filter(x=>words.every(w=>x.text.includes(w))).sort((a,b)=>{
  const score=x=>norm(name(x.k))===norm(q)?0:x.own.includes(norm(q))?1:words.some(w=>x.own.includes(w))?2:3
  return score(a)-score(b)
 })
 const ex=distinct(records.filter(r=>words.every(w=>norm(r.name).includes(w))).map(r=>r.name))
 return ex.map(n=>row('ex:'+records.findIndex(r=>r.name===n),esc(n),'Übung im Demoverlauf')).join('')+
  result.map(x=>row('jump:'+x.k,label(x.k),[...x.path.slice(-3).map(label),esc(N[x.k].code)].filter(Boolean).join(' › '))).join('')+
  (result.length||ex.length?'':'<p>Kein Treffer im Katalog.</p>')
}
function search(){
 openDialog('Kompass durchsuchen','<input class="search" aria-label="Suchen" type="search" placeholder="z. B. Ziehen, Soleus, BWS oder A05"><section id="hits">'+searchResults('')+'</section>')
 const input=dlg.querySelector('input')
 input.focus();input.oninput=()=>{dlg.querySelector('#hits').innerHTML=searchResults(input.value);dlg.scrollTop=0}
}
function panels(){
 const groups=choices()
 let body='<p>Ein Merkmal wählen und im Ring vergleichen. Der aktuelle Pfad bleibt bei zusätzlichen Merkmalen erhalten.</p>'
 if(state.keys.length)body+='<div class="chooser">'+state.keys.map(k=>act('remove:'+k,label(k)+' ×','active')).join('')+'</div>'
 body+='<h3>Hier passend</h3><div class="chooser">'+groups.map(k=>act('compare:'+k,esc(ringLabel(k)),k===state.ring?'active':'')).join('')+'</div>'
 for(const [section,items] of Object.entries(categories))body+='<h3>'+section+'</h3><div class="chooser">'+items.map(k=>act('compare:'+k,label(k))).join('')+'</div>'
 openDialog('Alle Filter',body)
}
function jump(k){
 if(typeStart[k])return startType(k)
 const path=paths[k]||[],a=dim(k),tab=['body','region','anatomy','spine','site'].includes(a)?'body':a==='type'?'type':'move'
 const t=tab==='type'?'':state.type
 const last=path.at(-1),keys=[...(t?[t]:[]),...path.filter(id=>!roots[id]&&!['moreType','moreMove','all'].includes(id))]
 const base={type:t,keys,tab,ring:last||k}
 if(!last||roots[k]||['moreMove','moreType'].includes(k))return save({...base,ring:k})
 go(k,base)
}
function remove(k){
 if(state.type===k){
  const next={...state,type:'',keys:state.keys.filter(x=>x!==k)}
  historyStack=historyStack.filter(s=>s.type===k).map(s=>({...s,type:'',keys:s.keys.filter(x=>x!==k)}))
  if(!next.keys.length&&!top.includes(next.ring))return home(next.tab,false)
  save(next,false)
 }else{
  const keys=state.keys.filter(x=>x!==k&&!paths[x]?.includes(k))
  const ring=dim(k)
  save({...state,keys:keys.filter(id=>dim(id)!==ring),ring,selected:''})
 }
}
function select(action){
 const [op,k]=action.split(':')
 if(op==='close'){dlg.close();return}
 if(op==='axes')return panels()
 if(op==='detail')return detail(k)
 if(op==='search')return search()
 if(op==='quick')return openDialog('Direkt zu Übungen',shortcutsHtml(quick()))
 if(op==='list')return exerciseList(k?k.split(','):[])
 if(op==='open')return exerciseList(state.keys,true)
 if(op==='ex'){
  const r=records[Number(k)]
  openDialog(r.name,'<p>Beispielprofil</p><div class="chooser">'+r.tag.map(id=>act('jump:'+id,label(id))).join('')+'</div><p>Tippe auf einen Begriff, um ihn im Kompass zu öffnen.</p>');return
 }
 if(op==='path')return openDialog('Dein Weg',historyStack.map((s,i)=>row('trail:'+i,label(current(s)||s.ring),'Vergleich · '+label(s.ring))).join(''))
 if(op==='info')return openDialog('So liest du den Kompass','<p>Tippe auf einen Bereich für die nächste Aufteilung. Die Mitte führt zurück. Über „Filter“ kannst du die Reihenfolge wechseln.</p><h3>Zuletzt und Häufigkeit</h3><p>Der hellere Rand zeigt den längsten bekannten Abstand oder die wenigsten erfassten Sätze. Ein Strich bedeutet keine Zuordnung im Zeitraum. Ohne Satzangabe bleibt die Durchführung sichtbar. Gleiche Werte erhalten denselben Rang.</p><p>Bei den Körperbereichen zeigt jedes Feld den Wert der dort genannten Muskelgruppe. Große und kleine Gruppen können dieselben Sätze enthalten.</p><h3>Umfang</h3><p>12 Trainingsarten, 22 Bewegungen, 20 Kursgruppen, 21 Regionen, 408 ausgewählte anatomische Referenzen und 98 Gelenk- und Abschnittsbezüge. Über die Suche sind auch die 238 Funktionsprofile erreichbar.</p><p>Stand 29.12.2026 · 42 synthetische Trainingstage und beispielhafte Zuordnungen. Fehlende Details bleiben offen. Die Vorschau speichert nichts und gibt keine Trainingsvorgaben.</p>'+act('axes','Alle Filter','outline'))
 if(dlg.open)dlg.close()
 if(op==='course'){
  const tags=N[k].shortcut
  const base=(paths[tags[0]]||[]).filter(id=>!roots[id]&&id!=='moreMove')
  const keys=[...(state.type?[state.type]:[]),...base,...tags]
  const last=keys.at(-1),ring=paths[last].at(-1)
  return save({...state,tab:'move',keys,ring,selected:last})
 }
 if(op==='tab')return home(k)
 if(op==='reset')return home(state.tab,false)
 if(op==='go')return go(k,{...state,keys:baseKeys()})
 if(op==='jump')return jump(k)
 if(op==='compare')return compare(k)
 if(op==='clear')return remove(state.type)
 if(op==='remove')return remove(k)
 if(op==='back')return back()
 if(op==='trail')return back(Number(k))
 if(op==='count'||op==='age'){count=op==='count';render()}
}
document.addEventListener('change',e=>{
 if(e.target.id==='span'){if(count)days=Number(e.target.value);else recent=Number(e.target.value);render()}
})
document.addEventListener('click',e=>{const b=e.target.closest('[data-do]');if(b)select(b.dataset.do);else if(e.target===dlg){const r=dlg.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)dlg.close()}})
document.addEventListener('keydown',e=>{if(e.target.matches('[role=button]')&&[' ','Enter'].includes(e.key)){e.preventDefault();select(e.target.dataset.do)}})
home('move',false)
