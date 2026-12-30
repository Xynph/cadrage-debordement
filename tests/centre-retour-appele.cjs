'use strict';
// Centre plein et jeune appelé avec les pros (partie bloquée en août de la 4e saison, docs/bilan-dix-saisons-20261230.md) : la
// nouvelle génération remplit les 75 places pendant qu'il est avec l'équipe première, il revient, le centre compte 76 jeunes.
// La partie doit continuer, s'enregistrer et se rouvrir ; la génération suivante, elle, ne dépasse toujours pas 75.
const assert = require('node:assert/strict'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');
const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-centre-plein-'));
const options = { testVm: true, dataDir, centreActif: true, journal: true };
let jeu = M.ouvrir(options);
const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify((' + s + ')??null)'));
try {
  jeu.regler(M.creer(jeu, 29));
  // Quatre jeunes (le plus que la feuille en appelle) avec les pros, puis un centre rempli jusqu'à 75.
  const n = lire(`(()=>{
    const d=S.development,own=S.clubs[S.club];let serie=90000;
    const remplir=()=>{while(d.academy.length<75){const p=academyPlayer(S.club,serie%15,S.season,serie++,false,own);p.age=18+serie%3;d.academy.push(p);}};
    remplir();
    for(const p of d.academy.filter(p=>p.age>=18).slice(0,4)){d.academy.splice(d.academy.indexOf(p),1);p.espoirLoan='rencontre-passee';p.academy=false;p.contractEnd=S.season;own.players.push(p);}
    remplir();
    return [d.academy.length,own.players.filter(p=>p.espoirLoan).length,nativeSystems.domain('espoirsMatch').returnOwn(S,'all'),d.academy.length];
  })()`);
  assert.deepEqual(n, [75, 4, 4, 79], 'les appelés reviennent dans un centre plein');
  let m = jeu.regler(jeu.call('save'));
  const texte = jeu.call('export').meta.exportText;
  const jour = m.meta.calendarToday;
  m = jeu.regler(jeu.call('advance_day', { fromDate: jour }));
  assert.ok(m.meta.calendarToday > jour, 'Continuer avance');
  jeu.regler(jeu.call('save')); jeu.fermer();
  jeu = M.ouvrir(options);
  assert.equal(jeu.call('snapshot').meta.calendarToday, m.meta.calendarToday, 'partie rouverte au même jour');
  assert.equal(lire('S.development.academy.length'), 79);
  jeu.regler(jeu.call('import', { text: texte }));
  assert.equal(lire('S.development.academy.length'), 79, 'sauvegarde importée');
  // La génération suivante ne prend que les places libres sur 75.
  assert.equal(lire(`(()=>{const g=CDNativeAcademyGroups,d=S.development;S.academyIntake={version:1,season:S.season,players:g.proposal(S,S.clubs[S.club],d.academy,new Set(d.academy.map(p=>p.id)))};g.settleIntake(S);return d.academy.length;})()`), 79, 'aucune arrivée au-delà de 75');
} finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
console.log('centre plein au retour des appelés : la partie continue');
