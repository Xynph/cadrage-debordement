'use strict';
// Bilan court d'une séance faite (décision de Léo, 30/12/2026 : « à la place de Séance terminée, qui a progressé, qui est
// fatigué »), lu par le fil de « Continuer » (native/godot/ui/continue_progress.gd). Lecture seule, sans tirage.
//  - Progrès : hausse réelle d'une qualité depuis le relevé du lundi (releve-qualites.cjs), dite par la séance qui travaille cette
//    qualité pour ce joueur (avants ou arrières, entrainement-cible.cjs). Le moteur donne la progression de la semaine le matin du
//    match (trainWeek) : avant, aucun progrès n'est annoncé.
//  - Fatigue : condition du jour sous SEUIL_FATIGUE, dite une fois par semaine, par la première séance physique.
//  - Rien n'a bougé : pas de bilan, l'écran garde le nom de la séance. Un joueur n'est cité qu'une fois par semaine.
// La tournure tourne avec la semaine et le rang de la séance : même partie rechargée, même texte.
const files=Object.freeze([]),commands=Object.freeze([]);
function factory(){
 const JOUR=864e5,SEUIL_GAIN=2,SEUIL_FATIGUE=75,PHYSIQUES=new Set(['strength','speed','team','skills']);
 const EN={passing:'à la passe',receiving:'à la réception',offload:'dans les passes après contact',tackling:'au plaquage',jackal:'au grattage',ruckClearout:'au déblayage',ballCarry:'balle en main',evasion:'dans le un contre un',
  kickDistance:'au pied',kickAccuracy:'dans la précision au pied',goalAccuracy:'face aux perches',ballHandling:'dans la tenue du ballon',decisions:'dans la prise de décision',anticipation:'dans l’anticipation',vision:'dans la lecture du jeu',
  positioning:'dans le placement',composure:'dans le sang-froid',discipline:'côté discipline',teamwork:'dans le jeu collectif',leadership:'en leadership',workRate:'dans l’activité',acceleration:'au démarrage',topSpeed:'en vitesse de pointe',
  agility:'en agilité',explosiveness:'en explosivité',strength:'en force',endurance:'en endurance',jumping:'en détente',scrumTechnique:'en mêlée',hooking:'au talonnage',lineoutThrow:'au lancer',lineoutJump:'en touche',lineoutLift:'au soutien en touche',
  maul:'dans les mauls',kickChase:'à la poursuite du ballon',aerialAbility:'sous les ballons hauts'};
 const MOTS={
  progres:['{a} progresse {q}.','Du mieux {q} pour {a}.','{Q}, {a} monte.','Le travail paie {q} pour {a}.','{a} fait mieux que lundi {q}.','Bonne semaine {q} pour {a}.','On voit {a} progresser {q}.','Un pas de plus {q} pour {a}.'],
  progresDeux:['{a} et {b} progressent {q}.','Du mieux {q} pour {a} et {b}.','{Q}, {a} et {b} montent.','Le travail paie {q} pour {a} et {b}.','{a} et {b} font mieux que lundi {q}.','Bonne semaine {q} pour {a} et {b}.','On voit {a} et {b} progresser {q}.','Un pas de plus {q} pour {a} et {b}.'],
  fatigue:['{a} accuse le coup ({c} %).','{a} a les jambes lourdes.','{a} a besoin de souffler.','{a} tire la langue, {c} % de condition.','À surveiller, {a} est fatigué.','Réservoir bas pour {a} ({c} %).','{a} n’a pas encore récupéré.','Émoussé, {a} est à {c} %.'],
  fatigueDeux:['{a} et {b} accusent le coup.','{a} et {b} ont les jambes lourdes.','{a} et {b} ont besoin de souffler.','{a} et {b} tirent la langue.','À surveiller, {a} et {b} sont fatigués.','Réservoir bas pour {a} et {b}.','{a} et {b} n’ont pas encore récupéré.','Émoussés : {a} et {b}.']
 };
 const nom=p=>typeof staffReasonName==='function'?staffReasonName(p):p.name;
 const plus=(d,n)=>new Date(Date.parse(d+'T00:00:00Z')+n*JOUR).toISOString().slice(0,10);
 // `seances` : séances du calendrier [{id, date, kind, q:{avants, arrieres}}] ; `today` : jour de la carrière. Rend {id: phrase}.
 function lire(s,seances,today){
  const lundi=s?.releveQualites?.s,out={};
  if(!lundi||!Array.isArray(seances)||typeof CDReleveQualites==='undefined'||s.preseason)return out;
  const club=s.clubs?.[s.club];if(!club||s.national?.role?.club===false)return out;
  const ce=(()=>{const t=Date.parse(today+'T00:00:00Z');return new Date(t-((new Date(t).getUTCDay()+6)%7)*JOUR).toISOString().slice(0,10);})();
  const faites=seances.filter(x=>x.date<today&&x.date>=(lundi<ce?lundi:ce)).sort((a,b)=>a.date<b.date?-1:a.date>b.date?1:0);
  if(!faites.length)return out;
  const absent=p=>{try{return CDWorldCareer.clubReleaseOn(s,p.id,today);}catch(e){return false;}};
  const presents=club.players.filter(p=>!p.injury&&!absent(p));
  const gains=[];
  for(const p of presents){
   const r=CDReleveQualites.semaines(p).at(-1),v=r?.lundi===lundi?CDReleveQualites.valeurs(p):null;if(!v)continue;
   const g=CDReleveQualites.CLES.map((k,i)=>[k,Math.round(v[k]*10)-r.dix[i]]).filter(x=>x[1]>=SEUIL_GAIN);
   if(g.length)gains.push({p,g:new Map(g)});
  }
  const cites=new Set(),dites=new Set(),rangSemaine=Math.floor(Date.parse(lundi)/JOUR/7)*3;let k=0;
  const dire=(genre,x,y,q,c)=>MOTS[y?genre+'Deux':genre][(rangSemaine+k++)%8].replace('{a}',nom(x)).replace('{b}',y?nom(y):'').replace('{q}',q||'').replace('{Q}',q?q.charAt(0).toUpperCase()+q.slice(1):'').replace('{c}',c??'');
  // Progrès : les séances de la semaine relevée seulement.
  for(const x of faites.filter(x=>x.date<=plus(lundi,6))){
   let best=null;
   for(const {p,g} of gains){
    if(cites.has(p.id))continue;
    for(const q of x.q?.[p.fam<=3?'avants':'arrieres']||[]){
     const n=g.get(q);if(!n)continue;
     // Qualité pas encore citée d'abord, puis la plus forte hausse.
     const score=n+(dites.has(q)?0:100);if(!best||score>best.score||score===best.score&&p.id<best.p.id)best={p,q,n,score};
    }
   }
   if(!best)continue;
   cites.add(best.p.id);dites.add(best.q);
   const cote=best.p.fam<=3,autre=gains.filter(({p,g})=>!cites.has(p.id)&&p.fam<=3===cote&&g.get(best.q)>=best.n).sort((a,b)=>a.p.id<b.p.id?-1:1)[0]?.p;
   if(autre)cites.add(autre.id);
   out[x.id]=dire('progres',best.p,autre,EN[best.q]);
  }
  // Fatigue : la première séance physique de la semaine en cours, tant qu'elle est toute fraîche (la condition est celle du jour).
  const premiere=faites.find(x=>PHYSIQUES.has(x.kind)&&x.date>=ce);
  if(premiere&&!out[premiere.id]&&premiere.date>=plus(today,-2)){
   const vides=presents.filter(p=>Math.round(p.condition)<SEUIL_FATIGUE&&!cites.has(p.id)).sort((a,b)=>a.condition-b.condition||(a.id<b.id?-1:1));
   if(vides.length)out[premiere.id]=dire('fatigue',vides[0],vides[1],null,Math.round(vides[0].condition));
  }
  return out;
 }
 return {project(){return null;},validate(){return true;},execute(){throw Error('Bilan de séance : aucune commande.');},installHooks(){return true;},lire,MOTS,EN};
}
module.exports={files,commands,factory};
