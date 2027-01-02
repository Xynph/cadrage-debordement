'use strict';
// Structured action facts are recorded by the engine, never inferred from prose.
// Optional facts already known to the caller (no draw, no state change): why the ball left play
// or was made dead, the colour of a card, the try's origin and whether it was converted, the tackler of a carry,
// the player who takes a kick in open play (`receiver`: receiver or kicker's team-mate, at the landing point in 2D/3D).
// card : second jaune (banc v1, écrit par giveMatchCard) ; le distingue d'un rouge de 20 minutes direct.
const ACTION_CAUSES={card:['second-yellow'],touch:['carry-touch','indirect-touch','direct-touch','penalty-touch','50-22','missed-goal-touch','period-end'],ingoal:['held-up','attacking-kick-grounded','ingoal-knock-on','kick-dead','defender-grounded'],'hand-fault':['knock-on','forward-pass'],penalty:['offside','ruck','holding','obstruction','dangerous','scrum','maul','not-release','sealing']};
// Lois du jeu (dist/restarts.js, bloc LOIS) : `loi` nomme le fait, sans le déduire du texte (match 3D : gestes de l'arbitre et du botteur).
const ACTION_LOIS=['coup-franc','coup-franc-joue','essai-penalite','drop-tente','drop-rate','drop-reussi','injouable'];
const ACTION_CARDS=['yellow','red20','red'],ACTION_TRY_ORIGINS=['open','maul','scrum'];
const ACTION_KINDS=['message','carry','turnover','scrum','lineout','setpiece-win','setpiece-loss','kick','kickoff','drop22','goalLine','reception','touch','hand-fault','quick-tap','try','goal','miss','penalty','advantage','card','sub','tactic','break','end','ingoal'];
const ACTION_LABELS={message:'Jeu courant',carry:'Progression',turnover:'Récupération',scrum:'Mêlée',lineout:'Touche','setpiece-win':'Ballon conservé','setpiece-loss':'Ballon récupéré',kick:'Jeu au pied',kickoff:'Renvoi au centre',drop22:'Renvoi aux 22',goalLine:'Renvoi sur la ligne',reception:'Réception',touch:'Sortie en touche','hand-fault':'Faute de main','quick-tap':'Pénalité jouée à la main',try:'Essai',goal:'Pénalité réussie',miss:'Tir manqué',penalty:'Pénalité',advantage:'Avantage',card:'Discipline',sub:'Remplacement',tactic:'Consigne',break:'Mi-temps',end:'Fin du match',ingoal:'En-but'};
const MATCH_PLAYBACK=new WeakMap();
let pauseOnTry=false,pauseOnCard=false;
try{const prefs=JSON.parse(gameStorage.getItem('bdt-match-view'));pauseOnTry=prefs?.try===true;pauseOnCard=prefs?.card===true}catch(e){}
function actionPlayer(l,side,role='carrier'){
 const players=activePlayers(l,side),preferred=players.filter(p=>role==='kicker'?p.fam>=4:role==='receiver'?p.fam>=6:role==='defender'?p.fam>=2&&p.fam<=3:effectiveAttack(l,side)==='conquete'?p.fam<=3:p.fam>=3);
 const pool=preferred.length?preferred:players;return pool.length?pool[(l.minute+side)%pool.length]:null;
}
// Plaqueur d'un temps de jeu (fait `tackler` du journal) : choisi sans tirage, d'après l'état du match.
// Couloir défensif de chaque poste (slot 0 = n° 1) en largeur (0 à 70), celui où court le porteur
// (même table), le gain (court : un avant au contact ; de 10 à 21 m : le couloir, l'arrière garde la
// profondeur ; franchissement de 22 m et plus : la couverture, l'arrière d'abord), les troisièmes
// lignes (plus souvent au plaquage), le demi de mêlée (moins) et la fatigue (un joueur entamé plaque moins).
const DEFENCE_LANES=[33,35,37,30,40,24,46,35,35,28,6,20,50,64,35];
function carryTackler(l,side,carrierId,gain){
 const opp=1-side,on=l.sheets[opp]?.on;if(!Array.isArray(on))return null;
 const active=new Set(activePlayers(l,opp).map(p=>p.id)),at=l.sheets[side].on.indexOf(carrierId),lane=DEFENCE_LANES[at]??35;
 let best=null,score=Infinity;
 on.forEach((id,slot)=>{
  if(id==null||!active.has(id)||slot>14)return;
  const forward=slot<8,condition=Number(matchPlayer(l,opp,id)?.condition);
  let s=Math.abs(DEFENCE_LANES[slot]-lane);
  if(gain>=22)s+=slot===14?-40:slot===10||slot===13?-8:60; // couverture même sans arrière sur le terrain (carton, sortie)
  else if(gain>=10)s+=slot===14?12:forward?4:0;
  else s+=forward?0:60; // gain court : toujours un avant (les ailiers portent plus depuis les essais réalistes : écart de couloir jusqu'à 40)
  if(slot===5||slot===6)s-=3;else if(slot===8)s+=6;
  if(Number.isFinite(condition))s+=Math.max(0,100-condition)*.2;
  if(s<score){score=s;best=id}
 });
 return best;
}
function actionName(l,side,role){return actionPlayer(l,side,role)?.name||S.clubs[l.pair[side]].abbr}

