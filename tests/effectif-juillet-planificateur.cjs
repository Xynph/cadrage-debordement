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
const deps = (mouvements = [], tous = {}, extra = {}) => ({
  mouvements: () => mouvements,
  niveaux: p => p.niveaux,
  tous: id => tous[id] || null,
  ...extra,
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
    joueurPur('nego', 'Ailier', niveaux(11, 14), { contractEnd: 1 }),
    joueurPur('pre', 'Arrière', niveaux(15)),
    joueurPur('ret', 'Demi de mêlée', niveaux(9), { age: 37, dev: { retireAge: 38 } }),
  ]);
  const mouvements = [
    { playerId: 'pre', de: 0, vers: 9, type: 'precontrat' },                 // pré-contrat signé ailleurs : part libre
    { playerId: 'ach', de: 9, vers: 0, type: 'achat' },                      // achat conclu : arrive
    { playerId: 'lib', de: 8, vers: 0, type: 'precontrat' },                 // pré-contrat signé chez nous : arrive libre
  ];
  const tous = { ach: joueurPur('ach', 'Ailier', niveaux(11), { age: 25 }), lib: joueurPur('lib', 'Centre', niveaux(12), { age: 24 }) };
  const r = EJ.projeter(EJ.lire(s, '2026-12-01', { ...EJ.REGLES, horsFenetre: true }, deps(mouvements, tous, { nego: p => p.id === 'nego', directeur: () => ['poly'] })));
  assert.deepEqual(r.restent.map(x => x.id).sort(), ['r1', 'r2'], 'il reste : sous contrat');
  assert.deepEqual(Object.fromEntries(r.partants.map(x => [x.id, x.motif])), { poly: 'fin', v1: 'vente', nego: 'fin', pre: 'libre', ret: 'retraite' }, 'une prolongation en discussion non signée : il part');
  assert.equal(r.partants.find(x => x.id === 'nego').nego, true, '…la ligne le signale (en discussion)');
  assert.equal(r.partants.find(x => x.id === 'poly').ds, true, 'fin de contrat que le directeur sportif n’a pas tranchée : signalée');
  assert.equal(r.partants.find(x => x.id === 'nego').ds, undefined, 'une discussion en cours n’est pas au directeur sportif');
  assert.equal(r.ouverts, 1, 'le total de juillet est un plancher : une fin de contrat encore ouverte');
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source, x.precontrat]), [['ach', 'transfert', false], ['lib', 'transfert', true]], 'pré-contrat arrivé : marqué');
  assert.ok(r.arrivants.every(x => Number.isFinite(x.age) && x.pos), 'âge et poste lus pour la ligne du tableau');
  // Total : le même qu’à l’alerte, chaque joueur compté une fois (le polyvalent tombe dans trois postes mais n’est qu’un départ).
  assert.equal(r.total.aujourdhui, 7);
  assert.equal(r.total.juillet, r.restent.length + r.arrivants.length);
  assert.equal(r.total.juillet, 4, '2 restent + 2 arrivants');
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

