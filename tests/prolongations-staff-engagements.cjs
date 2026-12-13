'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
try {
  creer(jeu, 58);
  const { run, seed } = jeu.bridge.vm;
  const avant = seed();
  const resultats = JSON.parse(run(`JSON.stringify((()=>{
    S.season=4;S.round=31;
    const c=club(),ds=dsContratsDirecteur(),autre=S.clubs[59];
    c.cash=1000000;
    const joueurs=c.players.filter(p=>p.age+1<(p.dev?.retireAge??40));
    const cadre=joueurs.filter(p=>p.age>=24&&p.age<=30).sort((a,b)=>roleNote(b)-roleNote(a)).find(p=>{
      const ancien=p.salary;p.salary=3500;const demande=askingWage(p,'renew');p.salary=ancien;
      return demande===3500&&dsContratsVue(p,ds.evaluation).estime>=c.base-6;
    });
    if(!cadre)throw Error('Cadre éligible à 3 500 € attendu dans la fixture.');
    for(const p of c.players)p.contractEnd=3;
    const restants=joueurs.filter(p=>p!==cadre),sortant=restants[0];
    for(const p of restants){p.contractEnd=5;p.salary=1000;}
    sortant.salary=3000;
    restants[1].salary+=45000-restants.reduce((total,p)=>total+p.salary,0);
    cadre.salary=3500;
    const recrue=autre.players.find(p=>p.contractEnd===1);
    recrue.contractEnd=S.season;
    const jour=CDWorldCareer.calendarToday(S),arrivee=calArrivee();
    const pre=(p,sens)=>({id:'pre-1',sens,etat:'signe',clubId:c.id,playerId:p.id,nom:p.name,pos:p.pos,
      autreId:autre.id,autre:autre.name,salaire:3000,annees:2,prime:0,date:jour,echeance:jour,arrivee,saison:S.season});

    function scenario(precontrat,vente){
      cadre.contractEnd=S.season;c.cash=1000000;
      S.manager.contractDesk={season:S.season,decisions:[]};
      const calendrier=calEtat(true);calendrier.seq=1;calendrier.preContrats=precontrat?[precontrat]:[];
      venteEtat(true).accords=vente?[{bascule:true,clubId:c.id,playerId:sortant.id,buyer:autre.id}]:[];
      const limites=dsContratsLimites(),demande=askingWage(cadre,'renew');
      dsContratsTrancher(false);
      const decision=S.manager.contractDesk.decisions.find(x=>x.id===cadre.id);
      const resultat={decision:decision?.d??null,raison:decision?.raison??null,prime:1000000-c.cash,demande,...limites};
      S.manager.contractDesk.decisions=[{id:cadre.id,d:'libere',etat:'actif'}];cadre.contractEnd=S.season;
      resultat.forcer=dsContratsRefus('forcer',cadre.id);
      return resultat;
    }

    return {jour,ligue:budgetLigue(c.id),masse:restants.reduce((total,p)=>total+p.salary,0),
      sans:scenario(null,false),arrivee:scenario(pre(recrue,'arrivee'),false),
      arriveeEtVente:scenario(pre(recrue,'arrivee'),true),departDuCadre:scenario(pre(cadre,'depart'),false)};
  })())`));
  const { sans, arrivee, arriveeEtVente, departDuCadre } = resultats;
  assert.equal(resultats.ligue, 'srp');
  assert.match(resultats.jour, /^2030-03-/u);
  assert.equal(resultats.masse, 45000);
  assert.equal(sans.demande, 3500);
  assert.equal(sans.plafond * 52, 2600000);
  assert.ok(sans.limite >= 48500, 'budget suffisant pour la prolongation sans recrue');
  assert.equal(sans.decision, 'prolonge', 'sans précontrat signé, 48 500 € par semaine sont autorisés');
  assert.equal(sans.prime, 7000);
  const masseAvecArrivee = (resultats.masse + 3000 + (arrivee.decision === 'prolonge' ? arrivee.demande : 0)) * 52;
  assert.equal(masseAvecArrivee, 2496000, 'avec le précontrat signé, le cadre doit partir pour respecter le plafond');
  assert.equal(arrivee.decision, 'libere');
  assert.equal(arrivee.raison, 'plafond');
  assert.equal(arrivee.prime, 0);
  assert.match(arrivee.forcer, /plafond salarial de la ligue/u);
  assert.equal(arriveeEtVente.decision, 'prolonge', 'la vente conclue libère les 3 000 € par semaine');
  assert.equal(arriveeEtVente.forcer, '');
  assert.equal(departDuCadre.decision, null, 'le cadre déjà engagé ailleurs ne peut plus être prolongé');
  assert.notEqual(departDuCadre.forcer, '');
  assert.equal(seed(), avant, 'la décision ne tire aucun nombre aléatoire');
  console.log('Pacifique S4 : prolongation sans recrue et avec vente signée, refus au plafond avec recrue seule, départ signé respecté.');
} finally {
  jeu.fermer();
}
