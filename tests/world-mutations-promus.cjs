'use strict';
// Mutations des promus (S.mutationsPromus, marque mutationsPromus) : la montée acquise, un club géré achète aussi à d'autres
// clubs, avec sa trésorerie et sa limite de salaires ; une carrière sans la règle garde son ancien été, au bit près.
const assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const reglages = require('../native/engine/affaires-transferts.json').divisionChangee;

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-promus-'));
const options = { mutationsPromus: true, reglesOfficielles: true, journal: true, testVm: true, dataDir };
let jeu = ouvrir(options);
try {
  creer(jeu, 14);
  const marque = () => jeu.bridge.vm.run('S.mutationsPromus');
  assert.equal(marque(), 1, 'carrière créée avec la règle');
  jeu.fermer();
  jeu = ouvrir(options);
  jeu.call('snapshot');
  assert.equal(marque(), 1, 'règle gardée à la reprise');

  const { vm } = jeu.bridge, lire = src => JSON.parse(vm.run('JSON.stringify(' + src + ')'));
  const [dernier, promu] = lire('[S.worldMode.leagues.elite.members.at(-1),S.worldMode.leagues.accession.members.filter(id=>id!==S.club).sort((a,b)=>S.clubs[a].base-S.clubs[b].base)[4]]');
  preparerFin(jeu, { dernierClub: dernier, premierClub: promu });
  const fin = vm.etat();
  const bascule = regle => {
    vm.reprendre(fin);
    vm.run(regle ? 'S.mutationsPromus=1' : 'delete S.mutationsPromus');
    // Un promu aux comptes sains (décor) ; caisses et effectifs juste avant et juste après les achats, achats relevés un par un.
    vm.run(`globalThis.__m=null;globalThis.__origine??=aiRosterMutationsPromus;
      aiRosterMutationsPromus=function(mouvements){
       const photo=()=>S.clubs.map(c=>({cash:c.cash,ids:c.players.map(p=>p.id),libres:S.economy.freeAgents.length,force:c.players.map(p=>p.rating).sort((a,b)=>b-a).slice(0,23).reduce((n,x)=>n+x,0)/23}));
       S.clubs[${promu}].cash=3e6;
       const avant=photo(),n=__origine(mouvements),c=S.clubs[${promu}];
       __m={n,avant,apres:photo(),promus:[...mouvements].filter(x=>x[1]===1&&x[0]!==S.club).map(x=>x[0]),
        masse:aiRosterPayroll(c),limite:aiRosterWageLimit(c),places:professionalCapacity(c)-c.players.length,notes:Object.fromEntries(S.clubs.flatMap(x=>x.players.map(p=>[p.id,p.rating]))),
        titulaires:S.worldMode.leagues.elite.members.filter(id=>!mouvements.has(id)).flatMap(id=>aiRosterTitulaires(S.clubs[id]).filter(Boolean).map(p=>p.rating)),club:S.club};return n;};`);
    vm.run('advanceSeason()');
    assert.equal(vm.run(`S.worldMode.leagues.elite.members.includes(${promu})`), true);
    return lire('__m');
  };

  const sans = bascule(false);
  assert.equal(sans.n, 0, 'sans la règle, aucun achat');
  assert.deepEqual(sans.avant, sans.apres, 'sans la règle, rien ne bouge');

  const m = bascule(true), promus = new Set(m.promus);
  assert.deepEqual(m.avant, sans.avant, 'même été jusqu’aux achats');
  const partis = m.avant.map((c, i) => c.ids.filter(id => !m.apres[i].ids.includes(id))), venus = m.apres.map((c, i) => c.ids.filter(id => !m.avant[i].ids.includes(id)));
  const achats = venus[promu];
  assert.ok(achats.length >= 2 && achats.length <= reglages.mutations.signatures[1], 'achats du promu : ' + achats.length);
  assert.equal(venus.flat().length, m.n);
  m.avant.forEach((c, i) => {
    if (promus.has(i)) { assert.ok(venus[i].length <= reglages.mutations.signatures[1]); if (venus[i].length) assert.ok(m.apres[i].cash >= reglages.reserve, 'réserve gardée'); return; }
    assert.equal(venus[i].length, 0, 'seuls les promus achètent');
    if (i === m.club) assert.equal(partis[i].length, 0, 'aucun joueur pris au manager');
    assert.ok(partis[i].length <= reglages.mutations.parVendeur, 'vendeur : ' + partis[i].length + ' départ(s)');
    if (partis[i].length) { assert.ok(m.apres[i].cash > c.cash, 'vendeur payé'); assert.ok(m.apres[i].ids.length >= reglages.mutations.effectifVendeur, 'vendeur : groupe gardé'); }
  });
  assert.equal(m.apres.reduce((n, c) => n + c.cash, 0), m.avant.reduce((n, c) => n + c.cash, 0), 'aucun argent créé');
  assert.ok(m.masse <= m.limite, 'sous sa limite de salaires : ' + m.masse + ' / ' + m.limite);
  assert.ok(m.places >= 0, 'dans sa capacité');
  const niveau = m.titulaires.reduce((a, b) => a + b, 0) / m.titulaires.length + reglages.mutations.vedette;
  assert.ok(achats.every(id => m.notes[id] <= niveau), 'aucune vedette');
  const elite = lire('S.worldMode.leagues.elite.members').filter(id => id !== promu), rang = photo => 1 + elite.filter(id => photo[id].force > photo[promu].force).length;
  assert.ok(m.apres[promu].force > m.avant[promu].force, 'le promu se renforce');
  // Il achète tant que deux clubs en place au plus sont plus faibles : jamais au-delà du bas de tableau.
  assert.ok(rang(m.apres) >= 10, 'un promu reste en bas de tableau : ' + rang(m.apres));
  console.log(`PASS mutations des promus : ${achats.length} achats, niveau des 23 ${m.avant[promu].force.toFixed(1)} → ${m.apres[promu].force.toFixed(1)}, rang de force ${rang(m.avant)} → ${rang(m.apres)}.`);
} finally {
  jeu.fermer();
  fs.rmSync(dataDir, { recursive: true, force: true });
}
