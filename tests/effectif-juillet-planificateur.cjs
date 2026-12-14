'use strict';
// Planificateur › « Après le 1er juillet » (suite de l'alerte « Effectif au 1er juillet », #1857) : le tableau de l'effectif tel
// qu'il sera après la bascule lit la MÊME projection que l'alerte (effectif-juillet.cjs), à toute date de la saison.
//   1. règle pure : lecture hors fenêtre = lecture de l'alerte (mêmes données), ceux qui restent / partent / arrivent
//      (pré-contrats compris, marqués), un joueur à plusieurs postes n'est compté qu'une fois ;
//   2. carrière Monde réelle : commande de lecture `effectif_juillet` (aucune écriture, aucun tirage), mêmes chiffres que l'alerte
//      sur sa fenêtre, prolongation en négociation = il reste (« nego »), une prolongation acceptée le garde au retour du tableau.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { test } = require('node:test');
const EJ = require('../native/engine/effectif-juillet.cjs');

const joueurPur = (id, pos, niveaux, extra = {}) => ({ id, name: id.toUpperCase(), pos, age: 27, rating: 70, contractEnd: 5, ...extra, niveaux });
const club = (players, extra = {}) => ({ season: 1, phase: 'regular', club: 0, clubs: [{ players }, { players: [] }], development: { academy: [] }, ...extra });
const deps = (mouvements = [], tous = {}) => ({
  mouvements: () => mouvements,
  niveaux: p => p.niveaux,
  tous: id => tous[id] || null,
});
// Niveaux par numéro de maillot (1 à 15) : 3 = Confirmé, 4 = Naturel ; le reste, 0.
const niveaux = (...numeros) => { const n = Array(15).fill(0); for (const k of numeros) n[k - 1] = 4; return n; };

test('Lecture hors fenêtre : les mêmes données que l’alerte, à une autre date que ses six semaines', () => {
  const s = club([joueurPur('a', 'Talonneur', niveaux(2)), joueurPur('b', 'Talonneur', niveaux(2), { contractEnd: 1 })]);
  const alerte = EJ.lire(s, '2027-05-20', EJ.REGLES, deps());
  assert.ok(alerte, 'dans la fenêtre : lu');
  assert.equal(EJ.lire(s, '2026-12-01', EJ.REGLES, deps()), null, 'hors fenêtre : l’alerte ne lit rien');
  const ouvert = { ...EJ.REGLES, horsFenetre: true };
  const tot = EJ.lire(s, '2026-12-01', ouvert, deps());
  assert.ok(tot, 'hors fenêtre : le Planificateur lit');
  assert.deepEqual(EJ.lire(s, '2027-05-20', ouvert, deps()), alerte, 'dans la fenêtre : exactement la lecture de l’alerte');
  assert.deepEqual({ ...tot, jours: 0 }, { ...alerte, jours: 0 }, 'même effectif, même projection ; seul le nombre de jours change');
  assert.equal(tot.jours, 212, 'du 1er décembre au 1er juillet');
  // Saison finie : l’alerte se tait, le tableau montre encore l’effectif de la bascule.
  assert.equal(EJ.lire({ ...s, phase: 'ended' }, '2027-05-20', EJ.REGLES, deps()), null);
  assert.ok(EJ.lire({ ...s, phase: 'ended' }, '2027-05-20', ouvert, deps()));
  // Sans club : rien.
  assert.equal(EJ.lire({ ...s, club: 7 }, '2026-12-01', ouvert, deps()), null);
  // Les deux textes évalués dans la VM ne diffèrent que par le réglage.
  assert.notEqual(EJ.appelVM('s', 'today'), EJ.appelVMHorsFenetre('s', 'today'));
  assert.match(EJ.appelVMHorsFenetre('s', 'today'), /"horsFenetre":true/);
  assert.doesNotMatch(EJ.appelVM('s', 'today'), /"horsFenetre":true/, 'l’alerte garde sa fenêtre');
});

