'use strict';
// Recherche ciblée du recruteur (native/engine/recherche-ciblee.cjs ; idée FM27 n° 26, option B choisie par Léo le
// 23/11/2026) : critères lus par le moteur (maillot, rôle, note au poste et potentiel minimum, âge, indemnité,
// priorité, recruteurs), 5 000 € débités à l'envoi, nouveaux joueurs trouvés ensuite (libres ET sous contrat) qui
// deviennent observés, liste des joueurs déjà observés avec les estimations du recruteur. Carrière Monde réelle.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { factory } = require('../native/engine/recherche-ciblee.cjs');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');

const f = factory();

test('Table des rôles du moteur = table de l’écran (fiche_roles.gd)', () => {
  const gd = fs.readFileSync(path.resolve(__dirname, '../native/godot/ui/immersive08/fiche_roles.gd'), 'utf8');
  const lignes = [...gd.matchAll(/^\t\["([a-z-]+)", "([a-z]+)", "[^"]+", \[([^\]]*)\], \[([^\]]*)\]\],$/gm)];
  const liste = s => [...s.matchAll(/"([A-Za-z]+)"/g)].map(x => x[1]);
  const ecran = lignes.map(m => [m[1], m[2], liste(m[3]), liste(m[4])]);
  assert.equal(ecran.length, 30);
  assert.deepEqual(f.ROLES.map(r => [r[0], r[1], r[2].slice(), r[3].slice()]), ecran);
});

test('Priorité et recruteurs : nombre de nouveaux joueurs et semaines de travail', () => {
  const n = (priority, scouts) => f._tests.nombreNouveaux({ priority, scouts: Array(scouts).fill(0).map((_, i) => 's' + i) });
  assert.deepEqual([n('prioritaire', 1), n('standard', 1), n('continue', 1)], [3, 2, 1]);
  assert.deepEqual([n('standard', 0), n('standard', 2), n('standard', 3), n('standard', 5)], [2, 3, 4, 4], 'un recruteur de plus = un joueur de plus (+2 au plus)');
  assert.deepEqual(f.SEMAINES, { prioritaire: 1, standard: 2, continue: 2 });
  assert.equal(f.COUT, 5000);
});

test('Carrière Monde : mission payée, critères tenus, nouveaux joueurs observés, recherche continue relancée', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, simulation: true });
  try {
    let m = creer(jeu);
    // Ancienne recherche (lignes de journal sans la marque rechercheFM) : la nouvelle est dans tests/recherche-ciblee-fm.cjs.
    jeu.bridge.vm.run('globalThis.nativeAncienneRechercheFM=true');
    const etat = () => JSON.parse(jeu.call('export').meta.exportText).state;
    const rc = m.clubLife.rechercheCiblee;
    assert.equal(rc.cout, 5000);
    assert.equal(rc.disponible, true);
    assert.ok(rc.recruteurs.length >= 1, 'recruteurs du staff');
    // Un seul recruteur envoyé (cas réel avant l'alignement titre/rôle, accord du directeur 03/12) : le barème « 3 au plus » reste exact.
    const scouts = rc.recruteurs.map(x => x.id).slice(0, 1);
    const tousRecruteurs = rc.recruteurs.map(x => x.id);
    const base = { family: 7, maxAge: 30, budget: 10000000, maxWage: 100000, confirmed: true, position: 12, minNote: 0, minPotential: 0, minAge: 18, scouts };
    // Compteur de débits de mission (indépendant des autres flux de la caisse, qui varient avec la division).
    jeu.bridge.vm.run('globalThis.__debits=[];(()=>{const a=createScoutMission;createScoutMission=function(){const c=S.clubs[S.club].cash,r=a.apply(this,arguments);globalThis.__debits.push(c-S.clubs[S.club].cash);return r;};Object.assign(createScoutMission,a);})()');
    const debits = () => JSON.parse(jeu.bridge.vm.run('JSON.stringify(globalThis.__debits)'));
    // Critères refusés avant tout paiement.
    let s = etat();
    const avant = s.clubs[s.club].cash;
    for (const faux of [{ role: 'pilier-mobile' }, { family: 6 }, { priority: 'urgente' }, { scouts: ['inconnu'] }, { minAge: 31 }]) {
      const r = jeu.brut('scout_mission', { ...base, role: 'centre-perceur', priority: 'standard', ...faux });
      assert.equal(r.ok, false, JSON.stringify(faux));
    }
    s = etat();
    assert.equal(s.clubs[s.club].cash, avant, 'aucun débit sur un refus');
    // Prioritaire : 5 000 €, une semaine de travail.
    m = jeu.call('scout_mission', { ...base, role: 'centre-perceur', minNote: 60, minAge: 21, maxAge: 29, priority: 'prioritaire' });
    s = etat();
    assert.equal(avant - s.clubs[s.club].cash, 5000);
    const job = s.manager.missions.at(-1);
    assert.equal(job.remaining, 1);
    assert.equal(job.cible.priority, 'prioritaire');
    assert.equal(m.clubLife.rechercheCiblee.missions.length, 1);
    // Continue : relancée sans frais en fin de file.
    m = jeu.call('scout_mission', { ...base, family: 4, position: 9, priority: 'continue', minNote: 0, maxAge: 35 });
    const premierCycle = m.clubLife.rechercheCiblee.missions.find(j => j.priorite === 'continue');
    assert.equal(premierCycle.rechercheId, premierCycle.id, 'la recherche commence à l’identifiant du premier cycle');
    s = etat();
    assert.equal(avant - s.clubs[s.club].cash, 10000);
    let cycleRelance;
    const suivre = {
      ...jeu,
      call(command, payload) {
        const model = jeu.call(command, payload);
        cycleRelance ??= model.clubLife.rechercheCiblee.missions.find(j => j.priorite === 'continue' && j.cycle === 2);
        return model;
      },
    };
    m = jouer(suivre, m, 4);
    s = etat();
    assert.ok(cycleRelance, 'le premier rapport déclenche le deuxième cycle');
    assert.notEqual(cycleRelance.id, premierCycle.id, 'le nouveau cycle a son propre identifiant');
    assert.equal(cycleRelance.rechercheId, premierCycle.rechercheId, 'le premier rapport garde la même recherche ouverte');
    assert.ok(s.manager.reports.some(r => r.mission === premierCycle.id), 'le premier rapport a été produit');
    const rapports = s.manager.reports.filter(r => r.mission === job.id);
    assert.ok(rapports.length >= 1 && rapports.length <= 6, 'pistes en nombre raisonnable');
    const nouveaux = rapports.filter(r => !r.cible.connu);
    assert.ok(nouveaux.length <= 3, 'Prioritaire : 3 nouveaux au plus');
    for (const r of rapports) {
      assert.equal(r.cible.maillot, 12);
      assert.ok(r.age >= 21 && r.age <= 29, 'âge tenu');
      assert.ok(r.note >= 60, 'note au poste minimum tenue');
    }
    const connus = new Set(m.clubLife.rechercheCiblee.connus.map(x => x.id));
    for (const r of nouveaux) assert.ok(connus.has(r.playerId), 'nouveau joueur trouvé = joueur observé');
    const continues = s.manager.missions.filter(j => j.cible?.priority === 'continue');
    assert.ok(continues.length >= 2, 'recherche continue relancée');
    assert.ok(continues.every((j, i) => j.cible.cycle === i + 1));
    // Coût des missions = 10 000 € exactement (2 envois à 5 000 €) ; la relance « continue » ne débite ni ne rembourse rien :
    // aucun autre appel de création de mission, donc aucun autre débit. (La caisse brute varie avec la division.)
    assert.deepEqual(debits(), [5000, 5000]);
    const journal = s.manager.inbox.filter(x => /^Recherche ciblée/.test(x.title));
    assert.ok(journal.length >= 2, 'message à chaque rapport');
    // Liste des joueurs déjà observés : estimations seulement, jamais la note exacte.
    for (const x of m.clubLife.rechercheCiblee.connus) {
      assert.ok(['observed', 'deep'].includes(x.suivi));
      assert.equal(x.familiarite.length, 15);
      assert.ok(Object.keys(x.estime.postes).length >= 1);
      assert.equal(x.rating ?? null, null);
      assert.equal(x.positionRatings, undefined);
    }
    assert.ok(m.clubLife.rechercheCiblee.connus.some(x => x.club !== null), 'joueurs sous contrat ailleurs aussi');
    // Deux recruteurs envoyés : un joueur de plus au plus (Prioritaire : 4 nouveaux au plus).
    assert.ok(tousRecruteurs.length >= 2, 'le responsable du recrutement compte comme recruteur');
    m = jeu.call('scout_mission', { ...base, scouts: tousRecruteurs.slice(0, 2), role: 'centre-perceur', minNote: 0, minAge: 18, maxAge: 35, priority: 'prioritaire' });
    const duo = etat().manager.missions.at(-1);
    assert.deepEqual(duo.cible.scouts.length, 2);
    m = jouer(jeu, m, 2);
    const nouveauxDuo = etat().manager.reports.filter(r => r.mission === duo.id && !r.cible.connu);
    assert.ok(nouveauxDuo.length <= 4, 'Prioritaire à deux recruteurs : 4 nouveaux au plus');
  } finally { jeu.fermer(); }
});