// Consignes individuelles (docs/consignes-individuelles-20261116.md) : le manager désigne son buteur, un
// buteur de secours, son lanceur en touche et son joueur au pied d'occupation (S.playerRoles). Sans
// désignation, le staff choisit le meilleur à chaque rôle, comme les clubs de l'IA : c'est le calcul
// d'avant, à l'identique. Les désignations sont copiées au coup d'envoi (l.playerRoles) pour les rencontres
// créées avec `playerRolesVersion` ; un match commencé avant garde ses règles. Aucun tirage : la suite des
// tirages ne change pas, seules les probabilités et les distances suivent le joueur choisi.
let PLAYER_ROLES_RULES=1;
const PLAYER_ROLES={buteur:['Buteur','goal'],secours:['Buteur de secours','goal'],lanceur:['Lanceur en touche','lineout'],pied:['Jeu au pied d’occupation','kick']};
// Coefficients de jeu (non mesurés, ordres de grandeur) : touche gagnée par point de « touche » d'écart avec
// le talonneur en jeu, malus d'un lanceur qui n'est pas talonneur, mètres par point de « jeu au pied ».
const PLAYER_ROLE_COEFS={lancer:.004,nonTalonneur:.05,pied:.25};
function playerRolesRules(l){return l.playerRolesVersion===1&&Array.isArray(l.playerRoles)}
// Désignations valides pour une feuille : seulement des joueurs de la feuille (titulaires et remplaçants).
function sanitizePlayerRoles(roles,ids){
 const out={},known=new Set((ids||[]).filter(Boolean));
 if(!roles||typeof roles!=='object')return out;
 for(const key of Object.keys(PLAYER_ROLES)){const id=roles[key];if(typeof id==='string'&&known.has(id))out[key]=id}
 if(out.secours&&out.secours===out.buteur)delete out.secours;
 return out;
}
function initializePlayerRoles(l){
 if(!PLAYER_ROLES_RULES)return;
 l.playerRolesVersion=1;
 l.playerRoles=l.pair.map((ci,side)=>ci===S.club?sanitizePlayerRoles(S.playerRoles,[...l.sheets[side].on,...l.sheets[side].bench]):{});
}
function designatedPlayer(l,side,role){
 if(!playerRolesRules(l))return null;const id=l.playerRoles[side]?.[role];if(!id)return null;
 return activePlayers(l,side).find(p=>p.id===id)||null;
}
// Choix du staff : meilleur buteur en jeu (calcul d'origine), talonneur en jeu au lancer, meilleur
// botteur parmi les arrières au jeu au pied.
function staffRolePlayer(l,side,role){
 const on=activePlayers(l,side);
 // Jugement du staff (docs/jugement-staff-20261116.md) : le staff classe les joueurs d'après sa perception.
 if(staffJudgementRules(l)&&(role==='buteur'||role==='secours'))return judgedBest(l,side,on,'goal');
 if(staffJudgementRules(l)&&role==='pied')return judgedBest(l,side,on.filter(p=>p.fam>=4),'kick');
 if(role==='buteur'||role==='secours')return chooseScorer(S.clubs[l.pair[side]],on.map(p=>p.id),l);
 if(role==='lanceur'){const id=l.sheets[side].on[1];return on.find(p=>p.id===id&&p.fam===1)||[...on.filter(p=>p.fam===1)].sort((a,b)=>skill(b,'lineout',fitArrete(l))-skill(a,'lineout',fitArrete(l)))[0]||null}
 if(role==='pied')return [...on.filter(p=>p.fam>=4)].sort((a,b)=>skill(b,'kick',true)-skill(a,'kick',true))[0]||null;
 return null;
}
// Rôles en direct (fenêtre Équipe, onglet Rôles) : le manager change son buteur, son buteur de secours, son
// lanceur et son botteur pendant le match, parmi les joueurs sur le terrain. Seulement pour les rencontres à
// désignations (`playerRolesVersion`). Aucun tirage : le choix suivant du moteur lit la nouvelle désignation.
function setPlayerRoleLive(l,role,id){
 if(!playerRolesRules(l)||l.finished||l.userSide<0||!Object.hasOwn(PLAYER_ROLES,role))return false;
 const side=l.userSide,roles={...(l.playerRoles[side]||{})};
 if(id===null)delete roles[role];
 else{if(typeof id!=='string'||!activePlayers(l,side).some(p=>p.id===id))return false;roles[role]=id}
 if(roles.secours&&roles.secours===roles.buteur)delete roles.secours;
 l.playerRoles[side]=roles;
 return true;
}
function playerRolesLive(l){
 if(!playerRolesRules(l)||l.userSide<0)return null;
 const side=l.userSide,on=activePlayers(l,side),fit=fitArrete(l),slot=id=>l.sheets[side].on.indexOf(id);
 const brief=(p,k)=>p?{id:p.id,name:p.name,pos:p.pos,num:slot(p.id)+1,value:Math.round(skill(p,k,k==='lineout'?fit:true))}:null;
 const roles=Object.entries(PLAYER_ROLES).map(([id,[label,k]])=>{
  // Buteur de secours : le staff prend le meilleur après le buteur en charge (jamais le même joueur).
  const premier=id==='secours'?goalKicker(l,side):null,sansPremier=on.filter(p=>p.id!==premier?.id);
  const designe=designatedPlayer(l,side,id),staff=id!=='secours'?staffRolePlayer(l,side,id):staffJudgementRules(l)?judgedBest(l,side,sansPremier,'goal'):chooseScorer(S.clubs[l.pair[side]],sansPremier.map(p=>p.id),l);
  const pool=id==='pied'?on.filter(p=>p.fam>=4):id==='lanceur'?on.filter(p=>p.fam<=3):id==='secours'?sansPremier:on;
  const candidats=[...pool].sort((a,b)=>skill(b,k,true)-skill(a,k,true)).slice(0,5);
  if(designe&&!candidats.some(p=>p.id===designe.id))candidats.push(designe);
  return {id,label,attribut:ATTR[k]||k,designe:brief(designe,k),staff:brief(staff,k),enJeu:brief(id==='buteur'?goalKicker(l,side):designe||staff,k),candidats:candidats.map(p=>brief(p,k))};
 });
 return {roles};
}
// Buteur d'une tentative : le buteur désigné, à défaut le buteur de secours, à défaut le choix du staff.
function goalKicker(l,side){return designatedPlayer(l,side,'buteur')||designatedPlayer(l,side,'secours')||staffRolePlayer(l,side,'buteur')}
// Écart de réussite en touche dû au lanceur désigné (0 sans désignation : calcul d'avant).
function lineoutThrowEdge(l,side){
 const thrower=designatedPlayer(l,side,'lanceur');if(!thrower)return 0;
 const ref=staffRolePlayer(l,side,'lanceur');if(!ref||ref.id===thrower.id)return 0;
 const diff=(skill(thrower,'lineout',fitArrete(l))-skill(ref,'lineout',fitArrete(l)))*PLAYER_ROLE_COEFS.lancer;
 return thrower.fam===1?diff:Math.min(0,diff)-PLAYER_ROLE_COEFS.nonTalonneur;
}
// Mètres gagnés ou perdus au pied d'occupation par le botteur désigné (0 sans désignation).
function occupationKickEdge(l,side){
 // Jugement du staff : l'écart se mesure au meilleur botteur réel des arrières, que le staff ne voit qu'à
 // travers sa perception (jamais de gain sur le meilleur réel).
 if(staffJudgementRules(l)){
  const kicker=designatedPlayer(l,side,'pied')||staffRolePlayer(l,side,'pied');if(!kicker)return 0;
  const best=[...activePlayers(l,side).filter(p=>p.fam>=4)].sort((a,b)=>skill(b,'kick',true)-skill(a,'kick',true))[0];
  return best&&best.id!==kicker.id?Math.min(0,skill(kicker,'kick',true)-skill(best,'kick',true))*PLAYER_ROLE_COEFS.pied:0;
 }
 const kicker=designatedPlayer(l,side,'pied');if(!kicker)return 0;
 const ref=staffRolePlayer(l,side,'pied');if(!ref||ref.id===kicker.id)return 0;
 return (skill(kicker,'kick',true)-skill(ref,'kick',true))*PLAYER_ROLE_COEFS.pied;
}
function occupationKicker(l,side){return designatedPlayer(l,side,'pied')||(staffJudgementRules(l)?staffRolePlayer(l,side,'pied'):null)||actionPlayer(l,side,'kicker')}
// Désignations du manager hors match (null : rendre le rôle au staff). Refus : rôle inconnu, joueur hors effectif.
function setPlayerRoles(roles){
 if(!roles||typeof roles!=='object'||Array.isArray(roles))return false;
 const own=club(),next={...(S.playerRoles||{})};
 for(const [key,id] of Object.entries(roles)){
  if(!Object.hasOwn(PLAYER_ROLES,key))return false;
  if(id===null){delete next[key];continue}
  if(typeof id!=='string'||!own.players.some(p=>p.id===id))return false;
  next[key]=id;
 }
 if(next.secours&&next.secours===next.buteur)delete next.secours;
 for(const key of Object.keys(next))if(!own.players.some(p=>p.id===next[key]))delete next[key];
 if(Object.keys(next).length)S.playerRoles=next;else delete S.playerRoles;
 return true;
}
// Jugement du staff, sang-froid et confiance (docs/jugement-staff-20261116.md, décision de Léo du 16/11/2026,
// façon Football Manager) : le staff choisit d'après SA perception des joueurs, pas d'après les vraies
// valeurs. Erreur d'estimation fixe pour chaque couple (membre du staff, joueur, attribut), tirée d'une
// empreinte et non d'un tirage : elle ne change ni d'un match à l'autre ni la suite des tirages, et elle
// diminue avec le niveau du membre concerné (entraîneur des arrières pour le but et le jeu au pied,
// entraîneur des avants pour la touche, à défaut l'adjoint puis l'entraîneur principal). Les clubs de l'IA
// suivent la même règle avec leur propre staff. Règles copiées au coup d'envoi (`staffJudgementVersion`) :
// un match commencé avant garde les siennes.
let STAFF_JUDGEMENT_RULES=1;
// Réglages de jeu (ordres de grandeur, mesurés IA contre IA : voir le document de conception).
const STAFF_JUDGEMENT={
 niveau:{min:45,max:85,defaut:60},
 // Amplitude de l'erreur (points d'attribut) au niveau minimal et au niveau maximal du staff.
 erreur:{faible:10,fort:1.5},
 // Sang-froid (trait caché « grands matchs », 41-80 dans la base, médiane 61) : effet par point d'écart à
 // la médiane sur la réussite au but et en touche dans les moments décisifs ; poids dans le jugement du
 // staff (part des tirs qui tombent dans un moment décisif) ; le staff de l'IA connaît ses joueurs avec
 // une erreur doublée.
 sangFroid:{neutre:61,but:.008,touche:.003,choix:.15,erreurIA:2},
 // Moment décisif : à partir de la 70e minute, au plus 7 points d'écart (un essai transformé).
 decisif:{minute:70,ecart:7},
 // Confiance du buteur (points, bornés) : après chaque tir, elle bouge de la surprise (réussite : gain ×
 // (1 − chance), échec : perte × chance), plus fort dans un moment décisif ; elle revient vers 0 à chaque
 // match du club ; effet par point sur la réussite ; poids dans le jugement du staff (en points de « But »).
 // Un buteur qui réussit ce qu'on attend de lui reste en moyenne à 0.
 confiance:{borne:20,ecart:6,ecartDecisif:10,retour:.75,but:.002,jugement:1/3},
 // Révélation du sang-froid : observations nécessaires et largeur de la fourchette affichée.
 revelation:{paliers:[2,5,10],largeurs:[11,9,5],rapport:3},
 // Composition (avis du staff, 17/11/2026, docs/jugement-staff-20261116.md § Lot 3). Un staff sous `seuil` a un
 // penchant stable (tiré de l'identité du membre) : l'expérience (âge) ou la forme récente (notes de match).
 // Poids en points de note au poste au niveau minimal, nul à `seuil` ; ×`adversaire` pour l'expérience avant un
 // derby ou contre plus fort. Le staff apprend à connaître un joueur : erreur et penchant diminuent de
 // `apprentissage` par match joué (au moins `minutes`) sous ses ordres, jusqu'à `plancher`. Avis affiché :
 // au plus `max` conseils, écart perçu d'au moins `ecart` points, fraîcheur citée à `fraicheur` points de condition,
 // jamais un joueur sous `formeMin` % de condition (décision du 02/12/2026), ni un joueur sous `frais` % à la place d'un
 // titulaire frais (`frais` : aussi la condition minimale d'un remplaçant proposé par le conseil de fatigue).
 composition:{seuil:70,penchant:7,penchants:['experience','forme'],adversaire:1.5,apprentissage:.06,plancher:.4,minutes:20,
  avis:{max:4,ecart:1.5,fraicheur:10,forme:6.5,formeBasse:5.8,formeMin:70,frais:75}}
};
const SJ_SPECIALITES={avants:/avant|melee|scrum|touche|line.?out|forward|conquete/,arrieres:/arriere|attaque|attack|back|jeu au pied|kick|trois.quarts|3\/4/};
function sjHash(x){let h=2166136261;for(const c of String(x))h=Math.imul(h^c.charCodeAt(0),16777619);return h>>>0}
function sjNorm(x){return String(x||'').normalize('NFD').replace(/[̀-ͯ]/g,'').toLowerCase()}
function staffJudgementRules(l){return l?.staffJudgementVersion===1}
// Membres du staff qui jugent pour un club : spécialiste (avants, arrières), à défaut l'adjoint, à défaut
// l'entraîneur le mieux noté. Sans carrières du staff : un jugement moyen, propre au club.
function staffJudges(clubId){
 const people=S?.staffCareer?.version===1&&Array.isArray(S.staffCareer.people)?S.staffCareer.people.flat():[];
 const coaches=people.filter(p=>p&&p.clubId===clubId&&(p.role==='coach'||p.role==='assistant')&&Number.isFinite(p.level)&&(p.contractEnd==null||p.contractEnd>=S.season));
 const best=list=>list.sort((a,b)=>b.level-a.level||(a.id<b.id?-1:a.id>b.id?1:0))[0];
 const fallback=best(coaches.filter(p=>p.role==='assistant'))||best([...coaches]);
 const brief=p=>p?{id:p.id,level:typeof CDAttributsStaff!=='undefined'?CDAttributsStaff.niveau(p,'niveau',S):p.level,name:p.name,roleLabel:p.roleLabel||null,...(typeof CDAttributsStaff!=='undefined'&&CDAttributsStaff.actif(S)?{lettre:p.level}:{})}:{id:'club:'+clubId,level:STAFF_JUDGEMENT.niveau.defaut,name:null,roleLabel:null};
 const out={};for(const [k,re] of Object.entries(SJ_SPECIALITES))out[k]=brief(best(coaches.filter(p=>re.test(sjNorm(p.roleLabel))))||fallback);
 return out;
}
function judgeFor(judges,key){return key==='lineout'||key==='scrum'?judges.avants:judges.arrieres}
function judgementAmplitude(level){const {min,max}=STAFF_JUDGEMENT.niveau,{faible,fort}=STAFF_JUDGEMENT.erreur;return clamp(fort+(faible-fort)*(max-level)/(max-min),fort,faible)}
// Erreur d'estimation (points) : moyenne de deux empreintes, centrée, d'amplitude décroissante avec le niveau.
function judgementError(judge,playerId,key){const h=sjHash(judge.id+'|'+playerId+'|'+key);return judgementAmplitude(judge.level)*(((h&0xffff)/0xffff+(h>>>16)/0xffff)-1)}
// Sang-froid : trait caché « grands matchs » des joueurs de la base ; sinon, valeur fixe tirée de l'identité,
// de même répartition (46-76, médiane 61).
function sangFroid(p){const v=p?.hiddenTraitsV2?.bigMatches;if(Number.isFinite(v))return clamp(v,0,100);const h=sjHash((p?.id||'')+':sang-froid');return 46+h%16+(h>>>8)%16}
function staffJudgementStore(){return S.staffJudgement?.version===1?S.staffJudgement:null}
function staffJudgementEnsure(){if(!staffJudgementStore())S.staffJudgement={version:1,confiance:{},vu:{}};return S.staffJudgement}
// Confiance d'un joueur au but : valeur de la carrière, ou celle du match en cours (tirs déjà pris compris).
function goalConfidence(p,l=null){if(!p)return 0;if(l?.sjConfiance&&Object.hasOwn(l.sjConfiance,p.id))return l.sjConfiance[p.id];return staffJudgementStore()?.confiance?.[p.id]||0}
function confidenceLabel(c){return c>=8?'En pleine confiance':c>=3?'En confiance':c>-3?'Normale':c>-8?'Fragile':'En perte de confiance'}
// Observations du sang-froid par le club du manager : moments décisifs vus, rapports de recrutement.
function sangFroidObservations(p){
 const vu=staffJudgementStore()?.vu?.[p.id]||0,R=STAFF_JUDGEMENT.revelation.rapport;
 const reports=(S.manager?.reports||[]).filter(r=>r.playerId===p.id).length+(S.playerKnowledge?.jobs||[]).filter(j=>j.playerId===p.id&&j.status==='done').length;
 return vu+reports*R;
}
// Fourchette affichée au manager (même mécanique que la connaissance des joueurs : fourchette stable, valeur
// vraie dedans, jamais centrée dessus) ; null tant que le joueur n'a pas été assez vu sous pression.
function sangFroidRange(p){
 if(!p)return null;const n=sangFroidObservations(p),{paliers,largeurs}=STAFF_JUDGEMENT.revelation;let width=null;
 for(let i=paliers.length-1;i>=0;i--)if(n>=paliers[i]){width=largeurs[i];break}
 if(!width)return null;const value=Math.round(sangFroid(p)),key=(S.careerVariation?.seed??S.worldMode?.edition??'monde')+':'+p.id+':sang-froid:'+width;
 if(typeof nativeKnowledge!=='undefined'&&typeof nativeKnowledge.interval==='function')return nativeKnowledge.interval(value,width,key);
 const low=Math.max(0,value-width+1),high=Math.min(101-width,value),choices=[];for(let m=low;m<=high;m++)if(m+(width-1)/2!==value)choices.push(m);
 const min=choices.length?choices[sjHash(key)%choices.length]:low;return {min,max:min+width-1};
}
// Sang-froid perçu par le staff : le club du manager sait ce qu'il a vu (milieu de la fourchette affichée,
// médiane sinon), comme le manager ; un club de l'IA connaît ses joueurs avec l'erreur de son staff, doublée.
function perceivedSangFroid(clubId,judge,p){
 const N=STAFF_JUDGEMENT.sangFroid.neutre;
 if(clubId===S.club){const r=sangFroidRange(p);return r?(r.min+r.max)/2:N}
 return clamp(sangFroid(p)+judgementError(judge,p.id,'sang-froid')*STAFF_JUDGEMENT.sangFroid.erreurIA,0,100);
}
// Valeur d'un joueur à un rôle selon le staff : attribut perçu, et pour le but la confiance (visible de tous)
// et le sang-froid perçu.
function perceivedRoleValue(clubId,judges,p,key,l=null){
 const judge=judgeFor(judges,key);let v=skill(p,key,true)+judgementError(judge,p.id,key);
 if(key==='goal'){const C=STAFF_JUDGEMENT.confiance,F=STAFF_JUDGEMENT.sangFroid;v+=goalConfidence(p,l)*C.jugement+(perceivedSangFroid(clubId,judge,p)-F.neutre)*F.choix}
 return v;
}
// Valeur réelle (mesures et tests) : vraie note, confiance et vrai sang-froid, mêmes poids.
function trueRoleValue(p,key,l=null){let v=skill(p,key,true);if(key==='goal'){const C=STAFF_JUDGEMENT.confiance,F=STAFF_JUDGEMENT.sangFroid;v+=goalConfidence(p,l)*C.jugement+(sangFroid(p)-F.neutre)*F.choix}return v}
function judgedOrder(clubId,judges,players,key,l=null){if(key==='goal')players=buteursPossibles(players);return [...players].map(p=>[p,perceivedRoleValue(clubId,judges,p,key,l)]).sort((a,b)=>b[1]-a[1]||(String(a[0].id)<String(b[0].id)?-1:1)).map(x=>x[0])}
function judgedBest(l,side,players,key){return judgedOrder(l.pair[side],l.staffJudges[side],players,key,l)[0]||null}
function initializeStaffJudgement(l){
 if(!STAFF_JUDGEMENT_RULES)return;
 l.staffJudgementVersion=1;l.staffJudgementSubs=2;l.staffJudges=l.pair.map(ci=>staffJudges(ci));l.sjConfiance={};l.sjVu={};l.sjDecisif=false;
}
// Moment décisif pour l'équipe `side` (extra : points déjà acquis avant le tir, l'essai pour une transformation).
function decisiveMoment(l,side,extra=0){const D=STAFF_JUDGEMENT.decisif;return staffJudgementRules(l)&&l.minute>=D.minute&&Math.abs(l.score[side]+extra-l.score[1-side])<=D.ecart}
function noteDecisive(l,p){l.sjDecisif=true;if(p)l.sjVu[p.id]=(l.sjVu[p.id]||0)+1}
// Part de la réussite au but propre au buteur : confiance, et sang-froid dans les moments décisifs.
// Retient la tentative pour mettre à jour la confiance une fois le tir tiré (noteGoalKick).
function goalKickPressure(l,side,kicker,conversion){
 if(!staffJudgementRules(l)||!kicker){if(l)l.sjLastKick=null;return 0}
 const decisive=decisiveMoment(l,side,conversion?5:0),C=STAFF_JUDGEMENT.confiance,F=STAFF_JUDGEMENT.sangFroid;
 if(decisive)noteDecisive(l,kicker);
 l.sjLastKick={side,id:kicker.id,decisive};
 return goalConfidence(kicker,l)*C.but+(decisive?(sangFroid(kicker)-F.neutre)*F.but:0);
}
function noteGoalKick(l,side,ok){
 const k=l?.sjLastKick;if(!staffJudgementRules(l)||!k||k.side!==side)return;l.sjLastKick=null;
 const C=STAFF_JUDGEMENT.confiance,start=Object.hasOwn(l.sjConfiance,k.id)?l.sjConfiance[k.id]:decayConfidence(staffJudgementStore()?.confiance?.[k.id]||0);
 const p=Number.isFinite(k.p)?k.p:.75,weight=k.decisive?C.ecartDecisif:C.ecart;
 l.sjConfiance[k.id]=Math.round(clamp(start+weight*((ok?1:0)-p),-C.borne,C.borne)*10)/10;
}
function decayConfidence(c){const v=Math.round(c*STAFF_JUDGEMENT.confiance.retour*10)/10;return Math.abs(v)<.5?0:v}
// Touche décisive : le sang-froid du lanceur pèse sur le lancer (lanceur désigné, sinon choix du staff).
function lineoutPressureEdge(l,side){
 if(!decisiveMoment(l,side))return 0;const thrower=designatedPlayer(l,side,'lanceur')||staffRolePlayer(l,side,'lanceur');if(!thrower)return 0;
 noteDecisive(l,thrower);return (sangFroid(thrower)-STAFF_JUDGEMENT.sangFroid.neutre)*STAFF_JUDGEMENT.sangFroid.touche;
}
// Fin de match : la confiance du match devient celle de la carrière, celle des autres joueurs des deux clubs
// revient d'un cran vers la normale ; les moments décisifs vus par le club du manager révèlent le sang-froid.
function commitStaffJudgement(l){
 if(!staffJudgementRules(l)||l.sjCommitted)return;l.sjCommitted=true;
 const st=staffJudgementEnsure();
 for(const ci of l.pair)for(const p of S.clubs[ci]?.players||[]){if(Object.hasOwn(l.sjConfiance,p.id))continue;const c=st.confiance[p.id];if(c){const v=decayConfidence(c);if(v)st.confiance[p.id]=v;else delete st.confiance[p.id]}}
 for(const [id,c] of Object.entries(l.sjConfiance)){if(c)st.confiance[id]=c;else delete st.confiance[id]}
 if(l.pair.includes(S.club)){
  pruneStaffJudgement();
  if(l.staffJudgementSubs===2)learnStaffJudgement(l,st);
  if(l.sjDecisif)for(const sh of l.sheets)for(const id of sh.on)if(id)st.vu[id]=Math.min(99,(st.vu[id]||0)+1);
  for(const [id,n] of Object.entries(l.sjVu))st.vu[id]=Math.min(99,(st.vu[id]||0)+n);
 }
}
// Nettoyage (fin de saison, chargement) : seulement les joueurs encore présents dans un effectif.
function pruneStaffJudgement(){
 const st=staffJudgementStore();if(!st)return;const ids=new Set(S.clubs.flatMap(c=>(c.players||[]).map(p=>p.id)));
 for(const map of [st.confiance,st.vu,st.connu||{}])for(const id of Object.keys(map))if(!ids.has(id))delete map[id];
}
// Lot 2 (composition, remplaçants, match délégué) : le staff du club du manager note chaque joueur à un poste
// d'après sa perception de la note au poste (erreur fixe par couple membre du staff / joueur / famille de poste,
// spécialiste des avants pour les familles 0-3, des arrières sinon), condition comprise comme la vraie note.
// Les clubs de l'IA gardent la vraie note (performance, stabilité des résultats). Les choix explicites du
// manager ne passent jamais par là : seules les places laissées au staff sont concernées.
function staffSheetJudges(c){if(!(STAFF_JUDGEMENT_RULES&&c&&S&&c.id===S.club))return null;const j=staffJudges(c.id);j.ctx=sheetContext();return j}
// La perception s'ajoute à la note du moteur (fitScore, éventuellement remplacée par les aptitudes au poste) : elle ne
// change que l'ordre de préférence, jamais la base de calcul ni l'admissibilité.
// Perception d'un joueur pour la feuille de match. L'erreur du staff est déjà bornée par son niveau
// (judgementAmplitude : 1,5 à 10 points). La première ligne (familles 0 et 1 : piliers, talonneur) se juge à la
// mesure (poussée, chrono de mêlée) : un entraîneur des avants au moins moyen (niveau >= defaut) ne s'y trompe pas, le
// meilleur disponible pondéré par la condition ouvre le match (tests/world-composition-staff.cjs) ; un staff faible
// ou les autres postes gardent l'erreur (tests/jugement-staff-lot2.cjs).
function perceivedFitV1(judges,p,f=p.fam){const j=f<=3?judges.avants:judges.arrieres;if(f<=1&&j.level>=STAFF_JUDGEMENT.niveau.defaut)return fitScore(p,f);return fitScore(p,f)+judgementError(j,p.id,'poste'+f)*(.5+p.condition*.005)}
// Remplacements décidés par le staff en match (match délégué, « faire les changements ») : seulement pour le
// club du manager et les rencontres commencées avec ces règles (`staffJudgementSubs`, copié au coup d'envoi).
// Version 1 (#825) : erreur seule ; version 2 (lot 3) : penchant du staff et apprentissage, sans contexte d'adversaire.
function staffSubsFit(l,side){const v=l?.staffJudgementSubs;if(!((v===1||v===2)&&l.pair?.[side]===S.club&&l.staffJudges?.[side]))return fitScore;const j=l.staffJudges[side];return v===1?(p,f=p.fam)=>perceivedFitV1(j,p,f):(p,f=p.fam)=>perceivedFit(j,p,f)}
// ---- Lot 3 : penchant du staff, apprentissage, avis sur la feuille de match (17/11/2026) ----
// Faiblesse du staff (0 = fiable, 1 = niveau minimal) pour le penchant de composition.
function sjWeakness(level){const {seuil}=STAFF_JUDGEMENT.composition,{min}=STAFF_JUDGEMENT.niveau;return clamp((seuil-level)/(seuil-min),0,1)}
function judgePenchant(j){const P=STAFF_JUDGEMENT.composition.penchants;return P[sjHash(j.id+'|penchant')%P.length]}
// Forme récente (moyenne des dernières notes de match, sur 10) ; null sans match noté.
function recentForm(p){const f=S?.matchNotes?.joueurs?.[p.id]?.f;return Array.isArray(f)&&f.length?f.reduce((a,b)=>a+b,0)/f.length/10:null}
function penchantSignal(p,kind){if(kind==='experience')return clamp(((p.age||26)-26)/5,-1,1);const f=recentForm(p);return f===null?0:clamp((f-6)/1.2,-1,1)}
function judgeTag(j){return sjHash(j.id)%1000000}
// Connaissance d'un joueur par le membre du staff qui le juge : matchs joués sous ses ordres (remis à zéro si le membre change).
function staffKnowledge(j,p){const C=STAFF_JUDGEMENT.composition,e=staffJudgementStore()?.connu?.[p.id];const n=Array.isArray(e)&&e[0]===judgeTag(j)?e[1]:0;return Math.max(C.plancher,1-n*C.apprentissage)}
// Contexte du prochain match du manager : derby ou adversaire plus fort (moyenne des 15 meilleures notes).
function sheetContext(){
 try{const pair=typeof nextMatch==='function'?nextMatch():null;if(!pair)return {adversaire:false};const opp=S.clubs[pair[0]===S.club?pair[1]:pair[0]];if(!opp)return {adversaire:false};
  const top=c=>[...(c.players||[])].map(p=>niveauMatch(p)).sort((a,b)=>b-a).slice(0,15).reduce((a,b)=>a+b,0)/15;
  const derby=typeof isDerby==='function'&&isDerby(S,S.club,opp.id);return {adversaire:!!derby||top(opp)>top(club())+2,derby:!!derby,name:opp.name}}catch(e){return {adversaire:false}}
}
// Parts de la perception d'un joueur à une famille de poste (club du manager) : erreur et penchant, déjà pondérés
// par la condition (même base que fitScore) et par la connaissance du joueur.
function perceivedParts(judges,p,f=p.fam){
 const j=f<=3?judges.avants:judges.arrieres;if(f<=1&&j.level>=STAFF_JUDGEMENT.niveau.defaut)return {judge:j,erreur:0,penchant:0,kind:null};
 const C=STAFF_JUDGEMENT.composition,w=(.5+p.condition*.005)*staffKnowledge(j,p),kind=judgePenchant(j);
 const boost=kind==='experience'&&judges.ctx?.adversaire?C.adversaire:1;
 return {judge:j,erreur:judgementError(j,p.id,'poste'+f)*w,penchant:sjWeakness(j.level)*C.penchant*penchantSignal(p,kind)*w*boost,kind};
}
// Perception d'un joueur pour la feuille de match (lot 3). La perception ne change que l'ordre de préférence,
// jamais l'admissibilité : buildSheet garde ses filtres (blessure, poste).
function perceivedFit(judges,p,f=p.fam){const x=perceivedParts(judges,p,f);return fitScore(p,f)+x.erreur+x.penchant}
// Note d'un joueur à un maillot du XV vue par le staff du manager : la même pour son avis sur la feuille et pour le
// conseil de fatigue (position-aptitudes.cjs), qui ne peuvent donc pas classer deux joueurs à l'envers.
function staffSlotNote(judges,p,slot){return judges?perceivedFit(judges,p,FAMILIES[slot]):fitScore(p,FAMILIES[slot])}
// Fin de match : chaque joueur du manager qui a joué assez longtemps est mieux connu du membre qui le juge.
function learnStaffJudgement(l,st){
 const side=l.pair.indexOf(S.club),judges=l.staffJudges?.[side],sh=l.sheets?.[side];if(side<0||!judges||!sh)return;
 const C=STAFF_JUDGEMENT.composition;st.connu=st.connu||{};
 for(const p of S.clubs[S.club]?.players||[]){if((sh.minutes?.[p.id]||0)<C.minutes)continue;const tag=judgeTag(p.fam<=3?judges.avants:judges.arrieres),e=st.connu[p.id];
  st.connu[p.id]=[tag,Math.min(99,(Array.isArray(e)&&e[0]===tag?e[1]:0)+1)]}
}
// Règles communes à l'avis du staff et à la bulle de composition de Gabi, pour qu'ils ne contredisent pas le conseil
// de fatigue : peut-on proposer `x` à la place de `y` à la place `i` de la feuille `mine` ? Jamais un joueur entamé ;
// au XV, pas de dépanneur à la place d'un spécialiste du maillot ni d'échange qui rendrait la feuille illégale ; au
// maillot d'un titulaire à faire souffler, le joueur du conseil ou personne ; et le joueur que le conseil destine à un
// maillot n'est pas envoyé ailleurs.
function staffSheetRules(own,mine){
 const A=STAFF_JUDGEMENT.composition.avis,aptitudes=typeof nativePositionAptitudes!=='undefined'?nativePositionAptitudes:null;
 const repos=aptitudes?aptitudes.fatigueAdvice(own,S.lineup,S.reserves,A.formeMin):null,fatigues=new Set(repos?.starters.map(s=>s.slot));
 const prevu=new Map(repos?.changes.map(c=>[c.slot,c.playerId])),entrants=new Set(prevu.values());
 const admis=(x,y,i)=>{
  if(x.condition<A.formeMin||x.condition<A.frais&&y.condition>=A.frais)return false;
  if(fatigues.has(i)?prevu.get(i)!==x.id:entrants.has(x.id))return false;
  return !(i<15&&aptitudes&&(aptitudes.specialiste(y,i)&&!aptitudes.specialiste(x,i)||!aptitudes.echange(own,mine,i,x.id)));
 };
 return {aptitudes,fatigues,prevu,admis};
}
// Pour la bulle de composition de Gabi (selection.slots[].mieuxIds) : à chaque maillot du XV, les joueurs que le staff
// place devant le titulaire, dans le même ordre que le conseil de fatigue (spécialiste du maillot d'abord, puis sa
// note) ; au maillot d'un titulaire à faire souffler, le seul joueur du conseil. Aucune note n'est publiée.
function staffSheetBetter(){
 if(!STAFF_JUDGEMENT_RULES||!S||S.live||S.phase==='ended')return null;
 const own=club(),judges=staffSheetJudges(own);if(!judges)return null;
 const {aptitudes,fatigues,prevu,admis}=staffSheetRules(own,[...S.lineup,...S.reserves]),on=new Set(S.lineup),spec=(p,i)=>!!aptitudes&&aptitudes.specialiste(p,i);
 const doublons=typeof nativeSystems!=='undefined'?nativeSystems.domain('doublons'):null;
 const bleus=new Set((doublons?.project().players||[]).filter(p=>p.mustRest).map(p=>p.id));
 return S.lineup.map((id,i)=>{
  const y=own.players.find(p=>p.id===id);if(!y)return null;
  if(fatigues.has(i))return prevu.has(i)?[prevu.get(i)]:[];
  const note=staffSlotNote(judges,y,i),natif=spec(y,i);
  return own.players.filter(x=>clubMatchEligible(x)&&!on.has(x.id)&&!bleus.has(x.id)&&slotEligible(x,i)&&(!aptitudes||aptitudes.rating(x,i)>=40)&&(spec(x,i)!==natif?!natif:staffSlotNote(judges,x,i)>note)&&admis(x,y,i)).map(x=>x.id);
 });
}
// Avis du staff sur la feuille du manager : feuille que le staff composerait (sa perception, sans les choix du
// manager) comparée à la feuille actuelle, poste par poste. Seulement les postes litigieux (écart perçu), avec
// la raison qui pèse le plus dans l'avis du staff ; le staff peut se tromper (sa perception, pas la vérité).
function staffSheetAdvice(proposee=null){
 if(!STAFF_JUDGEMENT_RULES||!S||S.live||S.phase==='ended')return null;
 const own=club(),judges=staffSheetJudges(own);if(!judges)return null;
 const A=STAFF_JUDGEMENT.composition.avis,staff=proposee||buildSheet(own),mine=[...S.lineup,...S.reserves],theirs=[...staff.lineup,...staff.bench],xv=new Set(S.lineup.filter(Boolean));
 const P=id=>own.players.find(p=>p.id===id),cond=p=>Math.round(p.condition);
 const de=n=>(/^[aeiouyhàâéèêîôû]/i.test(n)?'d’':'de ')+n;const who=j=>j?.name?`Ton ${String(j.roleLabel||'adjoint').toLowerCase()}, ${j.name},`:'Ton staff';
 const conseils=[],{admis}=staffSheetRules(own,mine);
 for(let i=0;i<23;i++){
  const x=P(theirs[i]),y=P(mine[i]);if(!x||!y||x.id===y.id)continue;
  if(i<15?xv.has(x.id):mine.includes(x.id))continue;
  if(!admis(x,y,i))continue;
  const f=i<15?FAMILIES[i]:x.fam,px=perceivedParts(judges,x,f),py=perceivedParts(judges,y,f);
  const ecart=perceivedFit(judges,x,f)-perceivedFit(judges,y,f);if(ecart<A.ecart)continue;
  const ctx=judges.ctx||{},bias=px.penchant-py.penchant;let raison,motif;
  if(x.condition-y.condition>=A.fraicheur){raison='fraicheur';motif=`${x.name} est plus frais (${cond(x)} % contre ${cond(y)} %)`}
  else if(px.kind&&bias>=ecart*.5&&px.kind==='experience'){raison=ctx.adversaire?'adversaire':'experience';motif=ctx.adversaire?(ctx.derby?`pour un derby, il veut de l’expérience`:`contre ${ctx.name}, il veut de l’expérience`):`il fait confiance à l’expérience ${de(x.name)}`}
  else if(px.kind&&bias>=ecart*.5){const fx=recentForm(x),fy=recentForm(y);raison='forme';motif=fx!==null&&fx>=A.forme?`${x.name} sort de bons matchs`:fy!==null&&fy<A.formeBasse?`${y.name} n’est pas dans le coup en ce moment`:`il trouve ${x.name} plus en forme`}
  else{raison='niveau';motif=`il voit ${x.name} plus solide à ce poste`}
  const poste=i<15?`au poste ${/^[aeéiou]/i.test(POS[i])?'d’':'de '}${POS[i].toLowerCase()}`:`sur le banc (${BENCH_LABELS[i-15].toLowerCase()})`;
  conseils.push({slot:i,label:i<15?POS[i]:BENCH_LABELS[i-15],staffId:x.id,staffName:x.name,chosenId:y.id,chosenName:y.name,raison,ecart:Math.round(ecart*10)/10,
   court:`${x.name} plutôt que ${y.name} (${(i<15?POS[i]:BENCH_LABELS[i-15]).toLowerCase()}${i<15?'':', banc'}) · ${{fraicheur:'plus frais',forme:'en forme',experience:'expérience',adversaire:'expérience pour ce match',niveau:'plus solide'}[raison]}`,
   texte:`${who(px.judge)} préfère ${x.name} à ${y.name} ${poste} : ${motif}.`});
 }
 conseils.sort((a,b)=>b.ecart-a.ecart||a.slot-b.slot);
 return {conseils:conseils.slice(0,A.max),total:conseils.length};
}
// Raison d'un choix surprenant (choix C de Léo, 27/12/2026) : là où la feuille suit le staff, ce qui l'a fait
// pencher pour le titulaire face à chaque autre joueur possible de la place. L'écran n'en montre une que si ce
// joueur porte une meilleure lettre. L'avance du titulaire se découpe en fraîcheur, penchant, qualités et avis
// personnel du staff : la part la plus lourde est dite. Sans cause établie, rien. Lecture seule.
const STAFF_REASON_QUALITY={scrum:'Meilleur en mêlée',lineout:'Meilleur en touche',tackle:'Meilleur plaqueur',power:'Plus puissant',pass:'Meilleur passeur',
 kick:'Meilleur au pied',speed:'Plus rapide',stamina:'Plus endurant',mental:'Meilleur mental',goal:'Meilleur buteur',discipline:'Plus discipliné'};