test('Qui reste, qui part, qui arrive : pré-contrats compris, chacun une seule fois, mêmes totaux que l’alerte', () => {
  const polyvalent = joueurPur('poly', 'Troisième ligne', niveaux(6, 7, 8), { contractEnd: 1 });  // 3e ligne et n° 8 : un seul départ
  const s = club([
    polyvalent,
    joueurPur('r1', 'Pilier gauche', niveaux(1)), joueurPur('r2', 'Talonneur', niveaux(2)),
    joueurPur('v1', 'Centre', niveaux(12, 13), { sale: { pending: { club: 3 } } }),
    joueurPur('nego', 'Ailier', niveaux(11, 14), { contractEnd: 1, renewal: { negotiation: { status: 'counter' } } }),
    joueurPur('pre', 'Arrière', niveaux(15)),
    joueurPur('ret', 'Demi de mêlée', niveaux(9), { age: 37, dev: { retireAge: 38 } }),
  ]);
  const mouvements = [
    { playerId: 'pre', de: 0, vers: 9, type: 'precontrat' },                 // pré-contrat signé ailleurs : part libre
    { playerId: 'ach', de: 9, vers: 0, type: 'achat' },                      // achat conclu : arrive
    { playerId: 'lib', de: 8, vers: 0, type: 'precontrat' },                 // pré-contrat signé chez nous : arrive libre
  ];
  const tous = { ach: joueurPur('ach', 'Ailier', niveaux(11), { age: 25 }), lib: joueurPur('lib', 'Centre', niveaux(12), { age: 24 }) };
  const r = EJ.projeter(EJ.lire(s, '2026-12-01', { ...EJ.REGLES, horsFenetre: true }, deps(mouvements, tous)));
  assert.deepEqual(r.restent.map(x => x.id).sort(), ['nego', 'r1', 'r2'], 'il reste : sous contrat, et le joueur dont la prolongation est en discussion');
  assert.equal(r.restent.find(x => x.id === 'nego').nego, true, 'prolongation en négociation signalée');
  assert.deepEqual(Object.fromEntries(r.partants.map(x => [x.id, x.motif])), { poly: 'fin', v1: 'vente', pre: 'libre', ret: 'retraite' });
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source, x.precontrat]), [['ach', 'transfert', false], ['lib', 'transfert', true]], 'pré-contrat arrivé : marqué');
  assert.ok(r.arrivants.every(x => Number.isFinite(x.age) && x.pos), 'âge et poste lus pour la ligne du tableau');
  // Total : le même qu’à l’alerte, chaque joueur compté une fois (le polyvalent tombe dans trois postes mais n’est qu’un départ).
  assert.equal(r.total.aujourdhui, 7);
  assert.equal(r.total.juillet, r.restent.length + r.arrivants.length);
  assert.equal(r.total.juillet, r.total.aujourdhui - r.partants.length + r.arrivants.length);
  const tous_ids = [...r.restent, ...r.partants, ...r.arrivants].map(x => x.id);
  assert.equal(new Set(tous_ids).size, tous_ids.length, 'aucun joueur dans deux colonnes ni deux fois');
  assert.ok(r.postes.filter(q => q.partent.some(x => x.id === 'poly')).length >= 2, 'le polyvalent figure dans plusieurs postes (couverture)');
  assert.equal(r.partants.filter(x => x.id === 'poly').length, 1, 'mais un seul départ');
});

test('Prêtés : retour à la bascule, jamais deux fois dans le tableau', () => {
  const pret = joueurPur('loue', 'Ailier', niveaux(11), { age: 22 });
  const s = club([joueurPur('r1', 'Talonneur', niveaux(2))], { pretsPros: { prets: [{ de: 0, saison: 1, statut: 'en-cours', joueur: 'loue' }] } });
  const r = EJ.projeter(EJ.lire(s, '2026-12-01', { ...EJ.REGLES, horsFenetre: true }, deps([], { loue: pret })));
  assert.deepEqual(r.restent.map(x => x.id), ['r1'], 'le prêté n’est pas dans l’effectif d’aujourd’hui');
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source]), [['loue', 'pret']], 'il revient : une arrivée');
  assert.equal(r.total.juillet, r.restent.length + r.arrivants.length);
});

