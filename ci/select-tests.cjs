'use strict';

// Sélection de développement. La politique des pull requests est dans test-coverage.cjs.
const fs=require('node:fs');
const path=require('node:path');
const root=path.resolve(__dirname,'..');
// Mode Monde uniquement : les suites à ancien mode de carrière (CD_MODES_HERITES) ne sont jamais sélectionnées.
const legacy=require('./legacy-modes.cjs').legacySuites();
const onDisk=fs.readdirSync(path.join(root,'tests'))
 .filter(name=>name.endsWith('.cjs')&&name!=='harness.cjs')
 .map(name=>'tests/'+name).sort();
const allTests=onDisk.filter(file=>!legacy.has(file));

const name=key=>'tests/'+key+'.cjs';
const dependencies={
 'dist/manager-mobility.js':['manager-mobility','manager-mobility-world-clubs','world-career','career-integration','saves','ai-roster-cycle'],
 'dist/rugby.js':['match-trace-remplacement','match-remontees-tardives','match-consignes-direct','match-consigne-montre','match-niveau-poste','match-niveau-poste-melee','match-lois-completes','match-ia-decisions','match-defense-regroupee','match-recit-coherent','match-conquete','arbitrage-fin','incidents-match','fin-de-periode','cartons-realistes','meteo-veille','jugement-staff-lot2','avis-staff-feuille','derbys-monde','meteo-match','consignes-individuelles','jugement-staff','match-regles','match-rating-curve','match-realite-championnats','v40-match-cockpit','v39-team-dynamics','rugby','match-penalite-main','discipline','frontrow','match-rules','matchflow','goalkicking','opposition','v19-advantage','v20-numerical-ai','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','saves','v27-physical-load','v28-collective-preparation','v29-focused-development','v30-recruitment-intelligence','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/frontrow.js':['incidents-match','frontrow','discipline','match-rules','rugby','saves'],
 'dist/restarts.js':['match-notes-effets','match-remplacants','match-remontees-tardives','match-consignes-direct','match-consigne-montre','match-niveau-poste','match-niveau-poste-melee','match-lois-completes','match-fautes-main-avantage','match-jeu-au-pied','match-defense-regroupee','match-temps-forts-pied','match-recit-coherent','arbitrage-fin','derbys-monde','meteo-match','consignes-individuelles','match-regles','restarts','match-rules','rugby','saves','v28-collective-preparation'],
 'dist/arbitrage.js':['arbitrage-fin','cartons-realistes','discipline','hierarchie-penalites-monde','match-actions','match-direct','rugby','saves'],
 'dist/matchflow.js':['match-remplacants','match-consignes-direct','match-consigne-montre','match-lois-completes','match-fautes-main-avantage','match-recit-coherent','match-temps-forts-pied','fin-de-periode','meteo-veille','meteo-match','fatigue-phases-arretees','match-regles','matchflow','match-penalite-main','rugby','saves'],
 'dist/tactical-plans.js':['match-notes-effets','match-equilibre-consignes','match-consignes-direct','match-consigne-montre','match-ia-decisions','match-jeu-au-pied','match-defense-regroupee','meteo-match','match-regles','tactical-plans','v20-numerical-ai','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','saves'],
 'dist/opposition.js':['match-remplacants','match-ia-decisions','plan-adverse','jugement-staff-lot2','fatigue-phases-arretees','opposition','v20-numerical-ai','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','saves','v27-physical-load'],
 'dist/saves.js':['meteo-match','manager-mobility','ai-roster-cycle','world-career','career-integration','v39-team-dynamics','v38-individual-objectives','v36-satisfaction','saves','v20-numerical-ai','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','frontrow','match-rules','v27-physical-load','v28-collective-preparation','v29-focused-development','v30-recruitment-intelligence','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'native/engine/finisseurs.cjs':['finisseurs','finisseurs-2','finisseurs-3','match-arrets','native-match-talks','saves'],
 'dist/match-pilotage.js':['match-notes-effets','match-equilibre-consignes','match-consignes-direct','match-consigne-montre','match-arrets','match-cris-joueur','match-pilotage','match-moral','match-staff-roles','cartons-realistes','native-match-talks','arbitre-veille','avant-match-donnees','plan-adverse','saves'],
 'dist/match-actions.js':['match-recit-coherent','match-staff-roles','jugement-staff-lot2','avis-staff-feuille','raisons-staff','consignes-individuelles','jugement-staff','match-actions','rugby','v19-advantage'],
 'dist/match2d.js':['v40-match-cockpit','match2d','lineout-side','lineout-geometry','lineout-approach','match3d-penalite-defense','match3d-penalite-rapide','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif'],
 'dist/playbook.js':['playbook','tactical-plans','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','saves'],
 'dist/match-preparation.js':['preparation','saves','v28-collective-preparation'],
 'dist/manager.js':['ai-roster-cycle','world-career','career-integration','manager','saves','v30-recruitment-intelligence','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/manager-squad.js':['manager','saves','v27-physical-load','v29-focused-development','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/development.js':['ai-roster-cycle','career-integration','v36-satisfaction','development','saves','v27-physical-load','v29-focused-development','v30-recruitment-intelligence','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/economy.js':['ai-roster-cycle','career-integration','v38-individual-objectives','v36-satisfaction','economy','saves','v30-recruitment-intelligence','v31-finance-forecasts','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/world-data.js':['rugby','development','economy','saves'],
 'dist/season-label.js':['season-label','saves','world-champ-worker'],
 'dist/storage.js':['offline','saves'],
 'dist/game.js':['manager-mobility','world-career','career-integration','v40-match-cockpit','v39-team-dynamics','v38-individual-objectives','v36-satisfaction','manager','match2d','preparation','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','saves','v27-physical-load','v28-collective-preparation','v29-focused-development','v30-recruitment-intelligence','v31-finance-forecasts','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/style.css':['match2d','v21-numerical-advice','v22-tactical-comparison','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif','v27-physical-load','v29-focused-development','v30-recruitment-intelligence','v31-finance-forecasts','v32-succession-planning','v33-contract-renewals','v34-counteroffers','v35-salary-demand'],
 'dist/index.html':['manager-mobility','ai-roster-cycle','world-career','career-integration','offline','v21-numerical-advice','v23-local-zones','v24-four-zones','v25-whatif','v26-dual-whatif']
};
const helpers=new Set(['ci/select-tests.cjs','ci/legacy-modes.cjs','.github/workflows/tests.yml']);
function selectTests(files,available=allTests){
 const valid=new Set(available),chosen=new Set();
 const all=()=>[...valid].sort();
 const include=names=>{
  for(const test of names){
   const p=test.startsWith('tests/')?test:name(test);
   if(legacy.has(p))continue; // Suite exclue (ancien mode) : jamais sélectionnée
   if(!valid.has(p))return false;
   chosen.add(p);
  }
  return true;
 };
 if(!Array.isArray(files)||!files.length)return all(); // Diff absent : ne pas sauter les tests
 for(let raw of files){
  if(typeof raw!=='string')return all();
  const file=raw.trim();
  if(!file)continue;
  if(file==='AGENTS.md'||file==='README.md'||file==='DEVELOPPEMENT.md'||file.startsWith('docs/'))continue;
  if(file.startsWith('tests/')){
   if(legacy.has(file))continue; // Suite exclue (ancien mode) : rien à exécuter
   if(file==='tests/harness.cjs'||!valid.has(file))return all();
   chosen.add(file);continue;
  }
  if(helpers.has(file)||file.startsWith('.github/workflows/')){
   if(!include(['ci-selection']))return all();
   continue;
  }
  if(file.startsWith('dist/')){
   const deps=dependencies[file];
   if(!deps||!include(deps))return all(); // Nouveau fichier : couverture totale
   continue;
  }
  if(file.startsWith('offline/')){
   if(!include(['offline','saves']))return all();
   continue;
  }
  return all(); // Changement inconnu : prudence
 }
 return [...chosen].sort();
}
module.exports={selectTests,allTests,dependencies};
if(require.main===module){
 if(process.argv.length!==3){console.error('Usage : node ci/select-tests.cjs <fichier-des-chemins-modifiés>');process.exit(2);}
 const changed=fs.readFileSync(process.argv[2],'utf8').split(/\r?\n/).filter(Boolean);
 for(const test of selectTests(changed))console.log(test);
}
