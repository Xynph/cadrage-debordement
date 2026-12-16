'use strict';
// Prêts entrants dans une vraie carrière Monde (`world-champ`, club d'Élite 7), vraies commandes :
//  - demande acceptée : l'emprunté rejoint l'effectif, seule notre part du salaire est dans la masse ; ni prolongation, ni
//    vente ; le prêteur paie le reste chaque semaine ; retour à l'échéance ; journal rejoué à l'identique ;
//  - 1er juillet : l'emprunté rentre avant les fins de contrat, il n'est jamais traité comme un joueur à nous.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');
const J = require('./helpers/mouvements-juillet.cjs');
const { FILE } = require('../native/engine/action-journal.cjs');
const E = require('../native/engine/effectif-juillet.cjs');

const CLUB = 7;

// Demande en demande jusqu'au premier oui : des jeunes (le joueur ne refuse pas), les moins cotés d'abord (3es et plus).
function emprunter(jeu, part, duree) {
  const L = J.lire(jeu);
  const vivier = L(`S.clubs.filter(c=>c.id!==S.club&&['elite','accession'].includes(CDWorldCareer.leagueId(S,c.id)))
    .flatMap(c=>c.players.filter(p=>!(p.injury>0)&&p.age>=18&&p.age<=23&&p.contractEnd>=S.season).map(p=>({id:p.id,club:c.id,rating:p.rating,salary:p.salary,contractEnd:p.contractEnd})))
    .sort((a,b)=>a.rating-b.rating||(a.id<b.id?-1:1))`);
  const refus = [];
  for (const x of vivier.slice(0, 60)) {
    const r = jeu.brut('pret_entrant_demander', { playerId: x.id, part, duree });
    if (!r.ok) { refus.push(r.error); continue; }
    const reponse = r.model.meta.pretEntrant;
    if (reponse.accepte) return { ...x, model: r.model };
    refus.push(reponse.raison);
  }
  assert.fail('aucun prêt accepté : ' + [...new Set(refus)].join(' | '));
}

const profil = dir => path.join(dir, 'PrototypeGodot');