// Qualité qui sépare le plus `y` de `x` à un poste (même expression que roleNote). Quand les qualités n'expliquent
// pas la moitié de l'écart de note `gap`, c'est l'aisance au poste.
function staffReasonQuality(y,x,f,gap){
 if(roleNote(y,f)-roleNote(x,f)<gap/2)return 'Mieux à ce poste';
 const q=(p,k)=>clamp(p.skills[k]+p.rating-p.skillBase+(p.dev?.specialization?.version===1?p.dev.specialization.bonuses?.[k]||0:0),15,99);
 let best=null,most=0;for(const [k,w] of Object.entries(ROLE_WEIGHTS[f]||ROLE_WEIGHTS[7])){const d=(q(y,k)-q(x,k))*w;if(d>most){most=d;best=k}}
 return best?STAFF_REASON_QUALITY[best]:'Mieux à ce poste';
}
function staffSheetReasons(proposee=null){
 if(!STAFF_JUDGEMENT_RULES||!S||S.live||S.phase==='ended')return null;
 const own=club(),judges=staffSheetJudges(own);if(!judges)return null;
 // Championnat japonais : ses quotas recomposent la feuille hors du jugement du staff.
 if(typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.activeClub(S,own.id))return null;
 const staff=proposee||buildSheet(own),theirs=[...staff.lineup,...staff.bench],mine=[...S.lineup,...S.reserves];
 const aptitudes=typeof nativePositionAptitudes!=='undefined'?nativePositionAptitudes:null;
 const doublons=typeof nativeSystems!=='undefined'?nativeSystems.domain('doublons'):null;
 const bleus=new Set((doublons?.project().players||[]).filter(p=>p.mustRest).map(p=>p.id));
 const quota=typeof CDJiff!=='undefined'&&CDJiff.qualifierFor&&S.jiff?.version===1?CDJiff.qualifierFor(S,own.id):null;
 // Qualifiés visés par le staff ce jour-là (retard rattrapé, jiff.cjs), sinon l'exigé.
 const but=quota&&CDJiff.objectifStaff?CDJiff.objectifStaff(S,own):null,vises=quota?Math.max(quota.target,but?.confort??0,but?.oblige??0):0;
 const byId=new Map(own.players.map(p=>[p.id,p])),qualified=quota?theirs.filter(id=>byId.has(id)&&quota.yes(byId.get(id))).length:0;
 const xv=new Set(S.lineup),sheet=new Set(mine),used=new Set(theirs),E=1e-9;
 return mine.map((id,i)=>{
  const y=byId.get(id);if(!y||theirs[i]!==id)return null;
  const front=i<3||i>=15&&i<18,place=i<15||!aptitudes?null:FAMILIES[aptitudes.positionNumber(i)-1];
  // Note du moteur au maillot, hors condition, et les deux parts du jugement du staff (déjà pondérées).
  const view=p=>{const f=i<15?FAMILIES[i]:p.fam,w=.5+p.condition*.005;
   const note=front?roleNote(p,p.fam):aptitudes?aptitudes.rating(p,i):roleNote(p,f);
   const x=perceivedParts(judges,p,f);return {w,note,erreur:x.erreur,penchant:x.penchant,kind:x.kind,v:note*w+x.erreur+x.penchant}};
  const a=view(y),out={};
  for(const x of own.players){
   if(x.id===id||(i<15?xv:sheet).has(x.id)||!clubMatchEligible(x)||!(i<15?slotEligible(x,i):benchEligible(x,i-15)))continue;
   // Seulement un rival que le manager voit comme tel : au poste (naturel ou secondaire).
   if(aptitudes&&!aptitudes.specialiste(x,i))continue;
   const b=view(x);
   if(b.v>=a.v-E){
    // Le staff noterait l'autre aussi haut : seul un repos ou le quota explique qu'il reste hors de sa feuille.
    if(used.has(x.id)||b.v<=a.v+E)continue;
    if(bleus.has(x.id))out[x.id]='Concurrent au repos';
    else if(quota&&quota.yes(y)&&!quota.yes(x)&&qualified<=vises)out[x.id]='Quota '+quota.label;
    continue;
   }
   const base=b.v/b.w,parts=[
    ['fraicheur',base*(a.w-b.w)],
    ['penchant',a.penchant-b.penchant*a.w/b.w],
    ['qualite',(a.note-b.note)*a.w],
    ['avis',a.erreur-b.erreur*a.w/b.w]];
   const [cause,weight]=parts.reduce((m,p)=>p[1]>m[1]+E?p:m);
   if(weight<=E)continue;
   let raison=null;
   if(cause==='fraicheur')raison='Plus frais';
   else if(cause==='avis')raison='Jugé meilleur';
   else if(cause==='qualite')raison=staffReasonQuality(y,x,place??(i<15?FAMILIES[i]:y.fam),a.note-b.note);
   // Le penchant pèse aussi la connaissance du joueur : ne le dire que si le fait annoncé est vrai.
   else if(a.kind==='experience'){if((y.age||26)>(x.age||26))raison='Plus expérimenté'}
   else{const fy=recentForm(y),fx=recentForm(x);if(fy!==null&&fx!==null&&fy>fx)raison='Meilleure forme'}
   if(raison)out[x.id]=raison;
  }
  return out;
 });
}
// Mots de ces raisons à l'écran (décision de Léo, 30/12/2026) : la cause ne change pas, la tournure oui. Pour chaque rival :
// [phrase avec son nom, phrase courte si la place manque, chiffres de la cause au survol]. Chaque liste tourne avec la semaine et
// la place, sans hasard : même partie rechargée, même texte. {x} rival, {que} « que X », condition c, âge a et forme f des deux.
const STAFF_REASON_WORDS={
 fraicheur:[['Plus frais {que}','Plus frais'],['{x} moins frais','Rival moins frais'],['Davantage de jus {que}','Davantage de jus'],['{cy} % contre {cx} % pour {x}','{cy} % contre {cx} %'],
  ['Mieux remis {que}','Mieux remis'],['La fraîcheur, devant {x}','La fraîcheur d’abord'],['Plus de gaz {que}','Plus de gaz'],['Jambes plus fraîches {que}','Jambes plus fraîches']],
 retour:[['{x} revient de blessure','Rival tout juste remis'],['{x} sort de l’infirmerie','Rival sorti de blessure'],['{x} tout juste remis','Rival encore court'],['{x} reprend à peine','Rival en reprise']],
 experience:[['Plus expérimenté {que}','Plus expérimenté'],['{ay} ans, {x} {ax}','{ay} ans contre {ax}'],['Plus de métier {que}','Plus de métier'],['L’expérience, devant {x}','L’expérience d’abord'],
  ['Plus de bouteille {que}','Plus de bouteille'],['L’aîné passe devant {x}','L’aîné passe devant'],['Plus rodé {que}','Plus rodé'],['Le vécu, devant {x}','Le vécu a compté'],
  ['Connaît mieux la musique {que}','Connaît la musique'],['{x} plus tendre','Rival plus tendre'],['Plus aguerri {que}','Plus aguerri'],['Place au métier, {x} attendra','Place au métier']],
 forme:[['Meilleure forme {que}','Meilleure forme'],['Sort de meilleurs matchs {que}','Sort de meilleurs matchs'],['Forme : {fy}, {x} {fx}','Forme : {fy} contre {fx}'],['En ce moment, devant {x}','Devant en ce moment'],
  ['Mieux noté {que} dernièrement','Mieux noté dernièrement'],['Derniers matchs meilleurs {que}','Derniers matchs meilleurs'],['{x} moins bien ces temps-ci','Rival moins en forme'],['Meilleure série {que}','Meilleure série']],
 avis:[['Jugé meilleur {que}','Jugé meilleur'],['Le staff le voit devant {x}','Le staff le voit devant'],['Le staff le sent mieux {que}','Le staff le sent mieux'],['Préféré à {x} par le staff','Préféré par le staff'],
  ['Convainc plus {que}','Convainc davantage'],['À l’œil du staff, devant {x}','L’œil du staff'],['{x} convainc moins le staff','Le staff a tranché'],['Impression du staff : pas {x}','Impression du staff'],
  ['Le staff penche pour lui','Le staff penche pour lui'],['Au feeling, devant {x}','Au feeling du staff'],['Inspire plus confiance {que}','Inspire plus confiance'],['Le staff mise sur lui, pas {x}','Le staff mise sur lui']],
 poste:[['Mieux à ce poste {que}','Mieux à ce poste'],['Plus fort ici {que}','Plus fort ici'],['À ce maillot, devant {x}','Devant à ce maillot'],['{x} moins bon à ce poste','Meilleur à ce maillot'],
  ['Plus complet ici {que}','Plus complet ici'],['Ce poste lui va mieux qu’à {x}','Ce poste lui va mieux'],['Tient mieux la place {que}','Tient mieux la place'],['Pour ce poste, avant {x}','Le meilleur choix ici']],
 qualite:[['{adj} {que}','{adj}'],['Préféré à {x} pour {n}','Préféré : {s}'],['La différence : {n}','La différence : {s}'],['Devant {x} pour {n}','Devant en {s}'],
  ['Pris pour {n}','Pris pour {n}'],['Un cran au-dessus pour {n}','Avantage {s}'],['{N} avant tout','{S} avant tout'],['{x} en retrait pour {n}','Son atout : {s}']],
 quota:[['Quota {q}','Quota {q}'],['Compte pour le quota {q}','Compte pour le quota {q}'],['{x} hors quota {q}','Rival hors quota {q}'],['Quota {q} à tenir','Quota {q} à tenir'],
  ['Il nous le faut pour le quota {q}','Il le faut au quota {q}'],['Quota {q}, sinon {x}','Le quota {q} d’abord'],['Il compte {q}, pas {x}','Lui compte {q}'],['Passe devant {x} : quota {q}','Devant : quota {q}']],
 repos:[['{x} au repos','Concurrent au repos'],['On ménage {x}','Concurrent ménagé'],['{x} doit souffler','Concurrent à ménager'],['Repos obligatoire pour {x}','Repos imposé au rival']]
};
const STAFF_REASON_NOUN={scrum:'la mêlée',lineout:'la touche',tackle:'le plaquage',power:'la puissance',pass:'la passe',kick:'le jeu au pied',speed:'la vitesse',stamina:'l’endurance',mental:'le mental',goal:'les tirs au but',discipline:'la discipline'};
const STAFF_REASON_CAUSE={'Plus frais':'fraicheur','Plus expérimenté':'experience','Meilleure forme':'forme','Jugé meilleur':'avis','Mieux à ce poste':'poste','Concurrent au repos':'repos'};
// « Paul LE GOFF » → « Le Goff » ; sans majuscules, tout ce qui suit le prénom.
function staffReasonName(p){const t=String(p.name||'').trim().split(/\s+/),caps=t.filter(x=>x.length>1&&x===x.toUpperCase()&&x!==x.toLowerCase());
 const n=(caps.length?caps:t.length>1?t.slice(1):t).join(' ');return caps.length?n.toLowerCase().replace(/(^|[\s'’-])(\p{L})/gu,(m,a,b)=>a+b.toUpperCase()):n}
// `raisons` : résultat de staffSheetReasons (place → {rival: cause}). Rend la même forme, avec les mots de l'écran.
function staffReasonWords(raisons){
 if(!Array.isArray(raisons)||!S)return null;
 const own=club(),byId=new Map(own.players.map(p=>[p.id,p])),sheet=[...S.lineup,...S.reserves];
 // Notes derrière les lettres de l'écran : au maillot pour un titulaire, au poste du joueur pour les autres.
 const aptitudes=typeof nativePositionAptitudes!=='undefined'?nativePositionAptitudes:null,maison=p=>{const k=POS.indexOf(p.pos);return aptitudes&&k>=0?aptitudes.rating(p,k):p.rating},note=(p,i)=>aptitudes&&i<15?aptitudes.rating(p,i):maison(p);
 // Lettre de retour du médecin dans les quinze derniers jours (club-mail.cjs) : le rival sort vraiment de blessure.
 let limite=null;try{limite=new Date(Date.parse(CDWorldCareer.calendarToday(S))-15*864e5).toISOString().slice(0,10)}catch(e){limite=null}
 const revenus=new Set(limite?[...(S.clubMail?.anciens?.lettres||[]),...(S.clubMail?.mails||[])].filter(m=>m.type==='retour_blesse'&&m.date>=limite).map(m=>m.player):[]);
 const pc=p=>Math.round(p.condition),fr=n=>n===null?'':n.toFixed(1).replace('.',',');
 const semaine=(S.season||1)*46+(S.round||0);
 const lire=(x,label)=>{
  const quota=/^Quota (.+)$/.exec(label);let cause=quota?'quota':STAFF_REASON_CAUSE[label]||'qualite';
  if(cause==='fraicheur'&&revenus.has(x.id))cause='retour';
  return {cause,q:quota?.[1]};
 };
 // Rang de chaque place parmi celles de la même cause, les écarts de note les plus nets d'abord (les seuls que l'écran montre) :
 // deux lignes d'une feuille ne disent pas la même chose.
 const rangs={},rangDe=new Map(raisons.flatMap((m,i)=>{
  const y=byId.get(sheet[i]),premier=y&&m?Object.keys(m).map(id=>byId.get(id)).filter(Boolean).sort((a,b)=>maison(b)-maison(a)||(a.id<b.id?-1:1))[0]:null;
  return premier?[{i,ecart:maison(premier)-note(y,i),cause:lire(premier,m[premier.id]).cause}]:[];
 }).sort((a,b)=>b.ecart-a.ecart||a.i-b.i).map(({i,cause})=>[i,rangs[cause]=(rangs[cause]??-1)+1]));
 return raisons.map((m,i)=>{
  const y=byId.get(sheet[i]);if(!m||!y||!Object.keys(m).length)return null;
  const occ=rangDe.get(i)??0,out={};
  for(const [id,label] of Object.entries(m)){
   const x=byId.get(id);if(!x)continue;
   const {cause,q}=lire(x,label),liste=STAFF_REASON_WORDS[cause],nom=staffReasonName(x),lui=staffReasonName(y);
   const cle=cause==='qualite'?Object.keys(STAFF_REASON_QUALITY).find(k=>STAFF_REASON_QUALITY[k]===label):null,n=STAFF_REASON_NOUN[cle]||'',sans=n.replace(/^(la |le |les |l’)/,'');
   const fy=recentForm(y),fx=recentForm(x),memes=cause==='fraicheur'&&pc(x)===pc(y)||cause==='forme'&&fr(fy)===fr(fx);
   const dire=t=>t.replace('{que}',(/^[aeiouyàâäéèêëîïôöùûü]/i.test(nom)?'qu’':'que ')+nom).replace('{x}',nom).replace('{adj}',label).replace('{n}',n).replace('{N}',n.charAt(0).toUpperCase()+n.slice(1)).replace('{s}',sans).replace('{S}',sans.charAt(0).toUpperCase()+sans.slice(1))
    .replace('{q}',q||'').replace('{cy}',pc(y)).replace('{cx}',pc(x)).replace('{ay}',y.age).replace('{ax}',x.age).replace('{fy}',fr(fy)).replace('{fx}',fr(fx));
   // Chiffres égaux une fois arrondis : la première tournure, qui n'en cite pas.
   let mots=liste[(semaine*(liste.length>8?5:3)+occ)%liste.length];if(memes&&/\{[cf][xy]\}/.test(mots.join()))mots=liste[0];
   const faits={fraicheur:`Condition : ${lui} ${pc(y)} %, ${nom} ${pc(x)} %`,retour:`${nom} revient de blessure : condition ${pc(x)} %, ${lui} ${pc(y)} %`,experience:`${lui} a ${y.age} ans, ${nom} ${x.age} ans`,
    forme:`Forme récente : ${lui} ${fr(fy)}, ${nom} ${fr(fx)}`,avis:`Le staff voit ${lui} devant ${nom}`,poste:`À ce poste, ${lui} passe devant ${nom}`,qualite:`${lui} devant ${nom} pour ${n}`,quota:`${lui} compte pour le quota ${q}, pas ${nom}`,repos:`${nom} doit souffler`};
   out[id]=[dire(mots[0]),dire(mots[1]),faits[cause]+'.'];
  }
  return out;
 });
}
// Pour l'interface hors match : choix du staff du club du manager parmi `players` (attribut `key`).
function staffPickOutsideMatch(players,key){if(!STAFF_JUDGEMENT_RULES)return null;return judgedOrder(S.club,staffJudges(S.club),players,key)[0]||null}
// Lecture pour l'interface : pour chaque rôle, choix du staff, joueur désigné et candidats du XV
// (valeur de l'attribut du rôle, condition comprise). Alerte quand le buteur désigné tire nettement moins
// bien que le choix du staff (seuil en points d'attribut).
const PLAYER_ROLE_ALERT=8;
function playerRolesView(){
 const own=club(),xv=S.lineup.map(id=>own.players.find(p=>p.id===id)).filter(Boolean),designated=S.playerRoles||{};
 // Jugement du staff : le choix proposé et son estimation sont ceux du staff (perception), les valeurs
 // affichées restent les vraies valeurs de la fiche ; confiance et sang-froid (fourchette quand il a été vu).
 const judging=!!STAFF_JUDGEMENT_RULES,judges=judging?staffJudges(S.club):null;
 const value=(p,k)=>p?Math.round(skill(p,k,true)):null;
 const brief=(p,k)=>{if(!p)return null;const out={id:p.id,name:p.name,pos:p.pos,value:value(p,k)};if(judging){out.estimation=Math.round(skill(p,k,true)+judgementError(judgeFor(judges,k),p.id,k));if(k==='goal'){const c=goalConfidence(p);out.confiance={value:c,label:confidenceLabel(c)}}out.sangFroid=sangFroidRange(p)}return out};
 const best=(list,k)=>judging?staffPickOutsideMatch(list,k):[...list].sort((a,b)=>skill(b,k,true)-skill(a,k,true))[0]||null;
 const kicker=list=>judging?staffPickOutsideMatch(list,'goal'):chooseScorer(own,list.map(p=>p.id));
 const staffOf=role=>{const k=PLAYER_ROLES[role][1];if(role==='buteur')return kicker(xv);if(role==='secours'){const first=designated.buteur&&S.lineup.includes(designated.buteur)?designated.buteur:kicker(xv)?.id;return kicker(xv.filter(p=>p.id!==first))}if(role==='lanceur')return own.players.find(p=>p.id===S.lineup[1]&&p.fam===1)||[...xv.filter(p=>p.fam===1)].sort((a,b)=>skill(b,k,true)-skill(a,k,true))[0]||null;return best(xv.filter(p=>p.fam>=4),k)};
 const roles=Object.entries(PLAYER_ROLES).map(([id,[label,k]])=>{const chosen=own.players.find(p=>p.id===designated[id])||null;return {id,label,attribute:k,attributeLabel:ATTR[k]||k,staff:brief(staffOf(id),k),chosen:brief(chosen,k),inLineup:!!chosen&&S.lineup.includes(chosen.id),candidates:[...xv].sort((a,b)=>skill(b,k,true)-skill(a,k,true)||String(a.id).localeCompare(String(b.id))).map(p=>brief(p,k))}});
 const buteur=roles.find(r=>r.id==='buteur'),alerte=buteur.chosen&&buteur.staff&&buteur.inLineup&&buteur.staff.value-buteur.chosen.value>=PLAYER_ROLE_ALERT?{playerId:buteur.chosen.id,name:buteur.chosen.name,value:buteur.chosen.value,staffName:buteur.staff.name,staffValue:buteur.staff.value}:null;
 const avis=judging?Object.fromEntries(Object.entries(judges).map(([k,j])=>[k,j.name?{name:j.name,roleLabel:j.roleLabel}:null])):null;
 return {editable:!S.live&&S.phase!=='ended',roles,alerte,...(avis?{avis}:{})};
}
// Buteur proposé par le staff pour la feuille du manager (projection `kicker`).
function staffKickerId(){const own=club();if(S.playerRoles?.buteur&&S.lineup.includes(S.playerRoles.buteur))return S.playerRoles.buteur;if(!STAFF_JUDGEMENT_RULES)return chooseScorer(own,S.lineup)?.id||null;return staffPickOutsideMatch(S.lineup.map(id=>own.players.find(p=>p.id===id)).filter(Boolean),'goal')?.id||null}
function captureMatchAction(l,type,meta={}){
 if(l.userSide<0)return undefined;
 const prior=l.events.at(-1)?.scene,kind=meta.kind||(['turnover','try','goal','penalty','advantage','card','sub','tactic','break','end'].includes(type)?type:'message');
 const team=meta.team??l.possession;
 const neutral=['message','card','sub','tactic','break','end','advantage'].includes(kind);
 const base={x:neutral&&prior?prior.to.x:l.territory,y:prior?.to.y??35};
 const from={...(meta.from||base)},to={...(meta.to||from)};
 return {v:1,kind,team,...(meta.move?{move:meta.move}:{}),...(ACTION_CAUSES[kind]?.includes(meta.cause)?{cause:meta.cause}:{}),...(ACTION_LOIS.includes(meta.loi)?{loi:meta.loi}:{}),...(meta.detail!==undefined&&typeof arbitrageDetailValide==='function'&&arbitrageDetailValide(kind,meta.detail)?{detail:meta.detail}:{}),...(kind==='card'&&ACTION_CARDS.includes(meta.card)?{card:meta.card}:{}),...(kind==='try'&&ACTION_TRY_ORIGINS.includes(meta.origin)&&typeof meta.conversion==='boolean'?{origin:meta.origin,conversion:meta.conversion}:{}),...(kind==='carry'&&meta.tackler!=null?{tackler:meta.tackler}:{}),...(kind==='try'&&meta.kicker!=null?{kicker:meta.kicker}:{}),...((['penalty','hand-fault','turnover'].includes(kind)||kind==='message'&&meta.loi==='injouable')&&meta.offender!=null?{offender:meta.offender}:{}),...(kind==='kick'&&meta.receiver!=null?{receiver:meta.receiver}:{}),style:effectiveAttack(l,team),...(tacticalRules(l)?{plans:{attack:[0,1].map(side=>effectiveAttack(l,side)),defence:[0,1].map(side=>effectiveDefence(l,side))}}:{}),incident:meta.incident===true,possession:meta.possession??l.possession,actor:meta.actor??null,from,to,score:[...l.score],tries:[...l.tries],on:l.sheets.map((sh,side)=>{const active=new Set(activePlayers(l,side).map(p=>p.id));return sh.on.map(id=>active.has(id)?id:null)}),period:l.flow?.period||(l.minute>40?2:1)};
}
function playback(l){l=l.visualSource||l;let p=MATCH_PLAYBACK.get(l);if(!p){p={cursor:l.events.length-1,stop:false};MATCH_PLAYBACK.set(l,p)}return p}
function presentationPending(l){l=l.visualSource||l;return playback(l).cursor<l.events.length-1}
function displayedAction(l){l=l.visualSource||l;return l.events[playback(l).cursor]||null}
function syncMatchPresentation(l){l=l.visualSource||l;MATCH_PLAYBACK.set(l,{cursor:l.events.length-1,stop:false})}
function matchViewState(l){
 const p=playback(l),e=displayedAction(l),s=e?.scene;if(!s||!presentationPending(l))return l;
 const flow=l.flow?{...l.flow,period:s.period,atBreak:false}:undefined;
 return {...l,...(s.plans?{tactics:s.plans.attack,defences:s.plans.defence}:{}),visualSource:l,minute:e.min,score:s.score,tries:s.tries,possession:s.possession,territory:s.to.x,paused:false,finished:false,...(flow?{flow}:{})};
}
function presentationTick(l){
 const p=playback(l);let changed=false;
 if(presentationPending(l))p.cursor++;
 else{
  if(l.paused||l.finished)return;
  changed=true;const before=l.events.length;p.running=true;try{advanceRugby(l)}finally{p.running=false}
  p.cursor=l.events.length>before?before:l.events.length-1;
  p.stop=l.events.slice(before).some(e=>pauseOnTry&&e.type==='try'||pauseOnCard&&e.type==='card'&&e.scene?.incident);
 }
 if(!presentationPending(l)&&p.stop&&!l.finished){l.paused=true;p.stop=false;changed=true;}
 if(!presentationPending(l)&&(l.paused||l.finished))clearInterval(timer);
 if(changed)save();render();
}
function setAutoPause(kind,enabled){if(kind==='try')pauseOnTry=!!enabled;if(kind==='card')pauseOnCard=!!enabled;try{gameStorage.setItem('bdt-match-view',JSON.stringify({try:pauseOnTry,card:pauseOnCard}))}catch(e){}render()}
function autoPauseControls(){return `<fieldset class="auto-pause"><legend>Pause après la séquence</legend><label><input type="checkbox" ${pauseOnTry?'checked':''} onchange="setAutoPause('try',this.checked)"> Essai</label><label><input type="checkbox" ${pauseOnCard?'checked':''} onchange="setAutoPause('card',this.checked)"> Carton</label></fieldset>`}
function openMatchPlayer(side,id){
 const l=S.live;if(!l||![0,1].includes(side))return;
 const p=matchPlayer(l,side,id);if(!p)return;
 pauseMatch();syncMatchPresentation(l);
 const slot=l.sheets[side].on.indexOf(id),active=activePlayers(l,side).some(p=>p.id===id),mine=side===l.userSide;
 const choices=mine&&active&&slot>=0&&!l.finished?eligibleChanges(l,side,slot):[];
 modal=`<div class="modalback"><section class="modal playerdetail" role="dialog" aria-modal="true" aria-label="Joueur sur le terrain"><div class="row" style="margin-top:0"><span class="tag">${S.clubs[l.pair[side]].abbr} · ${p.pos}</span><button class="small" onclick="closeModal()">Fermer ×</button></div><h2>${visualEscape(p.name)}</h2><p>Condition : <strong>${Math.round(p.condition)}%</strong> · Note au poste : <strong>${roleNote(p)}</strong><br>Minutes jouées : ${Math.round(l.sheets[side].minutes[id]||0)}</p><div class="attributes">${Object.entries(ATTR).map(([key,label])=>`<div class="row"><span>${label}</span><strong>${Math.round(skill(p,key))}</strong></div>`).join('')}</div>${choices.length?`<label for="pitch-sub">Faire entrer à sa place</label><select id="pitch-sub" onchange="if(this.value)replaceMatchPlayer(${slot},this.value)"><option value="">Choisir un remplaçant…</option>${choices.map(c=>`<option value="${c.id}">${visualEscape(c.name)} · ${Math.round(c.condition)}%</option>`).join('')}</select>`:`<p class="help">${!mine?'Joueur adverse.':!active?'Ce joueur n’est plus présent sur le terrain.':l.finished?'Le match est terminé.':'Aucun remplacement disponible à ce poste.'}</p>`}<p class="help">${l.finished?'Le match est terminé.':'Le match reste en pause après fermeture.'}</p></section></div>`;render();
}
function replaceMatchPlayer(slot,id){const l=S.live;if(!l?.paused||l.finished)return;if(makeSub(l,l.userSide,slot,id)){modal=null;syncMatchPresentation(l);save();render();toast('Remplacement effectué.')}else toast('Ce remplacement n’est plus disponible.')}