test('Prêts du centre de formation : le prêté revient, le jeune accueilli repart, chacun une fois', () => {
  const prete = joueurPur('youth-1', 'Centre', niveaux(12), { age: 20, contractEnd: 3 });
  const accueilli = joueurPur('hote', 'Ailier', niveaux(11), { age: 21, contractEnd: 3 });
  const s = club([joueurPur('r1', 'Talonneur', niveaux(2)), accueilli]);
  const centre = [{ id: 'youth-1', from: 0, to: 9 }, { id: 'hote', from: 9, to: 0 }];
  const r = EJ.projeter(EJ.lire(s, '2026-12-01', { ...EJ.REGLES, horsFenetre: true }, deps([], { 'youth-1': prete }, { pretsCentre: () => centre })));
  assert.deepEqual(r.arrivants.map(x => [x.id, x.source]), [['youth-1', 'pret']], 'le prêté du centre revient à la bascule');
  assert.deepEqual(r.partants.map(x => [x.id, x.motif]), [['hote', 'pret']], 'le jeune prêté au club repart à la bascule (fin de prêt)');
  assert.deepEqual(r.restent.map(x => x.id), ['r1']);
  assert.equal(r.total.aujourdhui, 2);
  assert.equal(r.total.juillet, 2, 'r1 + le prêté qui revient');
  // Un prêt déjà lu par prets-pros n'est pas compté deux fois.
  const s2 = club([joueurPur('r1', 'Talonneur', niveaux(2))], { pretsPros: { prets: [{ de: 0, saison: 1, statut: 'en-cours', joueur: 'youth-1' }] } });
  const r2 = EJ.projeter(EJ.lire(s2, '2026-12-01', { ...EJ.REGLES, horsFenetre: true }, deps([], { 'youth-1': prete }, { pretsCentre: () => [centre[0]] })));
  assert.equal(r2.arrivants.length, 1, 'une seule arrivée pour un prêté lu par les deux sources');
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

test('Monde : « Prolonger » (négociation existante) puis retour : en discussion il part encore, signé il reste', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 102);
    const avant = jeu.call('effectif_juillet').effectifJuillet;
    assert.ok(avant.partants.some(x => x.motif === 'fin'), 'un joueur en fin de contrat : la ligne porte « Prolonger »');
    // Vraie offre au salaire plancher : l’agent fait une contre-offre (négociation ouverte, le joueur est « en discussion »).
    const info = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({plancher:typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000,
      joueurs:S.clubs[S.club].players.filter(p=>p.contractEnd===S.season).map(p=>{const annees=Math.max(1,p.contractEnd-contractBase()+2);
        return {id:p.id,annees,demande:reservationWage(p,'renew',annees)};}).sort((a,b)=>b.demande-a.demande)})`));
    const cible = info.joueurs.find(x => x.demande > info.plancher);
    assert.ok(cible, 'un joueur exigeant en fin de contrat');
    const m = jeu.call('extend_contract', { playerId: cible.id, salary: info.plancher, years: cible.annees, confirmed: true });
    assert.equal(m.squad.find(x => x.id === cible.id)?.renewal?.negotiation?.status, 'counter', 'contre-offre de l’agent');
    const apres = jeu.call('effectif_juillet').effectifJuillet;
    // Rien n'est signé : le directeur sportif ne reprend pas une discussion en cours, le joueur part vraiment (vérifié par la vraie bascule
    // dans le test suivant). Il reste compté parmi ceux qui partent, la ligne dit « en discussion ».
    assert.ok(apres.partants.some(x => x.id === cible.id && x.nego && x.motif === 'fin'), 'en discussion : il part encore, marqué');
    assert.ok(!apres.restent.some(x => x.id === cible.id), 'et n’est pas compté parmi ceux qui restent');
    assert.ok(!apres.partants.find(x => x.id === cible.id).ds, 'ce n’est pas une décision du directeur sportif');
    assert.equal(apres.total.juillet, avant.total.juillet, 'le total de juillet ne bouge pas tant que rien n’est signé');
    // Prolongation signée (la même commande que la négociation) : il reste, le total de juillet augmente de un.
    const ok = jeu.call('extend_contract', { playerId: cible.id, salary: Math.ceil(cible.demande * 1.2), years: cible.annees, confirmed: true });
    const fini = ok.squad.find(x => x.id === cible.id);
    assert.ok(Number(fini.contractEnd) > Number(ok.meta.season), 'prolongation signée : contrat au-delà de la saison');
    const re = jeu.call('effectif_juillet').effectifJuillet;
    assert.ok(re.restent.some(x => x.id === cible.id) && !re.partants.some(x => x.id === cible.id), 'prolongé : il reste');
    assert.equal(re.total.juillet, apres.total.juillet + 1);
  } finally { jeu.fermer(); }
});

// La vraie bascule (advanceSeason dans la VM, phase close) tranche : ce que le tableau annonce doit s'y retrouver. Ceux qui restent et ceux qui
// arrivent y sont tous ; l'effectif réel ne contient en plus que des fins de contrat que le directeur sportif n'avait pas tranchées (`ds`).
function bascule(jeu) {
  const J = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
  const p = EJ.projeter(J(EJ.appelVMHorsFenetre('S', 'CDWorldCareer.calendarToday(S)')));
  const avant = J('S.clubs[S.club].players.map(p=>p.id)');
  jeu.bridge.vm.run("S.phase='ended'");
  // Comme la commande next_season : les « Prolonger » choisis au récap sont négociés, puis la bascule.
  jeu.bridge.vm.run("if(typeof recapContratsAppliquer==='function')recapContratsAppliquer();advanceSeason()");
  const reel = new Set(J('S.clubs[S.club].players.map(p=>p.id)'));
  return { p, avant, reel };
}

test('Vraie bascule (club 102) : une prolongation en discussion non signée part vraiment ; seules les fins ouvertes au directeur sportif peuvent rester', { timeout: 600000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 102);
    const info = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({plancher:budgetPlancherHebdo(),joueurs:S.clubs[S.club].players.filter(p=>p.contractEnd===S.season).map(p=>{const annees=Math.max(1,p.contractEnd-contractBase()+2);return {id:p.id,annees,demande:reservationWage(p,'renew',annees)};}).sort((a,b)=>b.demande-a.demande)})`));
    const cible = info.joueurs.find(x => x.demande > info.plancher);
    jeu.call('extend_contract', { playerId: cible.id, salary: info.plancher, years: cible.annees, confirmed: true });
    const { p, avant, reel } = bascule(jeu);
    assert.equal(p.total.aujourdhui, avant.length);
    assert.ok(!reel.has(cible.id), 'la prolongation en discussion non signée : le joueur est parti à la vraie bascule');
    assert.ok(p.partants.some(x => x.id === cible.id && x.nego), 'et le tableau le comptait parmi ceux qui partent');
    for (const x of [...p.restent, ...p.arrivants]) assert.ok(reel.has(x.id), 'annoncé « reste » ou « arrive », présent à la vraie bascule : ' + x.id);
    const inattendus = [...reel].filter(id => ![...p.restent, ...p.arrivants].some(x => x.id === id));
    assert.ok(inattendus.length > 0, 'le directeur sportif prolonge des joueurs : l’effectif réel dépasse le plancher annoncé');
    for (const id of inattendus) assert.ok(p.partants.some(x => x.id === id && (x.ds || x.voulu)), 'tout joueur gardé en plus était signalé (directeur sportif ou prolongation voulue) : ' + id);
    assert.ok(p.ouverts >= inattendus.length, 'le total de juillet est un plancher : ' + p.total.juillet + ' annoncé, ' + reel.size + ' réel');
    assert.ok(reel.size >= p.total.juillet && reel.size <= p.total.juillet + p.ouverts, 'le réel tient entre le plancher et le plancher + les fins ouvertes');
  } finally { jeu.fermer(); }
});

