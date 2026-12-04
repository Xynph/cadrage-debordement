'use strict';
// World Rugby law 3.13–3.20 and the August 2025 uncontested-scrum matrix.
// Opt-in per fixture: saved version-seven fixtures retain their prior behavior.
function frontRowRules(l){return revisedRules(l)&&l.frontRowVersion===1}
function registerFrontExclusion(l,side,id,slot,kind,until){
 const sh=l.sheets[side],e={id,slot,kind,until,closed:false};
 sh.front.exclusions.push(e);sh.on[slot]=null;
 if(kind==='yellow'&&!sh.bench.includes(id))sh.bench.push(id);
 const red=sh.redCards.find(c=>c.id===id);if(red)red.frontCase=sh.front.exclusions.length-1;
}
function frontLocked(l,side,id){
 const f=l.sheets[side].front;
 return f.held.some(h=>h.id===id&&(h.mode==='carence'&&f.uncontested||frontCaseActive(l,f.exclusions[h.caseIndex],'yellow')));
}
function frontCaseActive(l,e,kind=null){return !!e&&(!kind||e.kind===kind)&&!e.closed&&(e.until===null||e.until>l.minute)}
function frontAvailable(l,side,id){const sh=l.sheets[side],p=matchPlayer(l,side,id);return p&&!p.injury&&!(typeof hiaBlocked==='function'&&hiaBlocked(l,side,id))&&!sh.sentOff.includes(id)&&!sh.cards.some(c=>c.id===id&&c.until>l.minute)}
function frontEmergencyAllowed(l,side,slot,reason='tactical',credit=false){
 if(!frontRowRules(l)||slot<0||slot>=3)return false;
 const sh=l.sheets[side],out=sh.on[slot],medical=['blessure','commotion','saignement','hia'].includes(reason);
 // Une place vide reste réservée au carton. Un couvreur déjà en jeu peut lui-même partir en soins.
 if(!out&&(!replacementRed(l,side,slot)||sh.front.exclusions.some(e=>e.slot===slot&&frontCaseActive(l,e))))return false;
 if(!medical&&out&&frontAvailable(l,side,out)&&slotEligible(matchPlayer(l,side,out),slot))return false;
 // Les deux autres spécialistes tiennent leur propre poste. Un spécialiste aligné derrière eux reste apte.
 if(sh.on.slice(3).some(id=>id&&frontAvailable(l,side,id)&&slotEligible(matchPlayer(l,side,id),slot)))return false;
 return !sh.bench.some(id=>slotEligible(matchPlayer(l,side,id),slot)&&legalChange(l,side,slot,id,reason,credit));
}
// L'indice du premier événement distingue aussi les mouvements faits dans la même minute.
// En cas de choix du manager, le journal garde la trace du premier entrant filmé.
function recordUncontestedSlot(l,side,slot,id,sub=l.subs.at(-1)){
 if(!bancRules(l)||!frontRowRules(l)||slot>=3)return;
 if(slotEligible(matchPlayer(l,side,id),slot)){
  const sh=l.sheets[side];
  if(sh.front.uncontested&&l.subs.some(s=>s.side===side&&s.uncontestedSlot===slot)&&
     [0,1,2].every(i=>(i===slot||frontAvailable(l,side,sh.on[i]))&&slotEligible(matchPlayer(l,side,sh.on[i]),i)))sh.front.uncontested=false;
  return;
 }
 sub.uncontestedSlot=slot;
 (sub.uncontestedEntries??=[]).push({id,event:l.events.length});
}
function frontTarget(l,side){
 const sh=l.sheets[side];
 const yellows=sh.cards.filter(c=>c.until>l.minute).length,reds=sh.redCards.filter(c=>c.until===null||c.until>l.minute).length;
 return 15-yellows-reds-(sh.front.uncontested&&frontCardReduction(l,sh.front)?1:0);
}
// Banc v1 : seul un carton encore en cours (jaune non purgé, rouge) retire un joueur de plus en cas de carence.
function frontCardReduction(l,f){return bancRules(l)?f.exclusions.some(e=>e.kind!=='yellow'||!e.closed):f.exclusions.length>0}
function recordFrontMove(l,side,out,incoming,reason){
 const sh=l.sheets[side],returning=sh.used.includes(incoming);
 if(!returning)sh.used.push(incoming);sh.subs++;
 l.subs.push({minute:l.minute,side,out,in:incoming,reason,returning});
}
function matchQuotaAllows(l,side,out,incoming,target=-1){return typeof CDWorldJapanQuota==='undefined'||CDWorldJapanQuota.matchChange(S,l,side,out,incoming,target);}
function frontDonor(l,side,incoming=null,target=-1){
 const sh=l.sheets[side];
 return sh.on.map((id,slot)=>({id,slot,p:matchPlayer(l,side,id)})).filter(x=>x.slot>=3&&x.p&&frontAvailable(l,side,x.id)&&matchQuotaAllows(l,side,x.id,incoming,target)).sort((a,b)=>fitScore(a.p)-fitScore(b.p))[0];
}
function frontRed(l,side,e){return l.sheets[side].redCards.find(c=>c.id===e.id&&c.slot===e.slot)}
// Retrouver la sortie désignée, même si un incident a changé le spécialiste entre-temps.
function frontNomineeReplaced(l,side,e,specialist){
 const moves=l.subs,start=e.until-10;
 for(let i=moves.length-1;i>=0;i--){
  const m=moves[i];
  if(m.minute<start)break;
  if(m.side!==side||m.minute>e.until||m.in!==specialist)continue;
  if(m.reason==='frontcover')return moves.slice(i+1).some(r=>r.side===side&&r.in===m.out&&r.minute<=e.until&&
   ['replacement','tactical','blessure','commotion','saignement','hia','red20'].includes(r.reason));
  specialist=m.out;
 }
 return false;
}
// A later card at the same position can recall the first nominated player.
function recalledFrontDonor(l,side,e,id){
 if(e?.kind!=='yellow'||!Array.isArray(l.subs))return false;
 const subs=l.subs,recall=subs.findLastIndex(s=>s?.side===side&&s.in===id);
 if(recall<0||subs[recall].reason!=='frontcover')return false;
 const cases=l.sheets[side].front.exclusions;
 // A player taken off for uncontested scrums may come straight back as the specialist.
 const start=e.until-10,recallMinute=subs[recall].minute;
 if(recallMinute<start||recallMinute>e.until)return false;
 if(subs[recall].out===e.id)return true;
 return cases.slice(cases.indexOf(e)+1).some(c=>{
  if(c?.slot!==e.slot)return false;
  const cardMinute=c.kind==='red'?recallMinute:c.until-(c.kind==='yellow'?10:20);
  return cardMinute>=start&&cardMinute<=recallMinute&&
   subs.slice(0,recall).some(s=>s?.side===side&&s.reason==='frontcover'&&s.out===id&&s.in===c.id&&s.minute>=start&&s.minute<=cardMinute);
 });
}
function reconcileFrontRow(l,side,prepare=false){
 const sh=l.sheets[side],f=sh.front,banc=bancRules(l);
 // A returning suspended specialist may replace the temporary specialist. The
 // nominated player then returns separately; neither return is a tactical re-entry.
 for(const e of f.exclusions){
  if(e.kind!=='yellow'||e.closed||e.until>l.minute)continue;
  e.closed=true;
  if(!sh.bench.includes(e.id)||!frontAvailable(l,side,e.id))continue;
  const cover=sh.on[e.slot];
  if(cover){
   sh.bench.push(cover);recordFrontMove(l,side,cover,e.id,'frontreturn');
   const slot=e.releaseSlot;
   if(banc&&sh.on[slot]===null&&!f.held.some(h=>h.slot===slot)&&!sh.redCards.some(c=>c.slot===slot&&!c.filled)){
    // Another yellow can return first and send this case's specialist back to the bench.
    const recall=l.subs.findLast(s=>s.side===side&&s.reason==='frontcover'&&s.out===e.id&&s.minute>=e.until-10);
    // Si le joueur désigné a déjà remplacé un coéquipier, le spécialiste occupe sa place libérée.
    const id=recalledFrontDonor(l,side,e,cover)?cover:recall?.in||e.carenceReturnId||(frontNomineeReplaced(l,side,e,cover)?cover:null);
    if(id!==e.id&&sh.bench.includes(id)&&!f.held.some(h=>h.id===id)&&slotEligible(matchPlayer(l,side,id),slot))
     f.held.push({id,slot,caseIndex:f.exclusions.indexOf(e),mode:'cover'});
   }
  }
  sh.on[e.slot]=e.id;sh.bench=sh.bench.filter(id=>id!==e.id);
  if(!slotEligible(matchPlayer(l,side,e.id),e.slot)){
   const entry=cover?l.subs.at(-1):l.subs.findLast(s=>s.side===side&&s.uncontestedSlot===e.slot&&s.in===e.id);
   if(entry)recordUncontestedSlot(l,side,e.slot,e.id,entry);
  }
  addEvent(l,`${matchPlayer(l,side,e.id).name} revient en première ligne après son exclusion temporaire.`,'card');
 }
 if(prepare)f.prepared=true;
 if(!f.prepared)return;
 for(let slot=0;slot<3;slot++){
  if(sh.on[slot]&&frontAvailable(l,side,sh.on[slot])&&slotEligible(matchPlayer(l,side,sh.on[slot]),slot))continue;
  // Le poste simulé est déjà occupé. Relever son occupant par un changement autorisé conserve les 23.
  if(banc&&sh.on[slot]&&l.subs.some(s=>s.side===side&&s.uncontestedSlot===slot&&s.in===sh.on[slot])){
   const specialist=eligibleChanges(l,side,slot).find(p=>slotEligible(p,slot));
   if(specialist)makeSub(l,side,slot,specialist.id);
   continue;
  }
  const red=sh.redCards.find(c=>c.slot===slot&&!c.filled&&c.until!==null&&c.until<=l.minute);
  const candidate=sh.bench.map(id=>matchPlayer(l,side,id)).filter(p=>p&&frontAvailable(l,side,p.id)&&slotEligible(p,slot)&&(red?matchQuotaAllows(l,side,null,p.id,slot):frontDonor(l,side,p.id,slot))).sort((a,b)=>fitScore(b)-fitScore(a))[0];
  if(!candidate)continue;
  // The extra player removed for uncontested scrums has already vacated a place.
  // If that player now covers the front row, their own place is the release slot.
  const carence=banc&&f.held.find(h=>h.id===candidate.id&&h.mode==='carence');
  if(carence&&matchQuotaAllows(l,side,null,candidate.id,slot)){
   const e=red?f.exclusions[red.frontCase]:f.exclusions.findLast(e=>e.slot===slot&&!e.closed);
   if(e){
    e.releaseSlot=carence.slot;f.held=f.held.filter(h=>h!==carence);
    sh.bench=sh.bench.filter(id=>id!==candidate.id);sh.on[slot]=candidate.id;
    recordFrontMove(l,side,e.id,candidate.id,'frontcover');
    addEvent(l,`${candidate.name} revient en première ligne pour disputer les mêlées.`,'sub');
    continue;
   }
  }
  // An expired red may be filled directly, without sacrificing another player.
  if(red){sh.on[slot]=candidate.id;sh.bench=sh.bench.filter(id=>id!==candidate.id);red.filled=true;recordFrontMove(l,side,red.id,candidate.id,'red20');addEvent(l,`${candidate.name} entre après les vingt minutes d’exclusion collective et permet de disputer les mêlées.`,'sub');continue}
  const donor=frontDonor(l,side,candidate.id,slot);if(!donor)continue;
  const caseIndex=f.exclusions.map((e,i)=>({e,i})).filter(x=>x.e.slot===slot&&!x.e.closed).at(-1)?.i;
  if(caseIndex===undefined)continue;
  // Choix du manager (native/engine/incidents-match.cjs) : joueurs qui pourraient sortir à la place du choix du staff.
  const incidents=typeof matchIncidents==='function'?matchIncidents():null,sortants=incidents?.sortants(l,side,candidate.id,slot);
  sh.on[donor.slot]=null;sh.bench=sh.bench.filter(id=>id!==candidate.id);sh.bench.push(donor.id);sh.on[slot]=candidate.id;
  if(banc)f.held=f.held.filter(h=>h.id!==candidate.id);
  f.exclusions[caseIndex].releaseSlot=donor.slot;f.held.push({id:donor.id,slot:donor.slot,caseIndex,mode:'cover'});
  recordFrontMove(l,side,donor.id,candidate.id,'frontcover');
  addEvent(l,`${S.clubs[l.pair[side]].abbr} · ${candidate.name} entre au poste de ${POS[slot].toLowerCase()}. Le staff fait sortir ${donor.p.name} pour conserver une première ligne qualifiée, sans rétablir l’effectif.`,'sub');
  incidents?.frontCover(l,side,slot,donor.id,candidate.id,sortants);
 }
 const uncontested=[0,1,2].some(slot=>!sh.on[slot]||!frontAvailable(l,side,sh.on[slot])||!slotEligible(matchPlayer(l,side,sh.on[slot]),slot));
 if(uncontested!==f.uncontested){
  const carence=!banc||frontCardReduction(l,f)?'carence en première ligne. Les mêlées deviennent non disputées ; la réduction supplémentaire d’effectif s’applique.':'carence en première ligne. Les mêlées deviennent non disputées.';
  addEvent(l,`${S.clubs[l.pair[side]].abbr} : ${uncontested?carence:'une première ligne qualifiée est disponible. Les mêlées peuvent de nouveau être disputées.'}`,'card');
 }
 f.uncontested=uncontested;
 const target=frontTarget(l,side);
 // The nominated player may already have returned as an ordinary replacement
 // following a permanent exclusion. Fill the actual vacant position, rather
 // than assuming that the same nominated player is still waiting on the bench.
 for(const red of sh.redCards.filter(c=>c.slot<3&&!c.filled&&c.until!==null&&c.until<=l.minute)){
  if(activePlayers(l,side).length>=target)break;
  const source=f.exclusions[red.frontCase],vacancies=[source.releaseSlot,...sh.on.map((id,i)=>id===null?i:null)].filter((slot,i,a)=>
   Number.isInteger(slot)&&sh.on[slot]===null&&a.indexOf(slot)===i&&
   !(banc&&sh.redCards.some(c=>c.slot===slot&&slot>=3&&!c.filled))&&
   !f.held.some(h=>h.slot===slot&&frontCaseActive(l,f.exclusions[h.caseIndex],'yellow')));
  for(const slot of vacancies){
   const candidate=sh.bench.map(id=>matchPlayer(l,side,id)).filter(p=>p&&frontAvailable(l,side,p.id)&&slotEligible(p,slot)&&!f.held.some(h=>h.id===p.id&&frontCaseActive(l,f.exclusions[h.caseIndex],'yellow'))&&matchQuotaAllows(l,side,null,p.id,slot)).sort((a,b)=>fitScore(b)-fitScore(a))[0];
   if(!candidate)continue;
   sh.on[slot]=candidate.id;sh.bench=sh.bench.filter(id=>id!==candidate.id);f.held=f.held.filter(h=>h.slot!==slot&&h.id!==candidate.id);red.filled=true;
   recordFrontMove(l,side,red.id,candidate.id,'red20');addEvent(l,`${candidate.name} entre après les vingt minutes d’exclusion collective. Le joueur exclu ne revient pas.`,'sub');break;
  }
 }
 // Restore only the places made available by the end of a suspension or the
 // removal of the uncontested-scrum deduction. Never restore the sent-off player.
 for(const h of [...f.held]){
  if(activePlayers(l,side).length>=target)break;
  const e=f.exclusions[h.caseIndex],red=frontRed(l,side,e);
  if(sh.on[h.slot]||!sh.bench.includes(h.id)||!frontAvailable(l,side,h.id)||frontCaseActive(l,e,'yellow'))continue;
  const redReady=red&&!red.filled&&red.until!==null&&red.until<=l.minute;
  if(h.mode==='cover'&&e.kind!=='yellow'&&!redReady)continue;
  // Banc v1 : plus aucun carton en cours, la carence ne retire plus de joueur ; le sorti pour carence revient.
  if(h.mode==='carence'&&f.uncontested&&(!banc||frontCardReduction(l,f))&&!redReady)continue;
  if(!matchQuotaAllows(l,side,null,h.id,h.slot))continue;
  sh.bench=sh.bench.filter(id=>id!==h.id);sh.on[h.slot]=h.id;f.held=f.held.filter(x=>x!==h);
  if(redReady)red.filled=true;
  recordFrontMove(l,side,e.id,h.id,redReady?'red20':'frontrelease');
  addEvent(l,`${matchPlayer(l,side,h.id).name} revient après l’ajustement de première ligne${redReady?' et la fin des vingt minutes d’exclusion collective':''}.`,'sub');
 }
 while(activePlayers(l,side).length>target){
  const donor=frontDonor(l,side);if(!donor)break;
  const caseIndex=f.exclusions.length-1;
  sh.on[donor.slot]=null;sh.bench.push(donor.id);f.held.push({id:donor.id,slot:donor.slot,caseIndex,mode:'carence'});
  addEvent(l,`${donor.p.name} doit également sortir en raison de la carence. ${S.clubs[l.pair[side]].abbr} joue à ${activePlayers(l,side).length}.`,'card');
 }
}
function resolveFrontExpiries(l,side){
 const f=l.sheets[side].front;
 if(f.exclusions.some(e=>e.until!==null&&e.until<=l.minute&&(!e.closed&&e.kind==='yellow'||e.kind==='red20'&&!frontRed(l,side,e)?.filled)))reconcileFrontRow(l,side);
}
function uncontestedParticipants(l,side){
 const active=activePlayers(l,side);
 if(active.length<8)return [];
 return [...active].sort((a,b)=>(a.fam<=1?0:a.fam<=3?1:2)-(b.fam<=1?0:b.fam<=3?1:2)).slice(0,8).map(p=>p.id);
}
function prepareFrontRows(l){for(let side=0;side<2;side++)reconcileFrontRow(l,side,true)}
function frontRowPanel(l,side){
 const sh=l.sheets[side],f=sh.front;
 return `<div class="notice"><strong>${activePlayers(l,side).length} joueurs sur le terrain</strong> · ${f.uncontested?'Mêlées non disputées':'Mêlées disputées si les spécialistes sont disponibles'}.${f.held.length?'<br>'+f.held.map(h=>`${matchPlayer(l,side,h.id)?.name||'Un joueur'} : ${h.mode==='cover'?'sortie pour l’entrée d’un spécialiste':'sortie supplémentaire pour carence'}.`).join('<br>'):''}</div><p class="help">À la prochaine mêlée, le staff organise automatiquement l’entrée d’un spécialiste et désigne le joueur à sortir. Le joueur désigné peut revenir quand les conditions du carton le permettent.</p>`;
}