test('Emprunt accepté : masse à notre part, ni prolongé ni vendu, retour à l’échéance, journal rejoué', { timeout: 900000 }, t => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-prets-entrants-'));
  t.after(() => fs.rmSync(racine, { recursive: true, force: true }));
  const partie = path.join(racine, 'partie'), reprise = path.join(racine, 'reprise');
  const options = { hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' };
  let jeu = ouvrir({ ...options, dataDir: partie });
  let L = J.lire(jeu);
  const lireEtat = () => L('{p:S.pretsEntrants,clubs:S.clubs.map(c=>c.players.map(p=>p.id+":"+p.salary).join())}');
  let graine, etat, notees;
  try {
    creer(jeu, CLUB);
    jeu.call('save');
    const masseAvant = L('budgetMasse(S.clubs[S.club])');
    const x = emprunter(jeu, 75, 4), id = JSON.stringify(x.id), part = Math.round(x.salary * 0.75);
    const chez = club => L(`S.clubs[${club}].players.some(p=>p.id===${id})`);
    assert.deepEqual([chez(CLUB), chez(x.club)], [true, false]);
    assert.equal(L(`S.clubs[S.club].players.find(p=>p.id===${id}).salary`), part, 'sa fiche porte notre part');
    assert.equal(L('budgetMasse(S.clubs[S.club])'), masseAvant + part);
    const ligne = x.model.squad.find(p => p.id === x.id);
    assert.equal(ligne.salary, part);
    assert.equal(ligne.renewal.available, false);
    assert.equal(ligne.pretEntrant.club, x.club);
    // Il n'est pas à nous.
    for (const [commande, payload] of [
      ['extend_contract', { playerId: x.id, salary: Math.max(5000, x.salary * 2), years: 2, confirmed: true }],
      ['nego_ouvrir', { playerId: x.id, kind: 'renew' }],
      ['sale_list', { playerId: x.id, listed: true }],
      ['agent_negotiate', { context: x.model.clubLife.clubSupport.context, id: x.id, years: 2, policy: L('Object.keys(CDAgentsV71.POLICY)[0]') }]
    ]) {
      const r = jeu.brut(commande, payload);
      assert.equal(r.ok, false, commande); assert.match(r.error, /prêt/i, commande + ' : ' + r.error);
    }
    assert.equal(L(`pretsProsSortants(S).some(l=>l.id===${id})`), true, 'protégé sur le marché');
    assert.equal(L(`repriseJoueurs(S.clubs[S.club]).find(p=>p.id===${id}).bloque`), true, 'le propriétaire ne peut pas le vendre');
    J.semaine(jeu);
    assert.equal(L('S.pretsEntrants.prets[0].paye'), x.salary - part, 'le prêteur paie sa part');
    assert.equal(chez(CLUB), true);
    // Journal pris avant l'enregistrement mensuel (qui le vide) : demandes et semaine jouée à rejouer.
    graine = jeu.bridge.vm.seed();
    etat = lireEtat();
    notees = fs.readFileSync(path.join(profil(partie), FILE), 'utf8').trim().split('\n').map(l => JSON.parse(l)).filter(l => typeof l.c === 'string');
    fs.mkdirSync(profil(reprise), { recursive: true });
    for (const f of ['donnees.json', FILE]) fs.copyFileSync(path.join(profil(partie), f), path.join(profil(reprise), f));
    for (let w = 0; w < 6 && chez(CLUB); w++) J.semaine(jeu);
    assert.deepEqual([chez(CLUB), chez(x.club)], [false, true], 'rentré à l’échéance');
    assert.equal(L(`S.clubs[${x.club}].players.find(p=>p.id===${id}).salary`), x.salary);
    assert.equal(L('S.pretsEntrants.prets[0].statut'), 'termine');
  } finally { jeu.bridge.close(); }

  jeu = ouvrir({ ...options, dataDir: reprise });
  L = J.lire(jeu);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice?.replayed, notice?.total, notice?.alert], [notees.length, notees.length, false], notice?.text);
    assert.ok(notees.some(a => a.c === 'pret_entrant_demander'), 'demandes au journal');
    assert.equal(jeu.bridge.vm.seed(), graine);
    assert.deepEqual(lireEtat(), etat);
  } finally { jeu.bridge.close(); }
});

test('1er juillet : l’emprunté rentre avant les fins de contrat, jamais traité comme un des nôtres', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const L = J.lire(jeu), run = J.run(jeu);
  try {
    creer(jeu, CLUB);
    const x = emprunter(jeu, 100, 'saison'), id = JSON.stringify(x.id);
    const juillet = L(E.appelVMHorsFenetre('S', 'CDWorldCareer.calendarToday(S)'));
    assert.equal(juillet.joueurs.find(p => p.id === x.id)?.motif, 'pret', 'annoncé parti au 1er juillet');
    preparerFin(jeu, { derniereSemaine: true });
    // Son contrat chez le prêteur s'achève cette saison : ce n'est pas à nous d'en décider.
    run(`S.clubs[S.club].players.find(p=>p.id===${id}).contractEnd=S.season`);
    assert.equal(L(`dsContratsCandidats({decisions:[]}).some(p=>p.id===${id})`), false, 'hors des fins de contrat à trancher');
    assert.ok(L(`dsContratsProjection().every(p=>p.id!==${id})`), 'hors de la masse de la saison suivante');
    J.semaine(jeu);
    assert.equal(L('S.calendrierMutations?.juillet?.saison??null'), L('S.season'), '1er juillet franchi');
    assert.equal(L(`S.clubs[S.club].players.some(p=>p.id===${id})`), false, 'rentré');
    assert.equal(L(`(S.calendrierMutations.juillet?.libres||[]).includes(${id})`), false, 'jamais libéré par notre club');
    assert.equal(L('S.pretsEntrants.prets[0].statut'), 'termine');
  } finally { jeu.fermer(); }
});
