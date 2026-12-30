'use strict';
// Réputation du manager, avant et après la règle du parcours (native/engine/reputation-manager.cjs), sur des parcours types.
//   node scripts/mesure-reputation.cjs
// Monde réel du jeu (réputations, finances, bancs) ; place, confiance et faits de chaque saison sont posés, puis les vraies
// fonctions du jeu répondent : réputation, clubs qui accepteraient une candidature, clubs prêts à écrire à un manager renvoyé.
const {context}=require('../tests/monde-harness.cjs');
const c=context(4242,{club:29,console:false,selections:true,career:{detailedLeagues:[]},bridge:{dailyCalendar:true,mandatoryPress:false,renvoiManager:true,jugementSaison:true,reputationParcours:true}});
const lire=code=>JSON.parse(c.run('JSON.stringify(('+code+')??null)'));
c.run(`globalThis.vraisRangs=managerMobilityRankIds;managerMobilityRankIds=function(id){const l=vraisRangs(id);if(!globalThis.rangPose||!l.includes(S.club))return l;const r=l.filter(x=>x!==S.club);r.splice(rangPose-1,0,S.club);return r;}`);
const clubs=lire("S.clubs.map(c=>({id:c.id,lid:CDWorldCareer.leagueId(S,c.id),rep:worldClub(c.id).reputation}))");
const de=(lid,k)=>{const l=clubs.filter(x=>x.lid===lid).sort((a,b)=>b.rep-a.rep);return l[Math.min(l.length-1,k)].id;};
const petit=de('accession',10),promu=petit,grand=de('elite',1),moyen=de('elite',8);
// [saison, club, place, confiance, faits] ; renvoi : le conseil le renvoie à la fin de cette saison.
const PARCOURS={
 'Petit club qui monte':[[1,petit,5,70,['depasse']],[2,petit,1,95,['titre_d2','montee','depasse']],[3,promu,11,60,['maintien']],[4,promu,8,70,['depasse']],[5,promu,5,85,['depasse']]],
 'Grand club qui gagne':[[1,grand,2,75,['finale']],[2,grand,1,95,['titre']],[3,grand,1,100,['titre','europe']],[4,grand,3,80,[]],[5,grand,1,95,['titre']]],
 'Manager renvoyé':[[1,moyen,9,50,[]],[2,moyen,13,20,['rate'],true]],
 'Champion, puis renvoyé':[[1,grand,1,95,['titre']],[2,grand,1,95,['titre']],[3,grand,9,22,['rate'],true]],
 'Dix saisons moyennes':Array.from({length:10},(_,i)=>[i+1,moyen,[8,9,7,10,8,9,6,9,8,8][i],[55,50,60,45,52,50,64,50,54,55][i],i===6?['depasse']:[]]),
};
const base=c.checkpoint(),P=require('../native/engine/reputation-manager.json').points;
function mesurer(saisons,i,regle){
 c.restore(base);
 const [saison,club,rang,trust,,renvoi]=saisons[i],vecu=saisons.slice(0,i+1);
 const etat=regle?{version:1,ete:null,lettres:[],saisons:vecu.map(([n,id,,,f])=>({saison:n,club:id,faits:f,points:f.map(k=>P[k])}))}:null;
 return lire(`(()=>{S.season=${saison};S.club=${club};S.trust=${trust};globalThis.rangPose=${rang};S.renvoi.club=${club};S.renvoi.saison=${saison};
  ${etat?'S.parcoursManager='+JSON.stringify(etat):'delete S.parcoursManager'};
  const ouverts=()=>S.clubs.filter(x=>managerMobilityOutlook(x.id)?.accepted).length;
  const out={reputation:managerMobilityProfile(),mot:nativeSystems.domain('reputationManager').mot(managerMobilityProfile()),clubs:ouverts()};
  if(${!!renvoi}){nativeSystems.domain('renvoiManager').renvoyer('confiance');
   const l=nativeSystems.domain('renvoiManager').candidats(S);out.apresRenvoi={reputation:managerMobilityProfile(),clubsAEcoute:ouverts(),clubsQuiEcrivent:l.length,meilleur:l.length?Math.max(...l.map(id=>worldClub(id).reputation)):null};}
  return out;})()`);
}
const lignes=[];
for(const [nom,saisons] of Object.entries(PARCOURS))saisons.forEach((x,i)=>{
 const a=mesurer(saisons,i,false),b=mesurer(saisons,i,true);
 lignes.push({parcours:nom,saison:x[0],faits:x[4].join('+')||'—',avant:a,apres:b});
});
console.log('| Parcours | Saison | Faits | Réputation avant | après | Clubs à l’écoute avant | après |\n|---|---|---|---|---|---|---|');
for(const l of lignes)console.log(`| ${l.parcours} | ${l.saison} | ${l.faits} | ${l.avant.reputation} ${l.avant.mot} | ${l.apres.reputation} ${l.apres.mot} | ${l.avant.clubs} | ${l.apres.clubs} |`);
console.log('\n| Après le renvoi | Réputation avant | après | Clubs qui acceptent avant | après | Clubs prêts à écrire avant | après | Le plus coté avant | après |\n|---|---|---|---|---|---|---|---|---|');
for(const l of lignes)if(l.avant.apresRenvoi){const a=l.avant.apresRenvoi,b=l.apres.apresRenvoi;console.log(`| ${l.parcours} | ${a.reputation} | ${b.reputation} | ${a.clubsAEcoute} | ${b.clubsAEcoute} | ${a.clubsQuiEcrivent} | ${b.clubsQuiEcrivent} | ${a.meilleur} | ${b.meilleur} |`);}
c.close();
