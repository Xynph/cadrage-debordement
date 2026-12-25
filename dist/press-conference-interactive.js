'use strict';
// Additive V60 interactive press conference, leaves legacy V60 state intact.
(function(root){
const bank=root.CDPressQuestionBank;
if(!bank)return;
let pending=null,answers=[];
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const current=()=>typeof S==='undefined'?null:S;
function snapshot(s){const v=s.pressConference;return v&&Array.isArray(v.history)?v:{version:1,history:[]};}
const weekOf=s=>s.franceMode?.version===1?s.franceMode.week:s.round;
function validate(s){
if(!s.pressConference)return true;
const v=s.pressConference;if(v.version!==1||!Array.isArray(v.history)||v.history.length>500)throw Error('Historique de presse invalide');
for(const h of v.history)if(!h||!bank.questions.some(q=>q.id===h.id)||!Number.isInteger(h.season)||!Number.isInteger(h.week)||!['r0','r1','r2','r3','r4'].includes(h.answerId))throw Error('Choix de presse invalide');
return true;
}
// Contexte sportif d'une conférence : série de deux défaites (slump) ou de deux victoires (run) en cours, derby fourni
// par l'appelant (le moteur natif connaît la rivalité). Calculé sur les deux derniers résultats du club.
function situation(s,extra){
const out={slump:false,run:false,derby:!!(extra&&extra.derby)};
const results=Array.isArray(s?.history)?s.history.filter(m=>m&&Array.isArray(m.pair)&&m.pair.length===2&&m.pair.includes(s.club)&&Array.isArray(m.score)&&m.score.length===2&&m.score.every(Number.isFinite)):[];
const last=results.slice(-2).map(m=>{const i=m.pair.indexOf(s.club),mine=m.score[i],theirs=m.score[1-i];return mine>theirs?1:mine<theirs?-1:0;});
if(last.length===2){out.slump=last.every(r=>r===-1);out.run=last.every(r=>r===1);}
return out;
}
// Une question de la banque n'est posée que si sa situation est vraie (carrière Monde) : résultat, domicile ou extérieur,
// série, classement, blessés, moment de la saison. Les questions qui supposent un fait que le jeu ne connaît pas (carton,
// propos de l'adversaire, offre reçue...) ne sont plus tirées ; leurs identifiants restent lus dans les sauvegardes.
// Clé la plus précise d'abord : identifiant, puis sujet (« theme-n »), puis thème. false : jamais posée.
const RULES={
 'avant_match':f=>!f.apres&&!f.ended,'phase_finale':f=>f.knockout,
 'victoire':f=>f.gap>0,'victoire-0':f=>f.gap>0&&!f.home,'victoire-0-2':f=>f.gap>0&&f.gap<=7&&!f.home,
 'victoire-1':f=>f.gap>0&&f.gap<=7,'victoire-1-0':f=>f.gap>0,'victoire-1-2':false,'victoire-2':f=>f.gap>0&&f.bonus,
 'victoire-3':false,'victoire-3-0':f=>f.gap>0,'victoire-4':f=>f.gap>0&&f.favorite,'victoire-4-3':false,
 'defaite':f=>f.gap<0,'defaite-0':f=>f.gap<0&&f.home,'defaite-1':f=>f.gap<=-15,'defaite-1-0':f=>f.gap<=-8,'defaite-1-1':f=>f.gap<=-8,'defaite-1-2':false,
 'defaite-2':f=>f.gap<0&&f.gap>=-7,'defaite-2-1':false,'defaite-3':f=>f.gap<0&&f.against>=25,'defaite-4':f=>f.gap<0&&f.scored<=15,
 'crise':f=>!f.ended&&(f.run<=-3||f.trust<40),'crise-0':f=>f.run<=-3,'crise-1-1':false,'crise-2':f=>f.trust<35,'crise-3':false,'crise-4':f=>!f.ended&&f.trust<40,
 'serie':f=>f.run>=3,'serie-1':f=>f.run>=3&&f.rank===1,'serie-1-3':false,'serie-2-3':f=>f.run>=3&&f.rank>2,'serie-4-3':f=>f.run>=3&&f.rank>0&&f.rank<=3,
 'attaque':f=>!f.ended,'attaque-0-1':false,'attaque-1-2':false,'attaque-2-1':false,'attaque-4-1':false,
 'defense':f=>!f.ended,'defense-1-1':false,'defense-1-3':false,'defense-3-1':false,
 'discipline':f=>!f.ended,'discipline-0-3':false,'discipline-1-1':false,'discipline-3-1':false,'discipline-3-3':false,
 'rotation':f=>!f.ended,'rotation-2':f=>f.nextAway,'rotation-3-1':false,'rotation-4':false,
 'vestiaire':f=>!f.ended,'vestiaire-2':f=>!f.ended&&f.recruits,'vestiaire-3-3':false,'vestiaire-4':f=>!f.ended&&f.gap<0,'vestiaire-4-1':f=>!f.ended&&f.gap<=-15,
 'blessures':f=>!f.ended&&f.injured,'blessures-2-1':f=>!f.ended,'blessures-2-2':f=>!f.ended,'blessures-4-0':f=>!f.ended,'blessures-4-1':f=>!f.ended,'blessures-4-3':f=>!f.ended,
 'joueurs':f=>!f.ended,'joueurs-1':false,'joueurs-2':false,'joueurs-3':false,
 'recrutement':f=>!f.ended,'recrutement-0-2':false,'recrutement-0-3':false,'recrutement-2-3':false,'recrutement-3-3':false,
 'contrats':f=>!f.ended,'contrats-0':false,'contrats-1-2':false,'contrats-2':false,'contrats-3-1':false,'contrats-3-2':false,'contrats-3-3':false,
 'direction-0-2':f=>f.hurt>=3,'direction-0-3':f=>f.late>=.4&&f.rank>f.size/2,'direction-4-1':false,'direction-4-3':false,
 'supporters-0-0':f=>f.gap<0&&f.home,'supporters-0-1':f=>f.gap<0&&f.home,'supporters-0-3':f=>f.gap<0,'supporters-1-1':false,
 'supporters-2':f=>!f.ended,'supporters-2-1':f=>!f.ended&&f.gap<0,
 'supporters-3':f=>!f.ended&&f.week<=6,'supporters-3-1':f=>f.ended||f.week<=6,'supporters-3-3':true,
 'supporters-4':f=>f.gap>0,'supporters-4-2':f=>f.gap>=15,
 'derby-2-0':false,'derby-2-1':false,'derby-2-2':false,'derby-4-2':f=>f.rank>f.size/2,
 'classement':f=>!f.ended&&f.played>=3,'classement-0':f=>!f.ended&&f.played>=3&&f.late>=.3&&f.rank<=Math.ceil(f.size*.6),
 'classement-1':f=>!f.ended&&f.played>=3&&f.rank>=f.size-3,'classement-2':f=>!f.ended&&f.played>=3&&f.rank>=2&&f.rank<=5,
 'classement-3':false,'classement-4':f=>!f.ended&&f.late>=.4,'classement-4-0':f=>f.ended||f.late>=.4,
 'calendrier':false,'calendrier-0':f=>f.nextAway,'calendrier-0-3':false,'calendrier-1-3':f=>!f.ended,'calendrier-4':f=>!f.ended&&f.late>=.65,
 'carriere-0-2':f=>f.gap>0,'carriere-0-3':false,'carriere-1':f=>!f.ended,'carriere-1-0':false,'carriere-1-3':false,
 'carriere-4':f=>f.ended||f.late>=.8,'carriere-4-1':f=>f.season===1&&(f.ended||f.late>=.8),'carriere-4-2':f=>f.season===1&&(f.ended||f.late>=.8),'carriere-4-3':f=>f.ended
};
const allowed=(f,q)=>{const key=[q.id,q.id.slice(0,q.id.lastIndexOf('-')),q.theme].find(k=>Object.prototype.hasOwnProperty.call(RULES,k));if(key===undefined)return true;const rule=RULES[key];return typeof rule==='function'?rule(f):rule;};
// Faits de la carrière Monde lus par les conditions ci-dessus ; null hors carrière Monde (aucun filtre).
function facts(s,slot){
const world=typeof CDWorldCareer!=='undefined'?CDWorldCareer:null;
if(!world?.active?.(s))return null;
const apres=slot==='apres',ended=s.phase==='ended',own=s.clubs?.[s.club]?.id??s.club,mine=id=>id===own||id===s.club;
const results=(Array.isArray(s.history)?s.history:[]).filter(m=>m&&(m.season??s.season)===s.season&&Array.isArray(m.pair)&&m.pair.includes(s.club)&&Array.isArray(m.score)).map(m=>{const i=m.pair.indexOf(s.club);return {scored:m.score[i],against:m.score[1-i],home:i===0,rival:m.pair[1-i],bonus:false};});
const fixture=ended?null:world.userFixture?.(s)??null;
if(apres&&fixture&&Array.isArray(s.live?.score)){const home=mine(fixture.homeId),i=home?0:1,tries=Array.isArray(s.live.tries)?s.live.tries:[0,0];results.push({scored:s.live.score[i],against:s.live.score[1-i],home,rival:home?fixture.awayId:fixture.homeId,bonus:tries[i]>=4&&tries[i]-tries[1-i]>=3});}
const last=results[results.length-1]??null,gap=last?last.scored-last.against:0;
let run=0;for(let i=results.length-1;i>=0&&gap&&Math.sign(results[i].scored-results[i].against)===Math.sign(gap);i--)run+=Math.sign(gap);
let rows=[];try{rows=world.ranked(s,world.leagueId(s,own))||[];}catch(e){}
const place=rows.findIndex(r=>r.id===own),maxRound=world.sizing?.(s)?.maxRound||30;
const strength=id=>{const c=s.clubs?.[id]??s.clubs?.find(x=>x?.id===id),r=(c?.players||[]).map(p=>p.rating||0).sort((a,b)=>b-a).slice(0,15);return r.length?r.reduce((a,b)=>a+b,0)/r.length:0;};
const players=s.clubs?.[s.club]?.players||[];
return {apres,ended,season:s.season,week:s.round??0,late:(s.round??0)/maxRound,trust:s.trust??50,gap,run,home:!!last?.home,scored:last?.scored??0,against:last?.against??0,bonus:!!last?.bonus,
favorite:!!last&&strength(last.rival)>=strength(s.club)+2,rank:place+1,size:rows.length,played:place<0?0:rows[place].played??0,
knockout:!apres&&!!fixture&&!['league','pool'].includes(fixture.phase),nextAway:!apres&&!!fixture&&!mine(fixture.homeId),
injured:players.some(p=>p?.injury>0),hurt:players.filter(p=>p?.injury>0).length,recruits:players.some(p=>p?.joinedSeason===s.season&&!p.academy)};
}
function chooseThemes(s){const t=['avant_match','attaque','defense','joueurs','supporters','calendrier','carriere'];
if((s.trust??50)<40)t.unshift('direction','crise');
if((s.morale??50)<45)t.unshift('vestiaire','rotation','blessures');
if((s.round??0)>19)t.unshift('classement','phase_finale');
return [...new Set(t)];}
// `count` (2 à 4) : nombre de questions fixé par la conférence native (3 au plus pour une conférence ordinaire,
// 4 pour un grand moment) ; sans lui, la cadence historique de 2 à 4 questions est conservée.
// Créneau « après-match » (slot 'apres', 18/11/2026) : conférence tenue juste après le match validé, la même semaine
// qu'une éventuelle conférence d'avant-match ; ses déclarations portent slot:'apres' dans l'historique.
const afterMatch=s=>!!s?.live?.finished&&s.worldMode?.resultConfirmed===true;
const slotOf=h=>h&&h.slot==='apres'?'apres':null;
// Rejeu d’un journal écrit avant le filtre des questions (10/12/2026) : mêmes questions qu’à l’époque.
let legacy=false;
function sansFiltre(fn){legacy=true;try{return fn();}finally{legacy=false;}}
function prepare(s,priorityThemes=[],count,slot=null,subjects=null){
if(!s||s.live&&!(slot==='apres'&&afterMatch(s)))return null;
validate(s);
const old=snapshot(s),season=s.season,week=weekOf(s);
if(slot!=='apres'&&s.pressRelations?.clubId==='club-'+s.club&&s.pressRelations.used?.some(id=>id.startsWith(season+':'+week+':')))return null;
if(old.history.some(h=>h.season===season&&h.week===week&&(h.club===undefined||h.club===s.club)&&slotOf(h)===(slot==='apres'?'apres':null)))return null;
const known=legacy?null:facts(s,slot);
return bank.pick({season,week,history:old.history,context:{...(known?{allow:q=>allowed(known,q)}:{}),themes:[...new Set([...priorityThemes,...chooseThemes(s)])],...(subjects&&typeof subjects==='object'?{subjects}:{})},count:Number.isInteger(count)&&count>=2&&count<=4?count:2+((week+season)%3),seed:s.club,region:bank.regionFor(s),seasonWeeks:s.franceMode?.version===1?34:29});
}
// Clés que la conférence modifie : seules elles sont copiées pour le retour arrière (et non les 25 Mo de la carrière).
const ROLLBACK_KEYS=['pressConference','pressRelations','pressPeople','morale','trust'];
function apply(s,selected,priorityThemes=[],count,extra){
const slot=extra&&extra.slot==='apres'?'apres':null;
if(!s||s.live&&!(slot&&afterMatch(s))||!Array.isArray(selected)||selected.length<2||selected.length>4)throw Error('Conférence invalide');
validate(s);const original=JSON.stringify(Object.fromEntries(ROLLBACK_KEYS.filter(k=>Object.prototype.hasOwnProperty.call(s,k)).map(k=>[k,s[k]]))),questions=prepare(s,priorityThemes,count,slot,extra&&extra.subjects||null);
if(!questions||questions.length!==selected.length)throw Error('Conférence déjà réalisée');
for(let i=0;i<questions.length;i++)if(!questions[i].answers.some(a=>a.id===selected[i]))throw Error('Réponse invalide');
try {
let state=s.pressRelations?JSON.parse(JSON.stringify(s.pressRelations)):root.CDPressRelations.create('club-'+s.club);
while(state.season<s.season)state=root.CDPressRelations.nextSeason(state);
state.clubId='club-'+s.club;state.week=weekOf(s);
let moraleDelta=0,trustDelta=0;const sit=situation(s,extra);
for(let i=0;i<questions.length;i++){
const q=questions[i],choice=q.answers.find(a=>a.id===selected[i]),fx=root.CDPressRelations.dialogueEffect(q.journalist,choice.tone,q.theme,s.pressPeople?.contacts?.[q.journalist.id]?.score??0,sit);
s.pressPeople=root.CDPressRelations.recordDialogue(s.pressPeople,q.journalist,{season:s.season,week:weekOf(s),club:s.club,questionId:q.id,answerId:choice.id},fx.relation);
const mod=(q.theme==='crise'||q.theme==='direction')?2:1;
state.mediaTrust=Math.max(0,Math.min(100,state.mediaTrust+fx.media*mod));
state.fanTrust=Math.max(0,Math.min(100,state.fanTrust+fx.fans*mod));
state.boardPressure=Math.max(0,Math.min(100,state.boardPressure+fx.pressure*mod));
state.morale=Math.max(0,Math.min(100,state.morale+fx.morale*mod));
moraleDelta+=fx.morale*mod;trustDelta-=fx.pressure*mod;
}
s.pressConference={version:1,history:questions.reduce((hist,q,i)=>{const next=bank.appendHistory(hist,q,s.season,weekOf(s),selected[i],s.club);if(slot)next[next.length-1].slot=slot;return next;},snapshot(s).history)};
s.pressRelations=state;s.morale=Math.max(0,Math.min(100,(s.morale??50)+moraleDelta));s.trust=Math.max(0,Math.min(100,(s.trust??50)+Math.max(-4,Math.min(1,trustDelta))));/* 22/11/2026 : les mots pèsent peu sur la confiance du conseil (+1 au plus, −4 au plus par conférence), ce sont les bilans qui la font. */
validate(s);if(typeof save==='function')save();if(typeof lastSaveError!=='undefined'&&lastSaveError)throw Error('Échec sauvegarde');
if(typeof render==='function')render();return true;
}catch(error){const old=JSON.parse(original);for(const k of ROLLBACK_KEYS){if(Object.prototype.hasOwnProperty.call(old,k))s[k]=old[k];else delete s[k];}throw error;}
}
function view(){const s=current();if(!s||!root.managerOffice)return '';if(!pending||pending.season!==s.season||pending.week!==s.round||pending.club!==s.club){pending={season:s.season,week:s.round,club:s.club,questions:prepare(s)};answers=[];}
const qs=pending.questions;if(!qs)return '<section class="card"><h3>Conférence interactive</h3><p>Conférence déjà tenue cette semaine ou rencontre en cours.</p></section>';
return '<section class="card" id="cd-v60-rich"><h3>Conférence de presse interactive</h3><p>Dialogues et personnalités de simulation : journalistes référencés ou personnages fictifs, sans citation réelle.</p><p>'+qs.length+' questions. Choisissez une des cinq réponses pour chacune.</p>'+qs.map((q,i)=>'<fieldset><legend>'+esc(q.journalist.name)+' ('+esc(q.journalist.outlet)+') : '+esc(q.question)+'</legend>'+q.answers.map(a=>'<label style="display:block;margin:.4em 0"><input type="radio" name="v60-answer-'+i+'" value="'+esc(a.id)+'" '+(answers[i]===a.id?'checked':'')+' data-v60-answer="'+i+'"> '+esc(a.text)+'</label>').join('')+'</fieldset>').join('')+'<button type="button" data-v60-submit '+(qs.every((_,i)=>answers[i])?'':'disabled')+'>Publier mes réponses</button></section>';
}
if(!root.CDNativeHeadless&&typeof document!=='undefined'){
document.addEventListener('change',e=>{const el=e.target;if(!el||!el.hasAttribute?.('data-v60-answer'))return;answers[Number(el.getAttribute('data-v60-answer'))]=el.value;const b=document.querySelector('#cd-v60-rich [data-v60-submit]');if(b)b.disabled=!pending.questions.every((_,i)=>answers[i]);});
document.addEventListener('click',e=>{if(!e.target?.matches?.('#cd-v60-rich [data-v60-submit]'))return;try{apply(current(),answers);pending=null;answers=[];}catch(error){if(typeof toast==='function')toast(error.message);}});
}
function install(){if(typeof root.managerOffice!=='function'||root.managerOffice.__richV60)return false;const previous=root.managerOffice;const wrapped=function(){return previous()+view();};wrapped.__richV60=true;root.managerOffice=wrapped;return true;}
const api=Object.freeze({validate,prepare,apply,install,situation,sansFiltre});
root.CDV60RichPress=api;if(typeof module==='object'&&module.exports)module.exports=api;if(!root.CDNativeHeadless)install();
})(typeof globalThis==='object'?globalThis:window);
