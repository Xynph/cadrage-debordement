'use strict';
// Multiplex des autres matchs de la journée et classement en direct « si ça finit ainsi »
// (carrière Monde), affichés dans `live.direct.journee` (match-direct.cjs).
//
// Déroulé anticipé : au premier affichage du direct après le coup d'envoi, chaque autre
// rencontre de notre compétition et de notre journée est jouée par le même chemin qu'à la
// validation (`simulate` de world-career.cjs, donc CDLeagueDetail.play), sur une copie de la
// carrière : blessures, moral, fatigue et feuilles de l'IA ne touchent pas `S`. Le hasard de
// chaque rencontre est isolé (flux propre à la rencontre, Math.random rendu ensuite) : le flux
// principal n'avance pas, notre match se joue comme sans multiplex. Le déroulé (score et essais
// minute par minute) reste dans la mémoire du moteur, jamais dans la sauvegarde.
//
// Validation (finishWeek) : une rencontre au déroulé connu est rejouée sur la vraie carrière
// avec le même flux (effets appliqués une seule fois, comme avant) ; son résultat officiel est
// celui du déroulé affiché. Quand un championnat est suivi de loin (CDLeagueDetail.separated),
// le flux est déjà propre à chaque rencontre : avec ou sans multiplex, les résultats sont
// identiques. Sans déroulé (ancienne carrière, match délégué, reprise), rien ne change.
const files=Object.freeze([]),commands=Object.freeze([]);

