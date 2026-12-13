'use strict';
// Prêts de pros sortants dans une vraie carrière Monde (`world-champ`, club d'Élite 7) :
//  - option fermée (pretsPros:false) : commandes refusées (aucun marqueur), aucun état, aucune clé dans le modèle ;
//  - écran Effectif › Prêts : lecture seule des clubs d'accueil, dépôt d'un joueur sur un club, suivi, rejeu ;
//  - moteur des offres : liste, offres de clubs français à la clôture de semaine, prêt accepté,
//    part de salaire remboursée, club d'accueil suivi en détail, ligne de journal marquée `vPrets`, validation stricte.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');

const CLUB = 7;
const FRANCE = ['elite', 'accession', 'nationale'];

test('Option fermée : prêts de pros refusés, carrière et modèle sans trace', { timeout: 600000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, pretsPros: false });
  try {
    const model = creer(jeu, CLUB);
    assert.equal(JSON.stringify(model).includes('pretsPros'), false);
    const id = JSON.parse(jeu.bridge.vm.run('JSON.stringify(S.clubs[S.club].players.find(p=>!S.lineup.includes(p.id)&&!S.reserves.includes(p.id)).id)'));
    const r = jeu.brut('pret_pro_lister', { playerId: id, oui: true });
    assert.equal(r.ok, false); assert.match(r.error, /pas encore ouverts/);
    assert.equal(jeu.bridge.vm.run('S.pretsPros===undefined'), true);
    jeu.call('finish_round');
    assert.equal(jeu.bridge.vm.run('S.pretsPros===undefined'), true);
  } finally { jeu.fermer(); }
});

