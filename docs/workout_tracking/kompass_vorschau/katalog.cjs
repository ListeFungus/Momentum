const fs=require('fs'),path=require('path')
const root=process.argv[2]||path.resolve(__dirname,'..');
const read=n=>fs.readFileSync(path.join(root,n+'.md'),'utf8').replace(/\r/g,'')
const clear=t=>t.replace(/\[([^\]]+)\]\([^)]*\)/g,'$1').replace(/[*_`]/g,'').trim()
function rows(n){let out=[],h='',h2='',h3='',i=0
for(let l of read(n).split('\n')){i++;if(l.startsWith('## ')){h2=h=l.slice(3);h3=''}if(l.startsWith('### '))h=h3=l.slice(4)
if(l.startsWith('| ')){let a=l.slice(1,-1).split('|').map(clear);out.push({a,h,h2,h3,i,n})}}return out}
const ids=s=>[...s.matchAll(/\b(2\d{3})(?:[–-](2\d{3}))?\b/g)].flatMap(([,a,b])=>Array.from({length:(b||a)-a+1},(_,i)=>+a+i))
const refs=rows('muskeln_pruefung').filter(x=>x.i>=34&&x.i<=37).flatMap(x=>ids(x.a[1]))
const ta=['kopf_hals','rumpf','schulter_arm_hand','huefte_bein_fuss'].flatMap(n=>rows('muskeln_'+n)).map(x=>({...x,ids:ids(x.a.at(-1))})).filter(x=>x.ids.length)
const gi=['kopf_rumpf','arm_hand','bein_fuss','zusatz'].flatMap(n=>rows('gelenke_'+n)).filter(x=>/^[ARLF]\d\d/.test(x.a[0]))
const reg=rows('koerperregionen').filter(x=>x.h2.startsWith('2.')&&x.a[0]!=='Region'&&x.a[0]!=='Schnellauswahl'&&!x.a[0].startsWith('Rumpf '))

const functions=fs.readdirSync(root).filter(n=>n.endsWith('.md')).flatMap(n=>rows(n.slice(0,-3))).filter(x=>/^(H|KN|WA|US|FU|HW|RS|BA|AT|BB|SG|SH|OA|UA|HA|KO|KI|ST|EX)\d\d$/.test(x.a[0])&&x.a.length>=4)
const positions=rows('gelenkpositionen_katalog').filter(x=>/^[ARLF]\d\d/.test(x.a[0]))


// Taxonomie und Navigationswege sind getrennt. Nur Demo-Tags zählen als Beleg.
const assert=require('node:assert/strict')
const N={},roots={},edges={},also={},profile={},joint={},catalog=rows('klassifikationskatalog')
const list=s=>Array.isArray(s)?s:s.split('|')
function put(id,name,axis,info='',short=''){assert(!N[id],id);N[id]={name,axis,info,short};return id}
function route(id,name,axis,children=[]){put(id,name,axis);edges[id]=list(children);return id}
function axis(id,name,choices){
 roots[id]=name
 return route(id,name,id,list(choices).map((w,i)=>{const [key,label]=w.split(':');return label?put(key,label,id):put(id+'_'+i,w,id)}))
}
function split(id,choices,dim=N[id].axis){
 edges[id]=list(choices).map((w,i)=>{const [key,label]=w.split(':');return label?put(key,label,dim):put(id+'_'+i,w,dim)})
}
function connect(id,...links){also[id]=links}
const typeIDs='strength endurance stretch mobility sprint jumps agility stability balance technique sports other'.split(' ')
const typeNames=list('Kraft|Ausdauer|Dehnen|Mobility|Sprint|Sprung & Landung|Agilität|Stabilität|Gleichgewicht|Koordination|Sport & Alltag|Eigene Art')
const moves='push pull squat hinge lunge stair bridge carry grip active resist travel accel brake change jump land throw catch local press own'.split(' ')
const movNames=list('Drücken|Ziehen|Kniebeuge|Heben|Ausfallschritt|Stufe|Hüftstoß|Transport|Greifen & Stützen|Bewegen|Stabilisieren|Fortbewegen|Beschleunigen|Abbremsen|Richtung wechseln|Abspringen|Landen|Abgeben|Abfangen|Gelenkaktion|Beinpresse|Eigene Bewegung')
for(const {a:[code,title,...desc]} of catalog){
 if(!/^[TB]\d\d$/.test(code))continue
 const t=code[0]==='T',i=Number(code.slice(1))-1,id=(t?typeIDs:moves)[i]
 put(id,(t?typeNames:movNames)[i],t?'type':'move',code+' · '+title+'\n'+desc[0]+'\nAbgrenzung · '+desc.slice(1).join(' · '))
 N[id].code=code
}
roots.type='Trainingsart'
route('type','Trainingsart','type','strength|mobility|endurance|stretch|stability')
route('moreType','Weitere Trainingsarten','type','sprint|jumps|agility|balance|technique|sports|other')
roots.move='Bewegung'
route('move','Bewegung','move','pull|hinge|push|coreMove|bend')
route('bend','Beugen','move','squat|lunge|stair')
route('coreMove','Core','move','active|resist')
route('moreMove','Weitere Bewegungen','move','legwork|carry|grip|travel|speed|flight|ball|local|own')
route('legwork','Weitere Beinübungen','move','bridge|press')
route('speed','Tempo & Richtung','move','accel|brake|change')
route('flight','Sprung & Landung','move','jump|land')
route('ball','Abgeben & Fangen','move','throw|catch')
for(const id of ['push','pull'])split(id,'Vertikal|Schräg|Horizontal')
split('active','Beugung|Streckung|Seitneigung|Rotation')
split('resist','Gegen Beugung|Gegen Streckung|Gegen Seitneigung|Antirotation')
split('lunge','Ausfallschritt mit Schritt|Split Squat')
split('stair','Aufsteigen|Absteigen|Beides')
split('bridge','Beckenheben|Hip Thrust')
split('carry','Last tragen|Objekt schieben|Objekt ziehen')
split('grip','Greifen|Hängen|Stützen')
split('travel','Gehen|Laufen|Krabbeln|Klettern|Schwimmen|Rollen|Radfahren|Gleiten|Eigene Form')
split('throw','Werfen|Schlagen|Stoßen|Treten')
split('catch','Fangen|Annehmen|Abfangen')
split('own','Eigene Technik|Übergang|Bewegungsfolge')
axis('hingeForm','Hebemuster','Hüftknick bestätigt|Heben ohne Präzisierung')
axis('stanceWidth','Standbreite','Eng|Mittel|Weit')
axis('footDir','Fußstellung','Gerade|Nach innen|Nach außen')
axis('strap','Griffhilfe','Ohne Hilfe|Zughilfe|Andere Hilfe')
axis('loadType','Lastangabe','Körpergewicht|Zusatzlast|Gesamtlast|Je Gerät|Je Hand|Gegengewicht|Band|Maschinenstufe')
axis('paceType','Tempo','Phasendauer|Wiederholungstempo|Maximale Absicht|Gemessene Geschwindigkeit')
axis('reference','Messbezug','Stellung|Genutzter Weg|Getestete Beweglichkeit')
axis('partTime','Abschnitt','Gesamt|Aktiv|Arbeit|Pause|Anlauf|Messbereich|Auslauf')
axis('origin','Herkunft','Manuell|Profil|Import|Sensor|Abgeleitet|Vorschlag')
axis('arms','Arme','oneArm:Einarmig|twoArms:Beidarmig')
axis('legs','Beine','oneLeg:Einbeinig|twoLegs:Beidbeinig')
axis('help','Unterstützung','Frei|Abgestützt|Aufgehängt|Fixiert')
axis('side','Seite','Links|Rechts|Beide')
axis('order','Zusammenspiel','Gleichzeitig|Nacheinander|Abwechselnd|Andere Seite hält|Andere Seite stützt')
axis('role','Übungsart','iso:Isolation|compound:Verbund')
axis('joints','Gelenkzahl','single:Eingelenkig|multi:Mehrgelenkig|hold:Nur gehalten')
axis('work','Kraftaufgabe','dyn:Dynamisch|static:Isometrisch|mixed:Gemischt')
split('static','yield:Position halten|over:Fester Widerstand')
N.yield.info='Holding / Yielding · Position gegen eine Last halten.'
N.over.info='Overcoming · Kraft gegen einen festen Widerstand ausüben.'
split('over','Drücken|Ziehen')
axis('contraction','Muskelarbeit','Konzentrisch|Exzentrisch|Isometrisch')
axis('purpose','Aufgabe','Hauptaufgabe|Begleitaufgabe')
axis('target','Fokus','Gezieltes Training|Mitbeteiligt')
axis('muscleTask','Muskelbeitrag','Antreiben|Bremsen|Halten|Stabilisieren|Weitere Hilfe')
axis('method','Dehnmethode','Statisch|Dynamisch|PNF|Andere Methode')
axis('pushDir','Druckrichtung','Über Kopf|Nach unten abstützen')
axis('pullDir','Zugrichtung','Von oben|Von unten')
axis('stepDir','Schrittrichtung','Vorwärts|Rückwärts|Seitwärts|Diagonal')
axis('traj','Richtung','Vorwärts|Rückwärts|Seitwärts|Aufwärts|Abwärts|Diagonal|Drehung')
axis('pace','Laufabschnitt','Start|Beschleunigung|Fliegend|Bremsen')
axis('signal','Entscheidung','Vorab festgelegt|Auf Reiz|Gemischt')
axis('timing','Reizzeitpunkt','Vor dem Start|Beim Start|In Bewegung')
axis('react','Kopplung','Reaktiver Wiederabsprung|Mit Pause|Andere Kopplung')
axis('intent','Methode','Exzentrisch betont|Plyometrisch|Bewegungskontrolle|Schnellkraft')
axis('goal','Ziel','Kraftziele|Tempo & Wechsel|Kontrolle|Weitere Ziele')
split('goal_0','Maximalkraft|Schnellkraft|Reaktivkraft|Kraftausdauer|Hypertrophie')
// Existing goal IDs are stable in historical profiles.
put('expower','Explosivkraft','goal','Ausdrücklich erfasster Schwerpunkt. Mehrere Kraftziele können zusammen vorkommen.')
edges.goal_0.splice(2,0,'expower')
axis('endMethod','Ausdauerformen','steady:Dauermethode|interval:Intervalle|fartlek:Fahrtspiel')
split('interval','shortInt:Kurzintervalle|longInt:Langintervalle')
split('goal_1','Beschleunigung|Höchsttempo|Bremsfähigkeit|Richtungswechsel')
split('goal_2','Wahrnehmung & Entscheidung|Gleichgewicht|Koordination|Bewegungskontrolle|Technik')
split('goal_3','Allgemeine Ausdauer|Beweglichkeit|Eigener Zweck')
axis('posture','Körperposition','Stehend|Sitzend|Kniend|Liegend|Hängend|Im Stütz')
split('posture_2','Halbknie|Beide Knie')
split('posture_3','Rückenlage|Bauchlage|Seitenlage')
axis('contact','Kontakt','Hand|Fuß|Knie|Brust|Rücken|Externe Auflage')
axis('support','Kontaktart','Kontakt|Tragende Stütze|Anschlag')
axis('stand','Stand','Ein Fuß|Beide Füße')
split('stand_1','Nebeneinander|Versetzt')
split('stand_1_1','Rechts vorn|Links vorn')
axis('distribution','Lastverteilung','Gleichmäßig|Einseitiger Schwerpunkt|Vorderes Bein|Hinteres Bein|Fußspitze hilft')
axis('rom','Bewegungsweg','Voller Weg|Teilweg|Position halten')
split('rom_1','Oberer Teil|Unterer Teil|Anderer Teil')
axis('phase','Phase','Hinbewegung|Halten|Rückbewegung')
axis('equipment','Widerstand','Eigengewicht|Freie Last|Kabel|Band|Maschine|Partner|Feste Vorrichtung')
split('equipment_1','Langhantel|Kurzhantel|Kettlebell|Andere Last')
axis('loads','Lastführung','Gemeinsame Last|Unabhängige Lasten|Geführt')
axis('loadSite','Lage der Last','Vorn|Hinten|Seitlich|Über Kopf')
axis('hand','Handaufgabe','Greifen|Hängen|Sichern|Aufstützen')
axis('gripPos','Griffhaltung','Obergriff|Untergriff|Neutral|Wechselgriff')
axis('width','Griffweite','Eng|Mittel|Weit')
axis('agency','Eigenaktivität','Aktiv|Unterstützt|Passiv')
axis('spine','Wirbelsäule','hws:HWS|bws:BWS|lws:LWS')
axis('when','Gelenkstellung','Anfang|Ende|Im Verlauf|Ganzer Abschnitt')
axis('direction','Drehseite','Nach links|Nach rechts')
axis('relation','Seitenbezug','Gleichseitig|Gegengleich')
axis('footwork','Bodenkontakt','Absprung|Landung|Wiederabsprung')
const order=rows('bewegungshierarchie').filter(x=>/^\d\d$/.test(x.a[0]))
const course=rows('bewegungsmuster_kraftkurs').filter(x=>x.a.length===4&&x.a[0]!=='Gruppe im Kurs').slice(0,20)
axis('course','Kraftkurs','Heben|Beugen|Ziehen|Drücken|Core')
for(const [i,[start,end]] of [[1,3],[4,6],[7,10],[11,14],[15,20]].entries()){
 const key='course_'+i;edges[key]=[]
 for(let j=start;j<=end;j++){
  const [num,text,ref]=order[j-1].a
  const p=course[j-1].a
  const id='kurs'+num
  edges[key].push(put(id,text,'course','Kursgruppe '+num+' · '+ref+'\n'+p[1]+'\n'+p[3],text.split(' ').slice(1).join(' ')))
  N[id].link=moves[Number(ref.slice(1,3))-1]
  N[id].shortcut=['hinge twoLegs','hinge oneLeg help_0','hinge oneLeg help_1','squat twoLegs','stair oneLeg help_0','lunge oneLeg stepDir_1','pull_2 twoArms','pull_2 oneArm','pull_0 twoArms','pull_0 oneArm','push_2 twoArms','push_2 oneArm','push_0 twoArms','push_0 oneArm','active_0','resist_1','resist_2','active_3','resist_3','grip_2 relation_1'][j-1].split(' ')
 }
}


// Anatomie. Die Referenzmenge kommt aus dem unabhängigen Prüfkapitel.
const parts={
2055:'Stirnbauch|Hinterhauptbauch',2062:'Querteil|Nasenflügelteil',2066:'Lidteil|Wimpernbündel|Tiefer Lidteil|Augenhöhlenteil',2073:'Randteil|Lippenteil',2105:'Oberflächlicher Teil|Tiefer Teil',2109:'Oberer Kopf|Unterer Kopf',2113:'Tiefer Kopf|Oberflächlicher Kopf',2132:'Vorderes Bündel|Hinteres Bündel',2156:'Brustbeinkopf|Schlüsselbeinkopf',2160:'Vorderer Bauch|Hinterer Bauch',2169:'Oberer Bauch|Unterer Bauch',2179:'Flügelfortsatzteil|Wangenteil|Unterkieferteil|Zungenteil',2184:'Kleines Zungenbeinhorn|Großes Zungenbeinhorn',2187:'Schildknorpelteil|Ringknorpelteil',2193:'Gerader Teil|Schräger Teil',2199:'Äußerer Teil|Kehldeckelteil',2203:'Kehldeckelanteil'}
const individual={
2227:'Oberer Trapezius|Mittlerer Trapezius|Unterer Trapezius',2232:'Großer Rautenmuskel|Kleiner Rautenmuskel',2235:'Unterer hinterer Sägemuskel|Oberer hinterer Sägemuskel',2249:'Großer hinterer gerader Kopfmuskel|Kleiner hinterer gerader Kopfmuskel',2251:'Oberer schräger Kopfmuskel|Unterer schräger Kopfmuskel',2271:'Spinotransversales System|Riemenmuskeln',2273:'Splenius capitis|Splenius colli',2258:'Iliocostalis lumborum|Iliocostalis thoracis|Iliocostalis colli',2263:'Longissimus thoracis|Lendenanteil',2265:'Longissimus colli|Longissimus capitis',2268:'Spinalis thoracis|Spinalis colli|Spinalis capitis',2277:'Multifidus lumborum|Multifidus thoracis|Multifidus colli',2281:'Semispinalis thoracis|Semispinalis colli|Semispinalis capitis',2285:'Rotatores · Lende|Rotatores · Brust|Rotatores · Hals',2287:'Rotatores longi|Rotatores breves',2290:'Zwischendornmuskeln|Interspinales lumborum|Interspinales thoracis|Interspinales colli',2237:'Hals vorn|Hals hinten außen',2239:'Lende außen|Dorsaler Anteil|Ventraler Anteil',2308:'Rippenheber|Lange Rippenheber|Kurze Rippenheber',2311:'Äußere Zwischenrippenmuskeln|Innere Zwischenrippenmuskeln|Innerste Zwischenrippenmuskeln',2328:'Rechte Hälfte|Linke Hälfte',2330:'Muskelanteil rechts|Muskelanteil links',2331:'Lendenanteil rechts|Lendenanteil links',2332:'Rechter Schenkel|Linker Schenkel',2336:'Rippenanteil rechts|Rippenanteil links',2337:'Brustbeinanteil rechts|Brustbeinanteil links',2413:'Dammmuskulatur|Urogenitaler Bereich|Analer Bereich',2421:'Urethrasphinkter männlich|Urethrasphinkter weiblich',2423:'Compressor urethrae|Sphincter urethrovaginalis',2427:'Subkutaner Anteil|Oberflächlicher Anteil|Tiefer Anteil'}
const common={2226:'Trapezius',2231:'Latissimus',2254:'Rückenstrecker',2257:'Iliocostalis',2262:'Longissimus',2267:'Spinalis',2276:'Multifidus',2280:'Semispinalis',2454:'Mittlerer Delta',2456:'Rotatorenmanschette',2593:'Iliopsoas',2597:'Gesäßmuskeln',2598:'Gluteus maximus',2599:'Gluteus medius',2600:'Gluteus minimus',2613:'Quadrizeps',2614:'Rectus femoris',2618:'Vastus lateralis',2619:'Vastus intermedius',2620:'Vastus medialis',2638:'Biceps femoris',2641:'Semitendinosus',2642:'Semimembranosus',2656:'Wadentrizeps',2657:'Gastrocnemius',2658:'Äußerer Kopf',2659:'Innerer Kopf',2660:'Soleus',2663:'Plantaris'}
for(const x of ta){
 const base=x.ids[0],sub=parts[base],names=sub?[x.a[0],...list(sub)]:individual[base]?list(individual[base]):[x.a[0]]
 assert.equal(names.length,x.ids.length,base+'')
 x.ids.forEach((v,i)=>{
  const id='m'+v
  put(id,common[v]||names[i],'anatomy','TA2 '+v+' · '+(refs.includes(v)?'Muskelverzeichnis':'Orientierung')+'\n'+x.a.slice(0,-1).join(' · '))
  N[id].code='TA2 '+v
 })
 if(sub)edges['m'+base]=x.ids.slice(1).map(v=>'m'+v)
}
for(const {a} of functions){
 const entries=ids(a.at(-1)).map(x=>'m'+x)
 profile[a[0]]=[a.slice(1,-1).join('\n'),entries]
 for(const id of entries)(N[id].profiles??=[]).push(a[0])
}
put('H23','Iliocapsularis','anatomy','Zusatzprofil H23 ohne eigene TA2-Nummer')
N.H23.profiles=['H23']
function tree(text,dim='anatomy'){
 for(const line of text.trim().split('\n')){
  const [lhs,body]=line.split('='),[id,name]=lhs.split(':')
  const k=/^\d+$/.test(id)?'m'+id:id
  if(name)put(k,name,dim)
  assert(N[k],line)
  edges[k]=body.split(' ').map(item=>/^\d+$/.test(item)?'m'+item:item)
 }
}
roots.anatomy='Muskelverzeichnis'
tree(`
anatomy:Muskelverzeichnis=head neckAtlas trunk armAtlas hipAtlas legAtlas
head:Kopf=2040 2041 2053 ear 2104 2116 2126
2041=2042 2043 2044 2045 2048 2051 2052
2053=2054 2060
2054=2055 2058
2060=nose eyelids lips cheeks
nose:Nase=2061 2062 2065
eyelids:Augen & Brauen=2066 2071 2072
lips:Mund & Kinn=2073 2076 2077 2078 2083 2084 2087
cheeks:Wangen=2079 2080 2081 2082 2086
ear:Ohr=2088 2092 2101
2088=2089 2090 2091
2092=2093 2094 2095 2096 2097 2098 2099 2100
2101=2102 2103
2104=2105 2108 2109 2112 2113
2116=2117 2118 2121 2122 2123 2124 2125
2118=2119 2120
2126=2128 2129 2130 2131 2132
neckAtlas:Hals & Nacken=2145 2146 nuchal 2159 2167 2176 2192
2146=2147 2156 neckDeep scalene
neckDeep:Tiefer Hals=2148 2149 2150 2151
scalene:Treppenmuskeln=2152 2153 2154 2155
2159=2160 2164 2165 2166
2167=2168 2169 2173 2174 2175
2176=2179 2184 2187 2190 2191
2192=2193 2196 2197 2198 2199 2202 2203 2205
nuchal:Nacken=2248 2272 2226 2230 2234
trunk:Rumpf=scapula dorsal pectoral ribWall abdomen pelvic
scapula:Schultergürtel=2226 2232 2233 2234 2305 2306 2307
2226=2227 2228 2229
dorsal:Rücken=2231 2225 2247 scapula
2225=2235 2236 2237 2238 2239
2239=2240 2241
2247=2248 2271 2254 2275 2290 2294
2248=2249 2250 2251 2252
2271=2272
2272=2273 2274
2254=2257 2262 2267
2257=2258 2260 2261
2262=2263 2265 2266
2263=2264
2267=2268 2269 2270
2275=2276 2280 2284
2276=2277 2278 2279
2280=2281 2282 2283
2284=2285 2286 2289
2286=2287 2288
2290=2291 2292 2293
2294=2237 2238 2297 2296 2295 2239
pectoral:Brust=2301 2305 2306 2300 2307
2301=2302 2303 2304
ribWall:Brustwand & Atmung=2308 2311 2312 2313 2314 2315 2327
2308=2309 2310
2327=2328 2329
2328=2330 2331 2336 2337
2329=2345 2346 2351 2352
2331=2332
2346=2347
abdomen:Bauch & Flanke=2357 2363 2364 2373 2375 2382 2374
pelvic:Beckenboden=2402 2413
2402=2403 2412
2403=2404 2405 2406 2407 2408 2409
2413=2414 2425
2414=2416 2417 2418 2420 2421 2422
2422=2423 2424
2425=2426
2426=2427 2428 2429
armAtlas:Schulter & Arm=2450 scapula shoulder upperArm foreArm 2519
shoulder:Schulter=2451 2452 2456 2462 2461
2452=2453 2454 2455
2456=2457 2458 2459 2460
upperArm:Oberarm=2463 2470 2475 2510
2463=2464 2468 2469
2464=2465 2466
2470=2471 2475
2471=2472 2473 2474
foreArm:Unterarm=2476 2494
2476=2477 2490
2477=2478 2481 2482 2483 2486
2478=2479 2480
2483=2484 2485
2486=2487 2488
2490=2491 2492 2493
2494=2495 2511
2495=2496 2497 2499 2500 2506 2507 2510
2507=2508 2509
2511=2512 2515 2516 2517 2518
2512=2513 2514
2519=2520 thumb littlePalm palm
thumb:Daumen=2521 2522 2525 2526 2535
2522=2523 2524
2526=2527 2528
littlePalm:Kleinfinger=2529 2530 2531
palm:Mittelhand=2532 2533 2534
hipAtlas:Hüfte & Gesäß=hipFront 2597 2603 2602 pelvic
hipFront:Hüftvorderseite=2593 2596 H23
2593=2594 2595
2597=2598 2599 2600
2603=2604 2605 2606 2607 2608
legAtlas:Bein & Fuß=2592 2609 2626 2637 lowerLeg 2669
2609=2613 2610 2625
2613=2614 2618 2619 2620
2614=2615 2616 2617
2626=2627 2628 2629 2630 2635 2636
2630=2631 2632 2633
2637=2638 2641 2642
2638=2639 2640
lowerLeg:Unterschenkel=2643 2651 2654
2643=2644 2645 2649 2650
2651=2652 2653
2654=2655 2664
2655=2656 2663
2656=2657 2660
2657=2659 2658
2664=2665 2666 2667 2668
2669=instep bigToe littleToe sole
instep:Fußrücken=2670 2671
bigToe:Großzehe=2672 2673 2676
2673=2674 2675
2676=2677 2678
littleToe:Kleinzehe=2679 2680 2681 2682
sole:Fußsohle=2683 2684 2685 2686 2687
`)
// Die Gliederung erlaubt Quereinstiege, keine abgeleiteten Muskelbelege.

roots.body='Muskeln'
tree(`body:Muskeln=upper regionCore lower all
upper:Oberkörper=forearms shoulders chest biceps triceps back neck
lower:Unterkörper=adductors glutes quads calves shins feet hams hips
regionCore:Core=floor abs oblique deep lumbar
all:Ganzkörper=upper lower regionCore`,'body')
const bodyAreas={forearms:['Unterarme','foreArm','m2519'],shoulders:['Schultern','shoulder','scapula'],chest:['Brust','pectoral','ribWall'],biceps:['Bizeps','m2464','upperArm'],triceps:['Trizeps','m2471','upperArm'],back:['Rücken','dorsal','scapula'],neck:['Nacken','nuchal','neckAtlas'],adductors:['Adduktoren','m2626'],glutes:['Gesäß','m2597','m2603'],quads:['Oberschenkel vorn','m2609'],calves:['Waden','m2655','lowerLeg'],shins:['Schienbein','m2643','lowerLeg'],feet:['Füße','m2669'],hams:['Oberschenkel hinten','m2637'],hips:['Hüfte','hipAtlas'],floor:['Beckenboden','pelvic'],abs:['Bauch','abdomen'],oblique:['Seitlicher Bauch','obliques'],deep:['Tiefer Rumpf','deepAtlas'],lumbar:['Unterer Rücken','lumbarAtlas']}
route('obliques','Schräge Bauchmuskeln','anatomy','m2364|m2373')
route('deepAtlas','Tiefer Rumpf','anatomy','m2375|m2276|m2327|m2402')
route('lumbarAtlas','Lendenregion','anatomy','m2382|m2277|m2258|m2264')
for(const [id,[name,atlas,...related]] of Object.entries(bodyAreas)){put(id,name,'body');N[id].atlas=atlas;N[id].related=related}
N.hams.info='Hinterer Oberschenkel · Hamstrings als Suchweg. Keine automatische Zuordnung zu Einzelmuskeln.'
N.hinge.info+='\nHüftknick · zunächst nach Beinen vergleichen.'
N.all.info='Überblick über dieselben Bereiche, keine zusätzliche Satzart.'


// Anatomische Bezüge. Keine Bewegungsachse für rein begleitende Strukturen erfinden.
roots.site='Gelenke & Abschnitte'
tree(`site:Gelenke & Abschnitte=shaft armSites legSites faceSites
shaft:Kopf & Rumpf=jaw upperNeck spineSites jointBack tail ribs sternum
jaw:Kiefer=R01 R02 R03
upperNeck:Kopf=R04 R05 R06 R07 R08
spineSites:Wirbelsäule=R09 R12 R13 R11 R14 R15
jointBack:Wirbel=R10 R16 R17
tail:Steißbein=R18 R19
ribs:Rippen=R20 R21 R22 R23 R24 R25 R26
sternum:Brustbein=R27 R28 R29
armSites:Schulter & Arm=girdle upperJoint elbow wrist handSites finger thumbSites
girdle:Schultergürtel=A01 A02 A03
upperJoint:Schulter=A04 A05 A06
elbow:Ellenbogen & Unterarm=A07 A08 A09 A10 A11 A12 A13
wrist:Handgelenk=A14 A15 A16 A17 A18
handSites:Hand=A19 A20 A21 A22
finger:Finger=A23 A24 A25
thumbSites:Daumen=A26 A27 A28 A29
legSites:Becken & Bein=pelvis L04 knee ankle midfoot arch toes
pelvis:Becken=L01 L02 L03
knee:Knie & Unterschenkel=L05 L06 L07 L08
ankle:Sprunggelenk=L09 L10 L11 L12 L13
midfoot:Mittelfuß=L14 L15 L16 L17 L18 L19 L20 L21
arch:Gewölbe=L22
toes:Zehen=L23 L24 L25 L26 L27 L28 L29
faceSites:Weitere Bezüge=eyes throat breath
eyes:Augen & Gesicht=F01 F02 F03
throat:Mund & Kehlkopf=F04 F05 F06 F07 F08
breath:Atmung & Beckenboden=F09 F10 F11`,'site')
const siteName=list('Unterkiefer|Untere Kammer|Obere Kammer|Kopf gesamt|Kopfgelenke|Oberes Kopfgelenk|Unteres Kopfgelenk|Atlas & Axis|HWS|Unkovertebral|Rumpf gesamt|BWS|LWS|Übergänge|LWS & Kreuzbein|Wirbelkörper|Facetten|Kreuzbein|Steißbeinwirbel|Rippen gesamt|Freie Rippen|Rippenkopf|Rippenhöcker|Rippenknorpel|Zwischenknorpel|Zum Brustbein|Gesamt|Brustbeinkörper|Schwertfortsatz|Schulterblatt|SC-Gelenk|AC-Gelenk|Arm zum Rumpf|Schultergelenk|Schulterdach|Ellenbogen|Oberarm & Elle|Oberarm & Speiche|Unterarmdrehung|Speiche oben|Speiche unten|Bandverbindung|Hand gesamt|Proximal|Distal|Handwurzel|Erbsenbein|Hohlhand|CMC II–III|CMC IV–V|Mittelhand|Grundgelenk|Mittelgelenk|Endgelenk|Daumen gesamt|Sattelgelenk|Grundgelenk|Endgelenk|Becken gesamt|ISG|Schambeinfuge|Hüfte|Knie|Kniescheibe|Wadenbein oben|Wadenbein unten|OSG|Fuß gesamt|USG|USG hinten|USG vorn|Mittelfuß gesamt|Chopart|Talonavikular|Kalkaneokuboid|Keilbeine|Würfelbein|Lisfranc|Zwischen MFK|Fußgewölbe|Großzehe Grund|Sesambeine|Großzehe Ende|Zehen Grund|Zehen Mitte|Zehen Ende|Variante IP|Auge|Augenpaar|Gesicht|Zunge|Zungenbein|Schildknorpel|Stellknorpel|Stimmlippen|Zwerchfell|Brust & Bauch|Beckenboden')
const flex='Beugung|Streckung',four=flex+'|Seitneigung|Rotation',turn='Innenrotation|Außenrotation',spread='Abduktion|Adduktion',twist='Pronation|Supination',multi=flex+'|'+spread,glide='Gleiten|Drehung',spinal='Bewegen|Stabilisieren',carpal=flex+'|Radialduktion|Ulnarduktion'
const directions={
R01:'Öffnen|Schließen|Vorschieben|Zurückziehen|Seitversatz',R02:'Öffnen|Schließen',R03:'Vorgleiten|Zurückgleiten',R04:four+'|Vorschieben|Zurückziehen',R05:four,R06:four,R07:'Drehung links|Drehung rechts|Beugung|Streckung',R08:'Drehung links|Drehung rechts',R09:spinal,R11:spinal,R12:spinal,R13:spinal,R14:four,R15:four,R16:'Verschieben|Drehen',R18:flex,R19:flex,R20:'Heben|Senken',R21:'Nach außen|Nach innen',R22:glide,R23:glide,R27:'Aufwärts & vor|Abwärts & zurück',
A01:'Heben|Senken|Protraktion|Retraktion|Aufwärtsrotation|Abwärtsrotation|Innenrotation|Außenrotation|Vorkippen|Rückkippen',A02:'Heben|Senken|Vor|Zurück|Drehung vor|Drehung zurück',A03:'Aufwärtsrotation|Abwärtsrotation|Innenrotation|Außenrotation|Vorkippen|Rückkippen',
A04:'Vorheben|Seitheben|Schulterblattebene|Senken|Zurückführen|Horizontal heran|Horizontal öffnen|'+turn,A05:multi+'|Horizontal ab|Horizontal heran|'+turn,A07:flex,A08:flex,A09:flex,A10:twist,A11:twist,A12:twist,A14:carpal,A15:carpal,A16:carpal,A17:glide,A18:'Zum Unterarm|Zur Hand',A19:'Wölben|Abflachen|Kleinfingerseite',A21:flex,A23:multi,A24:flex,A25:flex,A26:'Opposition|Reposition|'+multi,A27:multi+'|Opposition|Reposition',A28:multi,A29:flex,
L01:'Vorkippen|Rückkippen|Seite heben|Seite senken|Drehung',L02:'Nutation|Gegennutation',L03:'Annähern|Auseinander|Verschieben',L04:multi+'|'+turn+'|Kreisen',L05:flex+'|'+turn,L06:'Zur Hüfte|Zum Fuß|Nach innen|Nach außen|Kippen|Drehen',L07:'Nach vorn|Nach hinten',L08:'Nach vorn|Nach hinten|Gleiten|Drehen',L09:'Dorsalextension|Plantarflexion',L10:'Inversion|Eversion|Adduktion|Abduktion|'+twist,L11:'Nach innen|Nach außen',L12:'Einwärtskippen|Auswärtskippen',L13:'Einwärts|Auswärts',L14:'Zum Fußrücken|Zur Sohle|Nach innen|Nach außen|Drehen',L15:'Einwärts|Auswärts',L16:'Nach innen|Nach außen',L17:'Einwärts|Auswärts',L18:glide,L20:'Zum Fußrücken|Zur Sohle',L22:'Aufrichten|Abflachen|Stabilisieren',L23:multi,L24:'Zur Zehenspitze|Zur Ferse',L25:flex,L26:multi+'|Kreisen',L27:flex,L28:flex,L29:flex,
F01:'Anheben|Senken|Zur Nase|Zur Schläfe|Einwärtsrollen|Auswärtsrollen',F02:'Gleichgerichtet|Konvergenz|Divergenz',F03:'Lider schließen|Lider öffnen|Brauen heben|Brauen senken|Lippen',F04:'Vor|Zurück|Heben|Senken|Seitwärts|Form ändern',F05:'Heben|Senken|Vor|Zurück',F06:'Kippen|Gleiten',F07:'Drehen|Gleiten',F08:'Abspreizen|Annähern',F09:'Zum Kopf|Zum Becken',F10:'Ausdehnen|Zurückbewegen',F11:'Anheben|Absenken'}
Object.assign(directions,{
 R07:'Drehung links|Drehung rechts|Beugung|Streckung|Seitneigung',R16:'Annäherung|Auseinander|Verschiebung',R17:'Gleiten',R25:'Gleiten',R26:'Nach oben|Nach unten',R28:'Winkel größer|Winkel kleiner',
 A19:'Wölben|Abflachen|Zum Daumen|Zurück',A20:'Gleiten',A21:flex+'|Mitdrehen',A22:'Gleiten',A23:multi+'|Kreisen|Mitdrehen',A26:'Opposition|Reposition',A27:multi+'|Mitdrehen',A28:multi+'|Drehung',
 L03:'Annähern|Auseinander|Höhenversatz|Nach vorn|Nach hinten|Verdrehung',L06:'Zur Hüfte|Zum Fuß|Nach innen|Nach außen|Nach vorn|Nach hinten|Beugung|Streckung|Kippen|Drehen',L07:'Nach vorn|Nach hinten|'+turn,L08:'Nach vorn|Nach hinten|Nach innen|Nach außen|'+turn,
 L13:'Einwärts|Auswärts|Heran|Weg|Heben|Senken',L14:'Zum Fußrücken|Zur Sohle|Nach innen|Nach außen|Einwärtskippen|Auswärtskippen',L15:'Heben|Senken|Einwärts|Auswärts',L16:'Nach innen|Nach außen|Zum Fußrücken|Zur Sohle|Mitdrehen',L17:'Einwärts|Auswärts|Gleiten',L19:'Verschiebung|Drehung',L20:'Zum Fußrücken|Zur Sohle|Mitdrehen',L21:'Gleiten',F03:'Lider schließen|Lider öffnen|Brauen heben|Brauen senken|Lippen spitzen|Lippen schließen|Lippen öffnen'
})
for(const [i,{a:[k,name,desc]}] of gi.entries()){
 const pos=positions.find(x=>x.a[0].includes(k)).a.slice(1)
 put(k,siteName[i],'site',k+' · '+name+'\n'+desc)
 N[k].code=k
 N[k].position=pos.join('\n')
 joint[k]=name
 if(directions[k])split(k,directions[k])
 if(directions[k]===spinal){
  edges[k+'_0']=['active_0','active_1','active_2','active_3']
  edges[k+'_1']=['resist_0','resist_1','resist_2','resist_3']
 }
}
edges.R11_0.push(put('shiftTrunk','Seitversatz','site'))
N.L09_0.info='Dorsalflexion · Fußrücken zum Schienbein'
N.L09_1.info='Fuß nach unten strecken'
N.A05_5.info='Horizontale Adduktion'
N.A05_4.info='Horizontale Abduktion'
roots.region='Körperregionen'
const links=['head jaw eyes','neckAtlas R09','ribWall pectoral ribs','abdomen breath','dorsal spineSites','scapula girdle','shoulder upperJoint','upperArm A04','elbow upperArm','foreArm A10','wrist foreArm','m2519 handSites finger thumbSites','pelvic pelvis','hipFront m2626','hipAtlas L04','m2597 m2603','m2609 m2626 m2637','knee m2625 m2665','lowerLeg m2655','ankle lowerLeg','m2669 midfoot L22 toes']
route('region','Körperregionen','region')
for(const [ix,x] of reg.entries()){
 let id='reg'+ix,cat='zone'+reg.findIndex(y=>y.h===x.h)
 if(!N[cat])edges.region.push(route(cat,x.h,'region'))
 edges[cat].push(put(id,x.a[0],'region',x.a.slice(1).join('\n')))
 const areas=[
 'Stirn|Schläfe|Scheitel|Hinterkopf|Gesicht|Augenregion|Ohrregion|Nase|Wange|Mundregion|Kiefer|Kinn',
 'Vorn|Seitlich|Nacken|Hinterkopf & Hals|Halsansatz',
 'Brust|Obere Brust|Untere Brust|Brustbein|Seitlich|Rippenbogen',
 'Vordere Bauchwand|Oberbauch|Nabel|Unterbauch|Flanke|Hintere Bauchwand',
 'Oberer Rücken|Mittlerer Rücken|Unterer Rücken|Zwischen Schulterblättern|Schulterblatt|Darunter|Wirbelsäulennah|Kreuzbein|Steißbein',
 'Schlüsselbein|Darüber|Darunter|Schulterhöhe|Schulterblatt|Innerer Rand|Äußerer Rand',
 'Vorn|Seitlich|Hinten|Zum Oberarm|Achsel',
 'Vorn|Hinten|Innen|Außen|Schulternah|Ellenbogennah',
 'Ellenbeuge|Ellenbogenspitze|Innen|Außen',
 'Vorn|Hinten|Daumenseite|Kleinfingerseite|Ellenbogennah|Handgelenknah',
 'Handflächenseite|Handrückenseite|Daumenseite|Kleinfingerseite',
 'Handfläche|Handrücken|Mittelhand|Daumenballen|Kleinfingerballen|Zwischenräume|Daumen|Finger',
 'Vorn|Seitlich|Hinten|Beckenkamm|Schambein|Sitzbein|Kreuzbein|Steißbein|Beckenboden|Damm',
 'Leistenfalte|Zum Unterbauch|Zur Innenseite',
 'Vorn|Seitlich|Hinten|Großer Rollhügel',
 'Oben|Unten|Innen|Außen|Gesäßfalte|Zum Oberschenkel',
 'Vorn|Hinten|Innen|Außen|Hüftnah|Mittig|Knienah',
 'Kniescheibe|Darüber|Darunter|Kniekehle|Innen|Außen',
 'Schienbein|Innen|Außen|Wade|Knienah|Mittig|Knöchelnah',
 'Vorn|Hinten|Innenknöchel|Außenknöchel|Hinter Innenknöchel|Hinter Außenknöchel',
 'Rückfuß|Ferse|Mittelfuß|Vorfuß|Ballen|Fußrücken|Fußsohle|Innenrand|Außenrand|Längsgewölbe|Quergewölbe|Zehen'][ix]
 split(id,areas);N[id].related=links[ix].split(' ')
}
split('reg0_10','Oberkiefer|Unterkiefer')
split('reg11_7','Zeigefinger|Mittelfinger|Ringfinger|Kleinfinger')
split('reg20_11','Großzehe|Zweite Zehe|Dritte Zehe|Vierte Zehe|Kleinzehe')


// Große Vergleiche nach Inhalt auffächern. Die Hilfsgruppen sind Navigation.
function partition(id,groups){
 const original=edges[id];let i=0
 edges[id]=groups.map(([title,size],index)=>{
  const k=id+'Part'+index
  route(k,title,N[id].axis,original.slice(i,i+size));i+=size
  N[k].guide=true;return k
 })
 assert.equal(i,original.length)
}
partition('A01',[['Heben & Senken',2],['Vor & zurück',2],['Drehung',4],['Kippen',2]])
partition('A04',[['Arm heben',3],['Senken & zurück',2],['Horizontal',2],['Drehung',2]])
partition('L06',[['Gleiten',6],['Beugen & strecken',2],['Kippen & drehen',2]])
partition('reg0',[['Schädel',4],['Gesicht & Ohr',6],['Kiefer & Kinn',2]])
partition('reg4',[['Rückenhöhe',3],['Schulterblätter',3],['Wirbelsäule',3]])
partition('reg12',[['Lage',3],['Knochenregion',5],['Beckenboden & Damm',2]])
partition('reg20',[['Abschnitt',5],['Oberfläche',4],['Gewölbe',2],['Zehen',1]])
route("roll","Rollen & Gleiten","move","travel_5|travel_7")
edges.travel.splice(5,3,'roll','travel_6')
edges.moreMove.splice(4,2,route('athletics','Tempo & Sprung','move','speed|flight'))
const kCodes=['neckAtlas','scapula','shoulder','pectoral','dorsal','abdomen','upperArm','foreArm','hipAtlas','m2597','m2609','m2637','m2626','m2655','lowerLeg','m2669']
for(const {a} of catalog.filter(x=>/^K\d\d ·/.test(x.a[0]))){
 const k=kCodes[Number(a[0].slice(1,3))-1]
 N[k].info=(N[k].info?N[k].info+'\n':'')+a.join(' · ')
}
const jumps={
 pull:['arms','work','role'],push:['arms','work','role'],push_0:['arms','pushDir'],pull_0:['arms','pullDir'],
 hinge:['legs','hingeForm','help','work'],squat:['legs','stand'],oneLeg:['help'],lunge:['legs','stepDir'],stair:['legs','help'],bridge:['legs'],press:['legs'],coreMove:['spine','grip_2'],active:['spine'],resist:['spine'],grip_2:['relation'],travel:['pace','traj'],accel:['pace','traj'],brake:['traj'],change:['signal','timing'],jump:['legs','traj','react'],land:['legs','traj','react'],throw:['arms','traj'],catch:['arms','traj'],carry:['side','loadSite'],local:['site'],
 hws:['coreMove','R09'],bws:['coreMove','R12'],lws:['coreMove','R13']
}
Object.assign(also,jumps)
const typeStart={
 strength:['move','work','role','body'],stretch:['body','method','region','agency'],mobility:['site','body','rom'],endurance:['travel','goal','traj'],sprint:['pace','speed','signal'],jumps:['flight','react','legs'],agility:['speed','signal','timing'],stability:['resist','body','spine'],balance:['stand','help','body'],technique:['move','order','goal'],sports:['move','body','goal'],other:['move','body','own']
}
const categories={
 'Entdecken':['move','moreMove','body','type','moreType','course'],
 'Körper':['anatomy','region','site','spine','when'],
 'Aufgabe & Beteiligung':['work','contraction','role','joints','target','muscleTask','purpose','method','intent','goal','endMethod'],
 'Ausführung':['arms','legs','side','order','relation','posture','stand','stanceWidth','footDir','distribution','help','agency','contact','support','rom','phase','direction'],
 'Last & Griff':['equipment','loads','loadSite','hand','gripPos','width','strap','loadType'],
 'Bewegung & Sport':['pushDir','pullDir','hingeForm','stepDir','traj','pace','signal','timing','react','footwork'],
 'Messbezug':['reference','paceType','partTime','origin']
}
const fullTags={
 'push.horizontal':'push_2','push.vertical':'push_0','push.diagonal':'push_1','pull.horizontal':'pull_2','pull.vertical':'pull_0','pull.diagonal':'pull_1',
 'squat.squat':'squat','squat.lunge':'lunge','squat.step':'stair','hinge.hip':'hinge',
 'core.move.rotation':'active_3','core.move.extension':'active_1','core.resist.extension':'resist_1','core.resist.lateral':'resist_2','core.resist.rotation':'resist_3',
 joint:'local',grip:'grip',locomotion:'travel',carry:'carry'
}
const demos=JSON.parse(fs.readFileSync(path.join(__dirname,'beispiele.json'),'utf8'))
// Ausschließlich synthetische Profile. Keine Ableitung aus einer Position, Gerät oder Übungsnamen im Produkt.
const extra={
'BWS strecken':'bws R12 R12_0 local','Laufen':'travel_1','Radfahren':'travel_6','Farmer’s Walk':'carry_0','Scheiben halten':'grip_0 yield',
'Unterarmstütz':'yield','Seitstütz':'yield','Pallof Press':'','Kreuzheben':'','Kniebeuge':'','Rudern am Kabel':'equipment_2',
'Bizepscurl':'A07_0','Trizepsstrecken':'A07_1','Wadenheben':'L09_1'}

const profiles={}
function demoProfile(ns,form,g){for(let n of ns.split('|'))profiles[n]=[form,g]}
demoProfile('Bankdrücken|Schrägbankdrücken|Kabeldrücken einarmig|Schulterdrücken|Schulterdrücken einarmig|Latzug einarmig|Latzug|Klimmzug|Rudern am Kabel|Rudern einarmig|High Row am Kabel|Kreuzheben|Kniebeuge|Ausfallschritt|Step-up mit Kurzhanteln','compound','multi');
demoProfile('Bizepscurl|Trizepsstrecken|Wadenheben','iso','single');
demoProfile('Seitstütz|Unterarmstütz|Scheiben halten|Pallof Press','unknown','hold');
demoProfile('Rumänisches Kreuzheben einbeinig','compound','unknown');

const records=demos.map(([day,name,areas,t,sets,m,e,side])=>{
 const move=fullTags[m]
 const tag=[...areas,t,move,({both:'side_2',left:'side_0',right:'side_1'})[side],...(extra[name]||'').split(' '),...(profiles[name]||[])].filter(x=>x&&x!=='unknown')
 if(m==='hinge.hip')tag.push('hingeForm_0')
 if(e&&/^(push|pull)\./.test(m))tag.push(e==='uni'?'oneArm':'twoArms')
 if(e&&/^(hinge|squat)\./.test(m))tag.push(e==='uni'?'oneLeg':'twoLegs')
 if(t==='strength'&&profiles[name]&&profiles[name][1]!=='hold')tag.push('dyn')
 return {day,name,sets,tag}
})
const seen=new Set()
function verify(k,trail=[]){
 assert(N[k]?.name,'Ungültig: '+k)
 assert(!trail.includes(k),'Zyklus '+k)
 if(seen.has(k))return
 seen.add(k)
 for(const node of edges[k]||[])verify(node,[...trail,k])
}
for(const id of Object.values(categories).flat())verify(id)
for(const n of Object.values(N))if(n.atlas)verify(n.atlas)
for(const [id,n] of Object.entries(N)){
 assert(seen.has(id),'Ohne Zugang: '+id)
 for(const dest of [n.atlas,n.link,...(n.related||[]),...(n.shortcut||[]),...(also[id]||[])].filter(Boolean))assert(N[dest],dest)
 assert((edges[id]?.length||0)<=8,'zu viele Segmente: '+id)
}
for(const rec of records)for(const id of rec.tag)assert(N[id],id)
for(const id of Object.keys(roots))assert(Object.values(categories).flat().includes(id),id)
assert.deepEqual([refs.length,ta.flatMap(x=>x.ids).length,functions.length,gi.length,positions.length,reg.length,course.length,order.length],[408,430,238,98,52,21,20,20])
assert.equal(new Set(ta.flatMap(x=>x.ids)).size,430)
assert.equal(new Set(functions.flatMap(x=>ids(x.a.at(-1)))).size,366)
for(const i of refs)assert(seen.has('m'+i))
assert.equal(new Set(records.map(x=>x.day)).size,42)
assert.equal(Object.values(N).filter(n=>n.code?.startsWith('B')).length,22)
assert.equal(Object.values(N).filter(n=>n.code?.startsWith('T')&&!n.code.startsWith('TA')).length,12)
assert.equal(Object.values(N).filter(n=>n.code?.startsWith('TA2')).length,430)
assert.equal(Object.keys(profile).length,238)
// Dieselbe geprüfte Taxonomie wie in der Klickvorschau, ohne Demotrainings.
// Kennungen bleiben Teil gespeicherter Profile. Nie umdeuten oder neu vergeben.
const content={N,roots,edges,also,profile,categories,typeStart}
if(process.argv[3]==='--flutter'){
 const output=path.resolve(root,'../../packages/workout_tracking/lib/src/compass_data.g.dart')
 const data=JSON.stringify(content).replaceAll('},"','},\n"')
 assert(!data.includes("'''"))
 assert.deepEqual(JSON.parse(data),content)
 fs.writeFileSync(output,"// Generated from docs/workout_tracking/kompass_vorschau/katalog.cjs --flutter.\npart of 'model.dart';\n\nconst _catalogJson = r'''\n"+data+"\n''';\n")
 console.log('Flutter:',seen.size,'Katalogeinträge,',Object.keys(edges).length,'Vergleiche')
 process.exit(0)
}
content.records=records
const readFile=file=>fs.readFileSync(path.join(__dirname,file),'utf8')
const js='const catalogData='+JSON.stringify(content).replaceAll('<','\\u003c')+';\n'+readFile('kompass.js')
new Function(js)
const html='<!doctype html><html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Momentum · Trainingskompass</title><style>'+readFile('kompass.css')+'</style></head><body><main></main><dialog aria-labelledby="modalTitle"></dialog><script>'+js+'</script></body></html>'
fs.writeFileSync(process.argv[3]||'Momentum-Trainingskompass.html',html)
console.log('Kompass:',seen.size,'Knoten,',Object.keys(edges).length,'Ringe,',records.length,'Durchführungen.')