function empreinte(jeu) { return crypto.createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex'); }

test('Monde : commande de lecture `effectif_juillet`, mêmes chiffres que l’alerte, aucune écriture', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 29);
    const avant = empreinte(jeu);
    const modele = jeu.call('effectif_juillet');
    assert.equal(empreinte(jeu), avant, 'lecture seule : la carrière n’a pas bougé (ni écriture ni tirage)');
    const p = modele.effectifJuillet;
    assert.ok(p && !p.indisponible, 'projection rendue dès l’ouverture de la carrière, hors fenêtre de l’alerte');
    assert.ok(p.jours > 42, 'bien hors des six semaines de l’alerte (' + p.jours + ' jours)');
    // Les mêmes chiffres que l’alerte sur le même effectif : la lecture de la fenêtre (20 mai) donne la même projection.
    const lire = fen => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${fen('S', "'2027-05-20'")})`));
    const alerte = EJ.projeter(lire(EJ.appelVM));
    const planif = EJ.projeter(lire(EJ.appelVMHorsFenetre));
    assert.deepEqual(planif, alerte, 'même fonction, mêmes chiffres');
    assert.equal(p.total.aujourdhui, alerte.total.aujourdhui);
    assert.equal(p.total.juillet, alerte.total.juillet, 'mêmes totaux aujourd’hui → juillet');
    assert.equal(p.trous, alerte.trous);
    assert.equal(p.justes, alerte.justes);
    // Chacun une fois : restent + partants = effectif d’aujourd’hui ; restent + arrivants = effectif de juillet.
    assert.equal(p.restent.length + p.partants.length, p.total.aujourdhui);
    assert.equal(p.restent.length + p.arrivants.length, p.total.juillet);
    const ids = [...p.restent, ...p.partants, ...p.arrivants].map(x => x.id);
    assert.equal(new Set(ids).size, ids.length, 'aucun joueur deux fois (les polyvalents ne sont comptés qu’une fois)');
    // La commande n’est rejouée par aucun journal et ne change pas la date.
    assert.equal(modele.meta.calendarToday, jeu.call('snapshot').meta.calendarToday);
  } finally { jeu.fermer(); }
});

test('Monde : « Prolonger » (négociation existante) puis retour : le joueur reste, une prolongation acceptée le fait sortir des départs', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 102);
    const avant = jeu.call('effectif_juillet').effectifJuillet;
    const fin = avant.partants.find(x => x.motif === 'fin');
    assert.ok(fin, 'un joueur en fin de contrat : la ligne porte « Prolonger »');
    // Vraie offre au salaire plancher : l’agent fait une contre-offre (négociation ouverte, le joueur est « en discussion »).
    const info = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({plancher:typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000,
      joueurs:S.clubs[S.club].players.filter(p=>p.contractEnd===S.season).map(p=>{const annees=Math.max(1,p.contractEnd-contractBase()+2);
        return {id:p.id,annees,demande:reservationWage(p,'renew',annees)};}).sort((a,b)=>b.demande-a.demande)})`));
    const cible = info.joueurs.find(x => x.demande > info.plancher);
    assert.ok(cible, 'un joueur exigeant en fin de contrat');
    const m = jeu.call('extend_contract', { playerId: cible.id, salary: info.plancher, years: cible.annees, confirmed: true });
    assert.equal(m.squad.find(x => x.id === cible.id)?.renewal?.negotiation?.status, 'counter', 'contre-offre de l’agent');
    const apres = jeu.call('effectif_juillet').effectifJuillet;
    assert.ok(apres.restent.some(x => x.id === cible.id && x.nego), 'en discussion : il reste, marqué');
    assert.ok(!apres.partants.some(x => x.id === cible.id), 'et ne figure plus parmi ceux qui partent');
    assert.equal(apres.total.juillet, avant.total.juillet + 1, 'le total de juillet compte le joueur qui reste');
    // Prolongation acceptée au salaire demandé : le contrat dépasse la saison, il reste sans « nego ».
    const ok = jeu.call('extend_contract', { playerId: cible.id, salary: Math.ceil(cible.demande * 1.2), years: cible.annees, confirmed: true });
    const fini = ok.squad.find(x => x.id === cible.id);
    if (Number(fini.contractEnd) > Number(ok.meta.season)) {
      const re = jeu.call('effectif_juillet').effectifJuillet;
      assert.ok(re.restent.some(x => x.id === cible.id && !x.nego), 'prolongé : il reste, sans négociation');
      assert.equal(re.total.juillet, apres.total.juillet);
    }
  } finally { jeu.fermer(); }
});
