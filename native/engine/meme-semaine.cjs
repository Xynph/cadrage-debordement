'use strict';
// « Même chose que la semaine dernière » (idée du plan de route du 10/12/2026) : un clic reprend ce qui était réglé la
// semaine passée, l'entraînement et la composition.
//
// Historique : S.memeSemaine = {v:1, season, round, feuille:{lineup[15], reserves[8]}, entrainement:{mode, focus, charges,
// auto}}, posé au début de la clôture de chaque semaine de la carrière Monde (CDWorldCareer finishWeek : feuille et
// réglages tels que le manager les a laissés, avant la séance de la semaine). Une seule semaine est gardée. Les carrières
// d'avant n'ont pas la clé : rien à reprendre jusqu'à la fin de leur prochaine semaine, et rien d'autre ne change.
//
// Reprise (commande meme_semaine) :
//  - feuille : chaque maillot reprend le joueur d'alors s'il est encore au club, ni blessé ni suspendu, ni retenu ailleurs
//    (set_lineup refuserait de même) ; les autres places sont vidées, puis refaites comme le jeu le fait déjà
//    (viderIndisponiblesFeuille, repairSheet selon le mode de feuille du manager) ;
//  - entraînement, tant que la séance de la semaine n'est pas faite : charge de la semaine, préparation collective, charge
//    de chaque joueur encore valide (un blessé garde son plan de reprise), règle de l'intensité automatique ;
//  - le calendrier de séances est recopié dans la projection du calendrier (worker.cjs, commande meme_semaine).
// Aucune lecture hasardeuse : même état, même résultat.
const files=Object.freeze([]),commands=Object.freeze(['meme_semaine']);
function factory(){
 const obj=x=>!!x&&typeof x==='object'&&!Array.isArray(x);
 const check=(ok,m)=>{if(!ok)throw Error(m);};
 const MODES=['repos','normal','intense'],PLANS=['collective','repos','normal','intense'];
 const fn=name=>typeof globalThis[name]==='function'?globalThis[name]:null;
 const monde=()=>typeof S!=='undefined'&&!!S&&typeof CDWorldCareer!=='undefined'&&CDWorldCareer.active(S)&&!!S.clubs?.[S.club];
 const avantSaison=()=>typeof CDPreseason!=='undefined'&&!!CDPreseason.pending?.(S);
 const copie=x=>JSON.parse(JSON.stringify(x));
 const focusPermis=focus=>typeof COLLECTIVE_FOCI!=='undefined'&&typeof focus==='string'&&Object.prototype.hasOwnProperty.call(COLLECTIVE_FOCI,focus);

 // Début de la clôture de semaine : ce que le manager avait réglé.
 function retenir(){
  if(!monde()||avantSaison())return false;
  const equipe=S.clubs[S.club].players,plan=fn('physicalPlan'),charges={};
  if(plan)for(const p of equipe)if(p&&typeof p.id==='string'){const v=plan(p);if(PLANS.includes(v))charges[p.id]=v;}
  const regle=fn('intensiteAutoRegle');
  S.memeSemaine={v:1,season:S.season,round:S.round,
   feuille:{lineup:(S.lineup||[]).slice(0,15).map(id=>id??null),reserves:(S.reserves||[]).slice(0,8).map(id=>id??null)},
   entrainement:{mode:MODES.includes(S.training)?S.training:null,focus:focusPermis(S.collectiveFocus)?S.collectiveFocus:null,charges,auto:regle?regle():null}};
  return true;
 }

 // Reprise possible maintenant : un historique, hors match, saison en cours.
 function raison(){
  if(!monde())return 'hors-monde';
  if(!obj(S.memeSemaine))return 'aucune';
  if(S.live||S.phase==='ended'||avantSaison())return 'indisponible';
  return null;
 }
 function project(){
  if(typeof S==='undefined'||!S)return null;
  const r=raison();
  if(r==='hors-monde')return null;
  return {disponible:r===null,raison:r,seanceFaite:S.trained===true};
 }

 // Joueur du club apte à ce maillot (mêmes règles que set_lineup, hors permutation).
 function apte(id,place){
  if(typeof id!=='string')return false;
  const p=fn('player')?.(id);
  if(!p||!(fn('clubMatchEligible')?.(p)??!p.injury))return false;
  if(!(place<15?fn('slotEligible')?.(p,place):fn('benchEligible')?.(p,place-15))??true)return false;
  const mode=fn('feuilleMode')?.()??'historique';
  if(mode!=='historique'&&CDWorldCareer.clubReleaseOn?.(S,id))return false;
  return true;
 }
 function reprendreFeuille(m){
  const voulu=[...m.feuille.lineup,...m.feuille.reserves],vus=new Set();
  const tous=voulu.map((id,place)=>{
   if(!apte(id,place)||vus.has(id))return null;
   vus.add(id);return id;
  });
  const quota=typeof CDWorldJapanQuota!=='undefined'&&CDWorldJapanQuota.nominations?CDWorldJapanQuota.nominations(S,S.clubs[S.club],tous.slice(0,15),tous.slice(15),{partial:true}):true;
  if(!quota)return 0;
  S.lineup=tous.slice(0,15);S.reserves=tous.slice(15);
  fn('viderIndisponiblesFeuille')?.();
  fn('repairSheet')?.();
  // Un jeune appelé du centre qui n'a plus de place sur la feuille retourne au centre (comme set_lineup).
  if(typeof nativeSystems!=='undefined')nativeSystems.domain('espoirsMatch')?.returnOwn(S);
  return tous.filter(Boolean).length;
 }
 function reprendreEntrainement(e){
  if(!obj(e))return;
  if(MODES.includes(e.mode))S.training=e.mode;
  if(S.collectivePrepVersion===1&&focusPermis(e.focus))S.collectiveFocus=e.focus;
  const valide=fn('intensiteAutoValide');
  if(valide&&valide(e.auto))S.intensiteAuto=e.auto.slice();
  const regler=fn('setPhysicalPlan'),lire=fn('physicalPlan');
  if(regler&&lire&&obj(e.charges))for(const p of S.clubs[S.club].players){
   const v=e.charges[p.id];
   if(!PLANS.includes(v)||p.injury||lire(p)===v)continue;
   regler(p,v);
  }
 }
 function execute(command,payload){
  check(command==='meme_semaine'&&(payload===undefined||obj(payload)),'Commande invalide.');
  const r=raison();
  check(r===null,r==='aucune'?'Aucune semaine à reprendre.':'Reprise indisponible pendant un match, l’avant-saison ou après la saison.');
  const m=S.memeSemaine;
  if(S.trained!==true)reprendreEntrainement(m.entrainement);
  const joueurs=reprendreFeuille(m);
  return {memeSemaine:{season:m.season,round:m.round,joueurs}};
 }
 function validate(s){
  const m=s?.memeSemaine;
  if(m===undefined)return true;
  const liste=(a,n)=>Array.isArray(a)&&a.length===n&&a.every(id=>id===null||typeof id==='string');
  check(obj(m)&&m.v===1&&Number.isInteger(m.season)&&Number.isInteger(m.round)&&obj(m.feuille)&&liste(m.feuille.lineup,15)&&liste(m.feuille.reserves,8)
   &&obj(m.entrainement)&&(m.entrainement.mode===null||MODES.includes(m.entrainement.mode))&&(m.entrainement.focus===null||typeof m.entrainement.focus==='string')
   &&obj(m.entrainement.charges)&&Object.values(m.entrainement.charges).every(v=>PLANS.includes(v))
   &&(m.entrainement.auto===null||Array.isArray(m.entrainement.auto)&&m.entrainement.auto.length===5&&m.entrainement.auto.every(v=>MODES.includes(v))),'Semaine passée invalide.');
  return true;
 }
 function installHooks(){return true;}
 return {project,validate,execute,installHooks,retenir,raison};
}
module.exports={files,commands,factory};
