'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const { runInNewContext } = require('node:vm');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const fiche = fs.readFileSync(path.join(__dirname, '../native/godot/ui/immersive08/fiche_temps_jeu.gd'), 'utf8');
function fonction(nom) {
  const debut = fiche.indexOf('static func ' + nom + '(');
  assert.ok(debut >= 0, 'fonction GDScript présente : ' + nom);
  const suite = fiche.indexOf('\nstatic func ', debut + 1);
  return fiche.slice(debut, suite < 0 ? undefined : suite);
}

// Exécute uniquement les conditions lues dans la fiche avec le dictionnaire produit par le moteur.
// La construction des contrôles et les vrais clics restent à vérifier dans Godot.
function etatLiens(player, match) {
  const app = { _live: () => ({ is_empty: () => !match }) };
  const renewal = new Map(Object.entries(player.renewal || {}));
  const contexte = { app, player, renewal, bool: Boolean, i: 4, l: ['', '', '', 'prolonger'] };
  const evaluer = expression => runInNewContext(
    expression.replace(/\band\b/g, '&&').replace(/\bor\b/g, '||').replace(/\bnot\b/g, '!'),
    contexte,
  );
  contexte._prolongation_disponible = () => evaluer(fonction('_prolongation_disponible').match(/\breturn (.+)/)[1]);
  const contrat = fonction('contrat');
  const bouton = !evaluer(contrat.match(/offre\.disabled = (.+)/)[1]);
  const role = evaluer(contrat.match(/if (.+): action = func\(\): _prolonger\(app, player\)/)[1]);
  const primes = evaluer(fonction('primes').match(/if (.+): action = func\(\): _prolonger\(app, player\)/)[1]);
  const zoneRole = fonction('temps').match(/^\t(?:(?:if (.+):)\s+)?Pieces\.rendre_cliquable\(zone_role,/m);
  assert.ok(zoneRole, 'la zone du rôle promis est définie');
  return { bouton, role, primes, zoneRole: evaluer(zoneRole[1] || 'true') };
}

test('Les liens de prolongation suivent le bouton principal pour un joueur engagé ailleurs', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    const modele = creer(jeu);
    const joueur = modele.squad.find(p => p.contractEnd === modele.meta.season && p.renewal.available);
    assert.ok(joueur, 'joueur en fin de contrat disponible pour une prolongation');
    assert.deepEqual(etatLiens(joueur, false), { bouton: true, role: true, primes: true, zoneRole: true });
    jeu.bridge.vm.run(`(() => {
      const p = player(${JSON.stringify(joueur.id)});
      const etat = calEtat(true), autre = S.clubs.find(c => c.id !== S.club), d = calPreDates(p);
      const delai = calR().preContrats.approches.delaiJours;
      const echeance = nativeCalendrierMutations.decaler(d.debut, delai);
      const avance = (Date.parse(echeance) - Date.parse(calJour())) / 86400000 + (S.worldMode.day ?? 0);
      S.round += Math.floor(avance / 7);
      S.worldMode.week = S.round;
      S.worldMode.day = avance % 7;
      etat.seq++;
      etat.preContrats.push({ id: 'pre-' + etat.seq, sens: 'depart', etat: 'signe', clubId: S.club,
        playerId: p.id, nom: p.name, pos: p.pos, autreId: autre.id, autre: autre.name, salaire: p.salary,
        annees: 1, prime: 0, date: d.debut, echeance, arrivee: d.arrivee, saison: S.season, fin: echeance });
    })()`);
    const engage = jeu.call('snapshot').squad.find(p => p.id === joueur.id);
    assert.equal(engage.renewal.available, false);
    assert.match(engage.renewal.reason, /signé un pré-contrat/);
    assert.deepEqual(etatLiens(engage, false), { bouton: false, role: false, primes: false, zoneRole: false });
    assert.deepEqual(etatLiens(joueur, true), { bouton: false, role: false, primes: false, zoneRole: false });
  } finally { jeu.fermer(); }
});
