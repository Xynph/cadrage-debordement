'use strict';
// Entraînement et centre de formation à vrais choix (audit du 22/12/2026, points 6 et 8). Actif seulement avec
// `S.choixFormation===1`, posé à la création d'une carrière (marque de journal `choixFormation`, worker.cjs) : les carrières
// déjà commencées gardent leurs règles. Valeurs de jeu : choix-formation.json.
//  - semaine d'entraînement (calendar-planning.cjs) : une famille de séances répétée apporte de moins en moins ;
//  - accompagnement et spécialisation d'un jeune : même quantité de progression, vers des qualités différentes
//    (entrainement-cible.cjs, vecteurs ci-dessous) ;
//  - stage U20 : de l'expérience contre des semaines de fraîcheur, donc de temps de jeu (espoirs-parcours-v78-v81.js) ;
//  - jeune convoité : il peut partir s'il n'est ni fidélisé ni sous contrat Espoir après la saison (academy.cjs).
const fs=require('node:fs'),path=require('node:path');
const REGLES=require('./choix-formation.json');
// Injecté tel quel dans la VM (globalThis.CDChoixFormation) : lu par les modules de dist/ comme par ceux du moteur.
function fabrique(REGLES){
 const actif=s=>!!s&&s.choixFormation===1;
 // Progression de la semaine en % (programme-semaine.cjs) : écart à la semaine moyenne du staff, multiplié par `pente`.
 function progression(s,v){
  if(!actif(s))return v;
  const {moyenneStaff,pente}=REGLES.entrainement.progression;return moyenneStaff+(v-moyenneStaff)*pente;
 }
 // Familles de qualités poussées chez ce jeune du centre : [[liste de qualités, part]…] ; [] sans choix ou sans la règle.
 function familles(s,p){
  if(!actif(s)||!p||!(s.development?.academy||[]).includes(p))return [];
  const out=[],suivi=(s.v72Youth?.mentors||[]).find(x=>x.id===p.id&&x.season===s.season),programme=(s.v90to94?.profiles||[]).find(x=>x.id===p.id)?.program;
  const a=REGLES.accompagnement,b=REGLES.specialisation;
  if(suivi&&a.familles[suivi.focus])out.push(['a:'+suivi.focus,a.familles[suivi.focus],a.part]);
  if(programme&&b.familles[programme])out.push(['s:'+programme,b.familles[programme],b.part]);
  return out;
 }
 return Object.freeze({REGLES,actif,progression,familles});
}
const source=()=>'globalThis.CDChoixFormation=('+fabrique.toString()+')('+fs.readFileSync(path.join(__dirname,'choix-formation.json'),'utf8')+');';
module.exports={REGLES,fabrique,get prelude(){return source();}};