const profil = dir => path.join(dir, 'PrototypeGodot');
const lignes = dir => fs.readFileSync(path.join(profil(dir), FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => typeof l.c === 'string');

test('Banc d’essai : offre d’un club français, prêt accepté, remboursement, suivi détaillé, journal marqué et rejoué sans l’option', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-carriere-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), reprise = path.join(racine, 'reprise');
  const options = { hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' };
  let jeu = ouvrir({ ...options, dataDir: partie, pretsPros: true });
  const lire = (j, s) => JSON.parse(j.bridge.vm.run('JSON.stringify(' + s + ')'));
  let graine, etatAvant, notees;
  try {
    creer(jeu, CLUB);
    jeu.call('save');
    // Les six meilleurs joueurs hors des 23 sont proposés au prêt.
    const ids = lire(jeu, 'S.clubs[S.club].players.filter(p=>!S.lineup.includes(p.id)&&!S.reserves.includes(p.id)&&!p.injury&&p.contractEnd>=S.season).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,6).map(p=>p.id)');
    assert.equal(ids.length, 6);
    for (const id of ids) jeu.call('pret_pro_lister', { playerId: id, oui: true });
    assert.deepEqual(lire(jeu, 'S.pretsPros.liste.map(x=>x.id)'), ids);
    // Offres que le joueur accepterait (réponse du domaine, sans tirage) : jusqu'à huit semaines.
    const acceptables = "S.pretsPros.offres.filter(o=>o.statut==='ouverte'&&nativeSystems.domain('pretsPros').reponseJoueur(S,S.clubs[S.club].players.find(p=>p.id===o.joueur),o)===null)";
    let offres = [];
    for (let w = 0; w < 8 && !offres.length; w++) {
      jeu.regler(jeu.call('finish_round'));
      offres = lire(jeu, acceptables);
    }
    assert.ok(offres.length > 0, 'au moins une offre acceptable en huit semaines');
    const divisions = lire(jeu, 'Object.fromEntries(Object.entries(S.worldMode.leagues).flatMap(([k,l])=>l.members.map(id=>[id,k])))');
    for (const o of lire(jeu, "S.pretsPros.offres")) { assert.ok(FRANCE.includes(divisions[o.club]), 'club français : ' + divisions[o.club]); assert.notEqual(o.club, CLUB); }
    const o = offres[0], joueur = o.joueur, J = JSON.stringify(joueur);
    t.diagnostic('offre ' + JSON.stringify(o));
    jeu.call('pret_pro_accepter', { offreId: o.id, partPreteur: 100 - o.partAccueil, rappel: false, rappelDoublons: false });
    assert.equal(lire(jeu, `S.clubs[${o.club}].players.some(p=>p.id===${J})`), true);
    assert.equal(lire(jeu, `S.clubs[S.club].players.some(p=>p.id===${J})`), false);
    assert.equal(lire(jeu, `nativeSystems.domain('pretsPros').clubSuivi(S,${o.club})`), true);
    // Marché : pas de rachat de son propre prêté (affaire refusée, marché entre clubs bloqué), ni vente, ni libération,
    // ni reprêt par les clubs de l'ordinateur.
    const devis = jeu.brut('affaire_devis', { playerId: joueur, sellerId: o.club });
    assert.equal(devis.ok, false); assert.match(devis.error, /prêt/);
    assert.equal(lire(jeu, `pretsProsSortants(S).some(l=>l.id===${J}&&l.from===S.club&&l.to===${o.club})`), true);
    assert.equal(lire(jeu, `(nativeSystems.domain('interclubMarket').project().candidates||[]).find(c=>(c.id??c.playerId)===${J})?.reason??'absent'`).match(/prêt|absent/) !== null, true);
    assert.equal(lire(jeu, `venteLoans().has(${J})`), true);
    // Place sous le plafond : le prêté, seul candidat (tous les autres gardés), n'est jamais libéré par l'accueil.
    assert.equal(lire(jeu, `(aiRosterRoomPicks(S.clubs[${o.club}],1,new Set(S.clubs[${o.club}].players.filter(p=>p.id!==${J}).map(p=>p.id)),0)||[]).some(p=>(p.id??p)===${J})`), false);
    jeu.regler(jeu.call('finish_round'));
    const l = lire(jeu, 'S.pretsPros.prets[0]');
    assert.equal(l.statut, 'en-cours', 'toujours prêté après la semaine (ni vendu ni libéré)'); assert.ok(l.semaines.length >= 1);
    assert.equal(lire(jeu, `S.clubs[${o.club}].players.some(p=>p.id===${J})`), true);
    if (o.partAccueil < 100) assert.ok(l.rembourse > 0, 'part du salaire remboursée');
    graine = jeu.bridge.vm.seed();
    etatAvant = lire(jeu, '{prets:S.pretsPros,clubs:S.clubs.map(c=>c.players.map(p=>p.id).join())}');
    notees = lignes(partie);
    const prets = notees.filter(a => a.c.startsWith('pret_pro_'));
    assert.equal(prets.length, 7);
    assert.ok(prets.every(a => a.vPrets === 1), 'décisions de prêt marquées vPrets');
    assert.ok(notees.filter(a => !a.c.startsWith('pret_pro_')).every(a => a.vPrets === undefined));
    fs.mkdirSync(profil(reprise), { recursive: true });
    for (const f of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(partie), f), path.join(profil(reprise), f));
  } finally { jeu.bridge.close(); }

  // Rechargement option fermée : les lignes marquées se rejouent à l'identique, une nouvelle décision est refusée.
  jeu = ouvrir({ ...options, dataDir: reprise, pretsPros: false });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [notees.length, notees.length, false], notice?.text);
    assert.equal(jeu.bridge.vm.seed(), graine, 'rejeu à l’identique');
    assert.deepEqual(lire(jeu, '{prets:S.pretsPros,clubs:S.clubs.map(c=>c.players.map(p=>p.id).join())}'), etatAvant);
    const r = jeu.brut('pret_pro_lister', { playerId: 'x', oui: true });
    assert.equal(r.ok, false); assert.match(r.error, /pas encore ouverts/);
  } finally { jeu.bridge.close(); }
});