test('Vraie bascule (club 30) : un jeune du centre prêté revient, annoncé parmi les arrivants', { timeout: 900000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    let model = M.creer(jeu, 30);
    const J = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    const centre = (c, q = {}) => { model = jeu.call(c, { ...model.clubLife.academyPathways.context, ...q, confirmed: true }); };
    centre('academy_activate');
    const prete = J(`(()=>{const c=club(),p=S.development.academy.find(q=>q.age>=18);S.development.academy=S.development.academy.filter(q=>q!==p);Object.assign(p,{academy:false,age:20,salary:1200,contractEnd:S.season+2});c.players.push(p);return p.id;})()`);
    model = M.jouer(jeu, jeu.regler(jeu.call('snapshot')), 1);
    const hote = model.clubLife.academyPathways.loanClubs.find(c => c.id === 31);
    centre('academy_loan', { playerId: prete, to: hote.id });
    assert.equal(J(`club().players.some(p=>p.id===${JSON.stringify(prete)})`), false, 'prêté : il n’est plus à l’effectif d’aujourd’hui');
    const { p, reel } = bascule(jeu);
    assert.ok(p.arrivants.some(x => x.id === prete && x.source === 'pret'), 'annoncé parmi les retours de prêt');
    assert.ok(reel.has(prete), 'et bien de retour à la vraie bascule');
    for (const x of [...p.restent, ...p.arrivants]) assert.ok(reel.has(x.id), 'annoncé et présent : ' + x.id);
    for (const id of [...reel].filter(id => ![...p.restent, ...p.arrivants].some(x => x.id === id))) assert.ok(p.partants.some(x => x.id === id && (x.ds || x.voulu)), 'gardé en plus : signalé au directeur sportif : ' + id);
  } finally { jeu.fermer(); }
});

