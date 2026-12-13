'use strict';
// Anciens et recrues (07/12/2026) : ce qui n'est pas un mouvement. Vraies commandes du jeu, carrière Monde.
//  1. jeune du centre appelé pour un match (espoirLoan) : ni arrivée ni départ, reste du club pour Légendes et Records ;
//  2. joueur prêté par le club (academy_loan) : pas parti ; de retour à la saison suivante : aucun mouvement ;
//  3. « Retraite » seulement quand le jeu la dit : libre en fin de contrat puis absent du Monde = destination inconnue.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

const lire = (jeu, source) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
const mouvementsDe = (jeu, id) => lire(jeu, `S.memoireJoueurs.mouvements.filter(x=>x[3]===${JSON.stringify(id)})`);
const lignes = (model, id) => model.devenusClub.saisons.flatMap(s => [...s.arrives.map(x => ['arrive', x]), ...s.partis.map(x => ['parti', x])]).filter(x => x[1].id === id);

test('jeune appelé pour un match : ni arrivée ni départ, toujours du club', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ testVm: true });
  try {
    let model = M.jusquAuMatch(jeu, M.creer(jeu, 90));
    jeu.bridge.vm.run(`(()=>{for(const p of S.clubs[S.club].players)if(p.pos==='Pilier gauche'||p.nationaleQualifications?.includes('Pilier gauche'))p.injury=3;S.trained=true;})()`);
    model = jeu.call('auto_lineup');
    const id = model.selection.slots[0].playerId;
    assert.equal(lire(jeu, `!!S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)})?.espoirLoan`), true, 'le n°1 est un jeune appelé');
    assert.deepEqual(mouvementsDe(jeu, id), [], 'appelé : pas une arrivée');
    model = jeu.regler(model);
    model = skipMatchTalk(jeu.call('begin_match', { delegated: true, composition: false }), jeu.call);
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    if (model.live) model = skipMatchTalk(jeu.call('finish_round'), jeu.call);
    model = M.jusquALaSemaineSuivante(jeu, jeu.regler(model));
    assert.equal(lire(jeu, `S.development.academy.some(p=>p.id===${JSON.stringify(id)})`), true, 'rendu au centre');
    assert.deepEqual(mouvementsDe(jeu, id), [], 'rendu au centre : ni arrivée ni départ');
    assert.deepEqual(lignes(model, id), [], 'absent d’Anciens et recrues');
    const releve = lire(jeu, `nativeSystems.domain('memoireJoueurs').project()`);
    assert.ok(!releve.effectif.some(e => e[0] === id), 'rendu : hors de l’effectif suivi');
    assert.ok(releve.centre.includes(id), 'toujours du club (Records et Légendes)');
    assert.ok(releve.fiches.some(f => f[0] === id && f[2]), 'identité gardée avec son poste');
  } finally { jeu.fermer(); }
});

const centreDe = (jeu, etat) => (command, payload = {}) => { etat.model = jeu.call(command, { ...etat.model.clubLife.academyPathways.context, ...payload, confirmed: true }); };
const partiDe = (model, id) => lignes(model, id).find(x => x[0] === 'parti')?.[1];

test('prêté par le club : pas parti, de retour sans mouvement', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    const etat = { model: M.creer(jeu, 30) };
    const centre = centreDe(jeu, etat);
    centre('academy_activate');
    const prete = lire(jeu, `(()=>{const c=club(),p=S.development.academy.find(q=>q.age>=18);S.development.academy=S.development.academy.filter(q=>q!==p);
      Object.assign(p,{academy:false,age:20,salary:1200,contractEnd:S.season+2});c.players.push(p);return p.id;})()`);
    etat.model = M.jouer(jeu, jeu.regler(jeu.call('snapshot')), 1);
    const hote = etat.model.clubLife.academyPathways.loanClubs.find(c => c.id === 31);
    centre('academy_loan', { playerId: prete, to: hote.id });
    assert.deepEqual(mouvementsDe(jeu, prete).filter(x => x[2] === -1), [], 'prêté : aucun départ noté');
    assert.deepEqual(lignes(etat.model, prete).filter(x => x[0] === 'parti'), [], 'prêté : absent des partis');
    assert.ok(lignes(etat.model, prete).length >= 1);
    for (const [genre, l] of lignes(etat.model, prete)) assert.deepEqual([l.auClub, l.niveau !== null], [true, true], genre + ' : prêté toujours au club');
    preparerFin(jeu);
    jeu.call('snapshot');
    etat.model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.equal(lire(jeu, `club().players.some(p=>p.id===${JSON.stringify(prete)})`), true, 'prêt terminé : de retour');
    assert.deepEqual(mouvementsDe(jeu, prete).filter(x => x[0] === 2 || x[2] === -1), [], 'retour de prêt : aucun mouvement');
  } finally { jeu.fermer(); }
});

test('« Retraite » seulement quand le jeu la dit : libre puis absent du Monde = destination inconnue', { timeout: 900000 }, () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    let model = M.creer(jeu, 30);
    // Deux fins de contrat : un joueur de 31 ans (part libre) et un joueur à l'âge de la retraite.
    const { libre, retraite } = lire(jeu, `(()=>{const a=club().players.filter(p=>p.age>=24&&!S.lineup.includes(p.id)&&!S.reserves.includes(p.id)).sort((x,y)=>x.rating-y.rating).slice(0,2);
      Object.assign(a[0],{age:31,contractEnd:S.season});a[0].dev.retireAge=37;
      Object.assign(a[1],{age:35,contractEnd:S.season});a[1].dev.retireAge=36;return {libre:a[0].id,retraite:a[1].id};})()`);
    M.jouer(jeu, jeu.regler(jeu.call('snapshot')), 1);
    preparerFin(jeu);
    // Contrats non prolongés au dernier jour (le directeur sportif les a peut-être reconduits en cours de saison).
    jeu.bridge.vm.run(`for(const p of club().players)if(p.id===${JSON.stringify(libre)}||p.id===${JSON.stringify(retraite)})p.contractEnd=S.season;
      // Salaire hors budget : le directeur sportif ne prolonge pas le libre en juillet.
      club().players.find(p=>p.id===${JSON.stringify(libre)}).salary=900000;`);
    jeu.call('snapshot');
    model = jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.ok(partiDe(model, retraite) && partiDe(model, libre), 'les deux sont partis');
    assert.deepEqual([partiDe(model, retraite).motif, partiDe(model, retraite).ou.retraite], ['retraite', true], 'âge de la retraite : retraite');
    assert.deepEqual([partiDe(model, libre).motif, partiDe(model, libre).ou.retraite], ['finContrat', false], 'fin de contrat : pas la retraite');
    // Le libre disparaît du Monde, comme les libres jamais signés (aucune retraite annoncée).
    jeu.bridge.vm.run(`(()=>{const id=${JSON.stringify(libre)};for(const c of S.clubs)c.players=c.players.filter(p=>p.id!==id);
      S.economy.freeAgents=S.economy.freeAgents.filter(q=>q.id!==id);S.market=S.market.filter(q=>q.id!==id);
      S.development.retired=[];})()`);
    model = M.jouer(jeu, jeu.regler(jeu.call('snapshot')), 1);
    const apres = partiDe(model, libre);
    assert.deepEqual([apres.ou.retraite, apres.ou.libre, apres.ou.club, apres.niveauActuel], [false, false, null, null], 'absent du Monde : destination inconnue');
    assert.equal(partiDe(model, retraite).ou.retraite, true, 'la retraite reste connue, même sortie de la liste du jeu');
  } finally { jeu.fermer(); }
});