function factory(){
 // `preparing` : déroulé anticipé en cours sur la copie de la carrière (les fonctions du moteur appelées
 // pendant ce temps travaillent sur la copie ; un observateur des effets réels doit les ignorer).
 let enabled=true,cache=null,preparing=false;
 const counters={prepared:0,consumed:0,divergences:0};
 const world=s=>!!s&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(s)&&!!s.worldMode;
 const copy=x=>typeof nativeJsonCopy==='function'?nativeJsonCopy(x):JSON.parse(JSON.stringify(x));
 // Brassage 32 bits (même recette que league-detail.cjs) : graine du flux d'une rencontre.
 function mix(text){
  let h=0x811c9dc5;for(let i=0;i<text.length;i++){h^=text.charCodeAt(i);h=Math.imul(h,0x01000193)>>>0;}
  h^=h>>>16;h=Math.imul(h,0x85ebca6b)>>>0;h^=h>>>13;h=Math.imul(h,0xc2b2ae35)>>>0;h^=h>>>16;return h>>>0;
 }
 const seedOf=(s,f)=>mix('cd-multiplex|'+s.club+'|'+s.season+'|'+f.id+'|'+f.competitionId);
 // Réglage du renvoi sous lequel les affiches sont jouées (world-career.cjs : rencontre marquée et action du lot) : un
 // déroulé préparé pendant une ligne de journal écrite avant le lot ne sert pas à une action neuve, et inversement.
 const versionAction=()=>typeof versionRenvoiScoreCreation==='undefined'?undefined:versionRenvoiScoreCreation;
 function withStream(seed,fn){
  let x=seed;const prior=Math.random;
  Math.random=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296;};
  try{return fn();}finally{Math.random=prior;}
 }
 const keyOf=(s,own)=>[s.season,s.round,s.club,own.id].join('|');
 const cached=(s,key)=>cache&&cache.key===key&&s?.live&&cache.renvoiScoreVersion===versionAction();
 function ownFixture(s){
  if(!world(s)||s.live?.worldContext?.competitionId==='amical')return null;
  try{return CDWorldCareer.userFixture(s);}catch{return null;}
 }
 const others=(s,own)=>CDWorldCareer.fixtures(s).filter(f=>f.competitionId===own.competitionId&&f.id!==own.id&&!s.history.some(r=>r.fixtureId===f.id));
 // Score et essais relevés après chaque minute jouée, à l'horloge du direct (match-highlights.cjs,
 // normaliser : en seconde période, 40 + minute - minute de la mi-temps).
 function recorder(){
  let fin=null,seen=0,end=0,steps=0;const rows=[[0,0,0,0,0]];
  return {
   step(l){
    steps++;
    for(;seen<l.events.length;seen++){const e=l.events[seen];if(fin===null&&(e?.type==='break'||e?.scene?.kind==='break'))fin=Number.isFinite(e.min)?e.min:l.minute;}
    const m=fin===null?l.minute:40+l.minute-fin,last=rows[rows.length-1];
    if(l.score[0]!==last[1]||l.score[1]!==last[2]||l.tries[0]!==last[3]||l.tries[1]!==last[4])rows.push([m,l.score[0],l.score[1],l.tries[0],l.tries[1]]);
    end=Math.max(end,m);
   },
   done(r,seed){
    // Rencontre suivie de loin (sans moteur minute par minute) : points répartis sur le match.
    if(!steps)return synthetic(r,seed);
    const last=rows[rows.length-1];
    if(last[1]!==r.score[0]||last[2]!==r.score[1]||last[3]!==r.tries[0]||last[4]!==r.tries[1])rows.push([end,r.score[0],r.score[1],r.tries[0],r.tries[1]]);
    return {rows,end:Math.max(end,80)};
   }
  };
 }
 function synthetic(r,seed){
  let x=seed^0x5bd1e995;const next=()=>{x=(Math.imul(x,1664525)+1013904223)>>>0;return x/4294967296;};
  const units=[];
  for(const side of [0,1]){
   const st=r.stats?.[side]||{},tries=r.tries[side],conv=Math.min(tries,(st.conversions||0)-(st.penaltyTries||0));
   let rest=r.score[side]-tries*5-conv*2;
   for(let i=0;i<tries;i++)units.push({side,points:i<conv?7:5,try:1});
   while(rest>=3){units.push({side,points:3,try:0});rest-=3;}
   if(rest>0)units.push({side,points:rest,try:0});
  }
  const timed=units.map(u=>({...u,minute:1+Math.floor(next()*79)})).sort((a,b)=>a.minute-b.minute);
  const rows=[[0,0,0,0,0]],acc=[0,0,0,0];
  for(const u of timed){acc[u.side]+=u.points;acc[2+u.side]+=u.try;rows.push([u.minute,acc[0],acc[1],acc[2],acc[3]]);}
  // Minutes réparties, score vrai : le fil (multiplex-fil.cjs) n'en date aucune marque.
  return {rows,end:80,reconstitue:true};
 }
 // Déroulé anticipé des autres rencontres de notre compétition (copie de la carrière, hasard isolé).
 function prepare(){
  const s=typeof S==='undefined'?null:S;
  if(!enabled||!world(s)||!s.live||s.live.finished)return null;
  if(typeof nativePayload!=='undefined'&&nativePayload&&nativePayload.delegated===true)return null;
  const own=ownFixture(s);
  if(!own||!Array.isArray(s.live.pair)||s.live.pair[0]!==own.homeId||s.live.pair[1]!==own.awayId)return null;
  const key=keyOf(s,own);
  if(cached(s,key))return cache;
  return derouler(s,own,key);
 }
 function derouler(s,own,key){
  const list=others(s,own),matchs=new Map(),real=s,shadow=copy(real);
  S=shadow;preparing=true;
  try{
   const W=CDWorldCareer.multiplex(shadow);
   for(const f of list){
    const seed=seedOf(real,f),rec=recorder();
    const result=withStream(seed,()=>W.simulate(f,rec.step));
    matchs.set(f.id,{fixture:copy(f),result,timeline:rec.done(result,seed)});
   }
  }finally{S=real;preparing=false;}
  counters.prepared++;
  cache={key,renvoiScoreVersion:versionAction(),ownId:own.id,competitionId:own.competitionId,phase:own.phase,matchs};
  return cache;
 }
 // Validation : résultat officiel = déroulé affiché ; la rencontre est rejouée sur la vraie
 // carrière avec le même flux pour en appliquer les effets une fois.
 // Le résultat montré est d'abord lu dans la carrière (`worldMode.multiplex`, noté à la validation de notre
 // match, voir persist) : une carrière rechargée ou un journal rejoué joue la journée comme la session d'origine.
 function official(s,f,run){
  const own=ownFixture(s),key=own?keyOf(s,own):null,saved=s?.worldMode?.multiplex;
  let expected;
  if(saved){
   if(saved.key!==key)delete s.worldMode.multiplex;
   else if(Object.prototype.hasOwnProperty.call(saved.results,String(f.id))){expected=saved.results[f.id];delete saved.results[f.id];if(!Object.keys(saved.results).length)delete s.worldMode.multiplex;}
  }
  if(cached(s,key)&&cache.matchs.has(f.id)){const x=cache.matchs.get(f.id);cache.matchs.delete(f.id);if(!cache.matchs.size)cache=null;if(expected===undefined)expected=x.result;}
  if(expected===undefined)return run();
  const r=withStream(seedOf(s,f),run);
  if(JSON.stringify(r)===JSON.stringify(expected)){counters.consumed++;return r;}
  counters.divergences++;return copy(expected);
 }
 // Validation de notre match (calendrier journalier) : les résultats montrés des autres rencontres de la journée
 // entrent dans la carrière, donc dans la sauvegarde ; sinon un rechargement les rejouerait autrement.
 function persist(s){
  const own=ownFixture(s);
  if(!own||!cached(s,keyOf(s,own))||!cache.matchs.size)return;
  const results={};for(const [id,x] of cache.matchs)results[id]=copy(x.result);
  s.worldMode.multiplex={key:cache.key,results};
 }
 // Match confié au staff (aucun déroulé montré) : au résultat validé, les autres rencontres de la journée sont jouées de la
 // même façon et leur résultat gardé jusqu'à la clôture du lundi. Le classement et le courrier du week-end ne restent plus
 // à celui d'avant la journée. Marque genesSaison : ces rencontres ne puisent plus dans le hasard de la clôture.
 function completer(s){
  if(!enabled||globalThis.nativeAnciennesGenes===true||!world(s)||!s.live?.finished||s.worldMode.multiplex)return;
  const own=ownFixture(s);
  if(!own||s.live.pair?.[0]!==own.homeId||s.live.pair?.[1]!==own.awayId||!others(s,own).length)return;
  const key=keyOf(s,own);
  if(!cached(s,key))derouler(s,own,key);
  persist(s);
 }
 function stateAt(rows,minute){let row=rows[0];for(const r of rows){if(r[0]<=minute)row=r;else break;}return row;}
 // Multiplex et classement à la minute montrée de notre match (`minute`, `score`, `essais` lus
 // dans le journal déjà montré ; `fini` : tout le match a été montré).
 // Fil daté des faits montrés (multiplex-fil.cjs, injecté en CDMultiplexFil) : autres matchs et le nôtre (`deroule` :
 // lignes [minute, dom, ext, essaisDom, essaisExt] tirées des faits déjà montrés), bonus au barème de la compétition et
 // changements de zone du classement « si ça finit ainsi ». Lecture seule ; mémorisé par minute et déroulé montrés.
 function faitsDuJour(s,c,own,W,m,fini,deroule){
  if(typeof CDMultiplexFil==='undefined')return [];
  const lignes=Array.isArray(deroule)?deroule.filter(r=>Array.isArray(r)&&r.length===5&&r.every(Number.isFinite)):[];
  const cle=JSON.stringify([m,fini===true,lignes]);
  if(c.fil&&c.fil.cle===cle)return c.fil.faits;
  const fixtures=new Map([[own.id,own]]),resultats=new Map();
  const matchs=[];
  for(const x of c.matchs.values()){
   fixtures.set(x.fixture.id,x.fixture);resultats.set(x.fixture.id,x.result);
   matchs.push({id:x.fixture.id,homeId:x.fixture.homeId,awayId:x.fixture.awayId,rows:x.timeline.rows,...(x.timeline.reconstitue?{reconstitue:true}:{})});
  }
  if(lignes.length)matchs.push({id:own.id,homeId:own.homeId,awayId:own.awayId,rows:[[0,0,0,0,0],...lignes]});
  const ligue=c.phase==='league'&&Object.hasOwn(s.worldMode.leagues,c.competitionId);
  const zones=ligue&&typeof CDWorldStandingsZones!=='undefined'&&CDWorldStandingsZones.competitions?.[c.competitionId]?.scope==='league'?CDWorldStandingsZones.competitions[c.competitionId].zones:[];
  const nous=W.live();
  const classement=ligue?etats=>W.rows(c.competitionId,etats.map(e=>{const f=fixtures.get(e.id);return W.entry(f,{...(e.id===own.id?nous:resultats.get(e.id)),score:e.score,tries:e.tries});})).map(r=>({clubId:r.clubId})):null;
  const fin=fini===true?Infinity:m;
  const faits=CDMultiplexFil.aLEcran(CDMultiplexFil.fil({matchs,minute:fin,bonus:CDWorldCareer.matchBonus(s,own),classement,zones}));
  c.fil={cle,faits};
  return faits;
 }
 // Journée de la compétition (numéro, dernière de la phase de classement, règle du coup d'envoi commun).
 function tour(s,own){
  const memes=s.worldMode.fixtures.filter(f=>f.competitionId===own.competitionId&&f.phase===own.phase);
  const rounds=memes.reduce((n,f)=>Math.max(n,(Number(f.round)|0)+1),0),round=Number(own.round)|0;
  const derniere=own.phase==='league'&&rounds>0&&round===rounds-1;
  const simultanee=typeof CDMultiplexFil==='undefined'?null:CDMultiplexFil.derniereJourneeSimultanee({competitionId:own.competitionId,phase:own.phase,round,rounds});
  return {numero:round+1,rounds,derniere,simultanee};
 }
 function journee(minute,fini,score,essais,deroule){
  const s=typeof S==='undefined'?null:S;
  if(!enabled||!world(s)||!s.live)return null;
  const own=ownFixture(s);if(!own)return null;
  const c=cached(s,keyOf(s,own))?cache:prepare();
  if(!c)return null;
  const m=Math.max(0,Number(minute)||0),W=CDWorldCareer.multiplex(s);
  const club=id=>({id,abbr:s.clubs[id]?.abbr||'',nom:s.clubs[id]?.name||''});
  const matchs=[],provisional=[];
  for(const x of c.matchs.values()){
   const over=fini===true||m>=x.timeline.end,row=over?x.timeline.rows[x.timeline.rows.length-1]:stateAt(x.timeline.rows,m);
   const sc=[row[1],row[2]],tr=[row[3],row[4]],f=x.fixture;
   matchs.push({id:f.id,home:{...club(f.homeId),score:sc[0],essais:tr[0]},away:{...club(f.awayId),score:sc[1],essais:tr[1]},minute:over?x.timeline.end:Math.min(m,x.timeline.end),fini:over});
   provisional.push(W.entry(f,{...x.result,score:sc,tries:tr}));
  }
  let classement=[];
  if(c.phase==='league'&&Object.hasOwn(s.worldMode.leagues,c.competitionId)){
   const ours=[Math.max(0,score?.[0]|0),Math.max(0,score?.[1]|0)],ourTries=[Math.max(0,essais?.[0]|0),Math.max(0,essais?.[1]|0)];
   provisional.push(W.entry(own,{...W.live(),score:ours,tries:ourTries}));
   // Classement officiel d'avant la journée : rang (flèches) et cumuls de bonus. Avant tout match joué, l'ordre
   // officiel n'est que l'ordre initial : pas de rang officiel, pas de flèche.
   const officiel=CDWorldCareer.rows(s,c.competitionId),avant=new Map(officiel.map((r,i)=>[r.clubId,{rang:i+1,row:r}]));
   const classe=officiel.some(r=>(r.played|0)>0);
   // Bonus « si ça finit ainsi » pris CETTE journée (cumul en direct − cumul officiel), pas les cumuls de la saison.
   const jour=(r,k)=>{const n=(r[k]|0)-(avant.get(r.clubId)?.row?.[k]|0);return n>0?n:0;};
   // Victoires, nuls, défaites et forme (cinq derniers résultats) : tableau complet de l'après-match. `W.rows` passe par
   // CDWorldCareer.rows, qui écrit la forme en V / N / D (W→V, D→N, L→D) : D y veut dire défaite.
   classement=W.rows(c.competitionId,provisional).map((r,i)=>({rang:i+1,clubId:r.clubId,abbr:club(r.clubId).abbr,nom:club(r.clubId).nom,joues:r.played,points:r.points,diff:r.diff??(r.pf-r.pa),
    gagnes:r.won|0,nuls:r.drawn|0,perdus:r.lost|0,forme:Array.isArray(r.form)?r.form.slice(-5):[],
    bonusOff:jour(r,'offensiveBonus'),bonusDef:jour(r,'defensiveBonus'),rangOfficiel:classe?avant.get(r.clubId)?.rang??null:null,delta:classe&&avant.has(r.clubId)?avant.get(r.clubId).rang-(i+1):0,nous:r.clubId===s.club}));
  }
  // Multiplex B : notre match, la journée et le fil daté (rien de neuf dans la sauvegarde, aucun tirage).
  const ours=[Math.max(0,score?.[0]|0),Math.max(0,score?.[1]|0)],ourTries=[Math.max(0,essais?.[0]|0),Math.max(0,essais?.[1]|0)];
  const notre={id:own.id,home:{...club(own.homeId),score:ours[0],essais:ourTries[0]},away:{...club(own.awayId),score:ours[1],essais:ourTries[1]},minute:m,fini:fini===true};
  let faits=[];
  try{faits=faitsDuJour(s,c,own,W,m,fini,deroule);}catch{faits=[];}
  return {minute:m,matchs,classement,competitionId:c.competitionId,phase:c.phase,...tour(s,own),notre,faits};
 }
 return {
  project(){return null;},validate(){return true;},execute(){throw Error('Multiplex : aucune commande.');},installHooks(){return true;},
  prepare,official,persist,completer,journee,preparing(){return preparing;},
  // Essais et mesures : interrupteur (référence « sans multiplex ») et compteurs.
  setEnabled(value){if(typeof value!=='boolean')throw Error('Multiplex : drapeau invalide.');enabled=value;if(!value)cache=null;},
  counters(){return {...counters,cached:cache?cache.matchs.size:0};}
 };
}
module.exports={files,commands,factory};