test('Vraie bascule (club 102) : les « Prolonger » choisis au récap sont signalés, le total est un plancher (jamais « 28 » sans « + »)', { timeout: 600000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 102);
    const J = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    const lecture = () => EJ.projeter(J(EJ.appelVMHorsFenetre('S', 'CDWorldCareer.calendarToday(S)')));
    const avant = lecture();
    const fins = avant.partants.filter(x => x.motif === 'fin');
    assert.ok(fins.length >= 4, 'plusieurs fins de contrat');
    assert.ok(fins.every(x => x.ds && !x.voulu), 'avant tout choix : toutes ouvertes au directeur sportif');
    // Le choix du récap (commande recap_contract, saison close) : la même fonction du moteur, appelée sans forcer la phase de la carrière.
    for (const x of fins) assert.deepEqual(J(`recapContratChoisir(${JSON.stringify(x.id)},'prolonger')`), { recapContract: { playerId: x.id, choice: 'prolonger' } });
    const apres = lecture();
    assert.ok(apres.ouverts > 0, 'un « Prolonger » voulu n’est pas acquis : le total reste un plancher (+)');
    assert.ok(apres.partants.filter(x => x.motif === 'fin').every(x => x.voulu && !x.ds), 'chaque fin choisie est marquée « voulue » (et plus « au directeur sportif »)');
    assert.equal(apres.total.juillet, avant.total.juillet, 'compté parmi les départs tant que rien n’est signé');
    const { p, avant: ids, reel } = bascule(jeu);
    assert.equal(ids.length, p.total.aujourdhui);
    for (const x of [...p.restent, ...p.arrivants]) assert.ok(reel.has(x.id), 'annoncé et présent : ' + x.id);
    const gardes = [...reel].filter(id => ![...p.restent, ...p.arrivants].some(x => x.id === id));
    assert.ok(gardes.length > 0, 'des prolongations voulues aboutissent : l’effectif réel dépasse le plancher');
    for (const id of gardes) assert.ok(p.partants.some(x => x.id === id && x.voulu), 'tout gardé en plus était une prolongation voulue : ' + id);
    assert.ok(reel.size >= p.total.juillet && reel.size <= p.total.juillet + p.ouverts, 'le réel tient entre le plancher et le plancher + les ouverts (' + p.total.juillet + ' / ' + reel.size + ' / +' + p.ouverts + ')');
  } finally { jeu.fermer(); }
});

test('Vraie bascule (club 102) : délégation retirée et aucun choix : plus rien d’ouvert, l’annonce est exacte (pas de « + »)', { timeout: 600000 }, () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 102);
    const J = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    const lecture = () => EJ.projeter(J(EJ.appelVMHorsFenetre('S', 'CDWorldCareer.calendarToday(S)')));
    assert.ok(lecture().ouverts > 0, 'directeur sportif actif : des fins ouvertes');
    const r = jeu.brut('set_delegation', { key: 'contracts', enabled: false });
    assert.equal(r.ok, true, r.error);
    const sans = lecture();
    assert.equal(sans.ouverts, 0, 'délégation retirée : rien n’est plus au directeur sportif');
    assert.ok(sans.partants.every(x => !x.ds && !x.voulu), 'aucune marque');
    const { p, reel } = bascule(jeu);
    const annonces = new Set([...p.restent, ...p.arrivants].map(x => x.id));
    assert.deepEqual([...reel].sort(), [...annonces].sort(), 'sans directeur sportif ni choix, l’effectif réel est exactement l’effectif annoncé (' + p.total.juillet + ')');
  } finally { jeu.fermer(); }
});