test('Écran Prêts : lecture seule, joueur déposé sur un club, suivi et journal rejoué à l’identique', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-ecran-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), reprise = path.join(racine, 'reprise');
  const options = { hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' };
  let jeu = ouvrir({ ...options, dataDir: partie });
  const lire = (j, s) => JSON.parse(j.bridge.vm.run('JSON.stringify(' + s + ')'));
  let graine, etatAvant, notees;
  try {
    creer(jeu, CLUB);
    jeu.call('save');
    const avant = jeu.bridge.vm.seed();
    const feuille = jeu.call('prets_sheet').pretsSheet;
    assert.equal(feuille.ouvert, true);
    assert.equal(jeu.bridge.vm.seed(), avant, 'lire les clubs ne consomme pas le hasard');
    assert.equal(jeu.bridge.vm.run('S.pretsPros===undefined'), true, 'lire les clubs n’écrit rien');
    assert.equal(feuille.quota.max, 8);
    assert.equal(feuille.prets.length, 0);
    assert.ok(feuille.joueurs.some(p => p.ok), 'des joueurs prêtables');
    assert.ok(feuille.clubs.length > 20 && feuille.clubs.every(c => FRANCE.includes(c.division) && c.id !== CLUB), 'clubs français, jamais le nôtre');
    assert.ok(feuille.clubs.every(c => Object.values(c.titulaires).every(p => p.name && p.rating === null || p.name)), 'leurs titulaires');
    // Un joueur et un club qui le prendraient, que le joueur accepte aussi.
    const accepte = (id, club, temps) => lire(jeu, `nativeSystems.domain('pretsPros').reponseJoueur(S,S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)}),{club:${club},temps:'${temps}'})`) === null;
    let choix = null, refuse = null;
    for (const [id, par] of Object.entries(feuille.reponses)) for (const [club, r] of Object.entries(par)) {
      if (!r.blocage && !choix && accepte(id, Number(club), r.temps)) choix = { id, club: Number(club), r };
      if (r.blocage === 'refus' && !refuse) refuse = { id, club: Number(club) };
      // Un club montré ouvert ne mène jamais à un refus du joueur après le dépôt.
      if (!r.blocage) assert.ok(accepte(id, Number(club), r.temps), `${id} refuserait le club ${club} pourtant ouvert`);
    }
    assert.ok(choix && refuse);
    const non = jeu.brut('pret_pro_conclure', { playerId: refuse.id, club: refuse.club });
    assert.equal(non.ok, false); assert.match(non.error, /refuse/);
    assert.equal(jeu.bridge.vm.run('S.pretsPros===undefined'), true, 'un refus n’écrit rien');
    jeu.call('pret_pro_conclure', { playerId: choix.id, club: choix.club });
    const J = JSON.stringify(choix.id);
    assert.equal(lire(jeu, `S.clubs[${choix.club}].players.some(p=>p.id===${J})`), true);
    assert.equal(lire(jeu, `S.clubs[S.club].players.some(p=>p.id===${J})`), false);
    jeu.regler(jeu.call('finish_round'));
    jeu.regler(jeu.call('finish_round'));
    const suivi = jeu.call('prets_sheet').pretsSheet;
    assert.equal(suivi.quota.pris, lire(jeu, `Object.keys(S.worldMode.leagues).includes('nationale')&&S.worldMode.leagues.nationale.members.includes(${choix.club})`) ? 0 : 1);
    const l = suivi.prets[0];
    assert.equal(l.joueur, choix.id); assert.equal(l.club, choix.club); assert.equal(l.statut, 'en-cours');
    assert.equal(l.partPreteur, choix.r.partPreteur); assert.equal(l.rappel, choix.r.rappel);
    assert.ok(l.semaines >= 1 && l.fiche.name);
    assert.ok(!suivi.joueurs.some(p => p.id === choix.id));
    t.diagnostic(`prêté : ${l.matchs} matchs, ${l.minutes} minutes, notes ${l.notes}`);
    graine = jeu.bridge.vm.seed();
    etatAvant = lire(jeu, '{prets:S.pretsPros,clubs:S.clubs.map(c=>c.players.map(p=>p.id).join())}');
    notees = lignes(partie);
    const decisions = notees.filter(a => a.c.startsWith('pret'));
    assert.deepEqual(decisions.map(a => [a.c, a.vPrets]), [['pret_pro_conclure', 1]], 'une seule décision notée, la lecture jamais');
    fs.mkdirSync(profil(reprise), { recursive: true });
    for (const f of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(partie), f), path.join(profil(reprise), f));
  } finally { jeu.bridge.close(); }
  jeu = ouvrir({ ...options, dataDir: reprise });
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [notees.length, notees.length, false], notice?.text);
    assert.equal(jeu.bridge.vm.seed(), graine, 'rejeu à l’identique');
    assert.deepEqual(lire(jeu, '{prets:S.pretsPros,clubs:S.clubs.map(c=>c.players.map(p=>p.id).join())}'), etatAvant);
  } finally { jeu.bridge.close(); }
});
