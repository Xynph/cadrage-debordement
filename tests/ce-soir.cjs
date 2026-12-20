'use strict';
// « Ce soir » (native/engine/ce-soir.cjs) : cas écrits à la main sur un modèle réduit gelé (toute écriture ferait
// échouer le test), puis les garanties de variété et de mots : jamais deux fois la même phrase de suite, aucun chiffre
// ni explication à l'écran, aucune promesse de récompense.
const test = require('node:test');
const assert = require('node:assert/strict');
const C = require('../native/engine/ce-soir.cjs');

const gele = o => { if (o && typeof o === 'object') { Object.values(o).forEach(gele); Object.freeze(o); } return o; };
const club = (id, name, rank) => ({ id, name, rank });
const MOI = club(29, 'Valence Romans Drôme XV', 4);
const ADV = { 7: club(7, 'Aurillac Cantal XV', 3), 8: club(8, 'Brive Corrèze XV', 9), 9: club(9, 'Tarbes Pyrénées XV', 5) };
let n = 0;
const joue = (adv, pour, contre, date, domicile = true) => ({ id: 'f' + (++n), played: true, date, label: 'Division · J' + n, phase: 'league',
  home: domicile ? MOI : ADV[adv], away: domicile ? ADV[adv] : MOI, score: domicile ? [pour, contre] : [contre, pour] });
const aVenir = (adv, date, extra = {}) => ({ id: 'g' + (++n), date, phase: 'league', home: MOI, away: ADV[adv], ...extra });
function modele(calendar, next, club_ = MOI) { n = 0; return gele({ club: club_, calendar, next: next || null, league: [{ id: club_.id, played: calendar.filter(f => f.played).length }] }); }

test('victoire ordinaire : phrase de victoire, prochain adversaire neutre, sauvegardé, deux sorties', () => {
  const m = modele([joue(8, 24, 15, '2026-09-05')], { home: MOI, away: ADV[7], date: '2026-09-12', phase: 'league' });
  const c = C.contenu(m);
  assert.equal(c.afficher, true);
  assert.equal(c.resultat.issue, 'victoire');
  assert.equal(c.resultat.ecart, 'normal');
  assert.match(c.gabi.cle, /^victoire:\d$/);
  assert.equal(c.sauvegarde, 'Sauvegardé');
  assert.deepEqual(Object.keys(c.libelles), ['continuer', 'arreter', 'bloc_match', 'bloc_joueurs', 'bloc_ensuite', 'bloc_calendrier', 'col_joueur', 'col_poste', 'col_note', 'domicile', 'exterieur']);
  assert.equal(c.prochain.adversaire, 'Aurillac Cantal XV');
  assert.match(c.prochain.texte, /Aurillac Cantal XV/);
  assert.match(c.prochain.texte, /samedi 12 septembre/);
});

test('large victoire, large défaite, victoire serrée, défaite serrée, nul : chacun sa phrase', () => {
  const bassin = (pour, contre) => C.contenu(modele([joue(8, pour, contre, '2026-09-05')])).gabi.cle.split(':')[0];
  assert.equal(bassin(45, 10), 'victoire_large');
  assert.equal(bassin(10, 45), 'defaite_large');
  assert.equal(bassin(17, 15), 'victoire_serree');
  assert.equal(bassin(15, 17), 'defaite_serree');
  assert.equal(bassin(20, 20), 'nul');
  assert.equal(bassin(10, 20), 'defaite');
});

test('série : trois victoires de suite, deux défaites de suite', () => {
  const trois = C.contenu(modele([joue(8, 20, 10, '2026-09-05'), joue(9, 22, 12, '2026-09-12'), joue(7, 30, 20, '2026-09-19')]));
  assert.equal(trois.serie.sorte, 'victoires'); assert.equal(trois.serie.n, 3);
  assert.equal(trois.gabi.cle.split(':')[0], 'victoire_serie');
  const deux = C.contenu(modele([joue(8, 10, 20, '2026-09-05'), joue(9, 12, 22, '2026-09-12')]));
  assert.equal(deux.serie.sorte, 'defaites'); assert.equal(deux.serie.n, 2);
  assert.equal(deux.gabi.cle.split(':')[0], 'defaite_serie');
  const coupee = C.contenu(modele([joue(8, 10, 20, '2026-09-05'), joue(9, 22, 12, '2026-09-12')]));
  assert.equal(coupee.serie.n, 1, 'une victoire coupe la série de défaites');
  assert.match(trois.gabi.texte, /^Trois victoires de suite|^Trois d'affilée|^Ça devient|^La confiance/, 'le nombre est en lettres, jamais en chiffre');
});

test('le prochain adversaire est chargé : phase finale > derby > revanche > voisin de classement > série en jeu', () => {
  const charge = (calendar, next) => C.contenu(modele(calendar, next)).prochain.charge;
  const suiv = (adv, extra = {}) => ({ home: MOI, away: ADV[adv], date: '2026-09-19', phase: 'league', ...extra });
  assert.deepEqual(charge([joue(8, 20, 10, '2026-09-05')], suiv(7, { phase: 'semi' }))[0], 'phase');
  assert.deepEqual(charge([joue(8, 20, 10, '2026-09-05')], suiv(7, { derby: { tension: 70 } }))[0], 'derby');
  assert.ok(charge([joue(7, 10, 20, '2026-08-29'), joue(8, 20, 10, '2026-09-05')], suiv(7)).includes('revanche'), 'perdu contre eux plus tôt : revanche');
  assert.ok(!charge([joue(7, 20, 10, '2026-08-29'), joue(8, 20, 10, '2026-09-05')], suiv(7)).includes('revanche'), 'gagné contre eux : pas de revanche');
  assert.ok(charge([joue(8, 20, 10, '2026-09-05')], suiv(7)).includes('devant'), '3e contre notre 4e : juste devant');
  assert.ok(charge([joue(8, 20, 10, '2026-09-05')], suiv(9)).includes('derriere'), '5e : juste derrière');
  const perime = gele({ ...modele([joue(8, 20, 10, '2026-09-05')], suiv(7)), league: [{ id: 29, played: 0 }] });
  assert.ok(!C.contenu(perime).prochain.charge.includes('devant'), 'classement pas encore à jour : jamais de voisin de classement');
  assert.deepEqual(charge([joue(8, 20, 10, '2026-09-05')], suiv(8)), [], 'rien de particulier : neutre');
  const serie = charge([joue(8, 20, 10, '2026-09-05'), joue(9, 20, 10, '2026-09-12')], suiv(8));
  assert.ok(serie.includes('serie_victoires'));
  assert.equal(C.contenu(modele([joue(8, 20, 10, '2026-09-05')], suiv(8))).prochain.texte.includes('{'), false, 'aucune variable laissée');
  const lies = C.contenu(modele([joue(7, 10, 20, '2026-08-29'), joue(8, 20, 10, '2026-09-05')], suiv(7, { derby: { tension: 70 } }))).prochain;
  assert.deepEqual(lies.etiquettes, ['Derby', 'Revanche'], 'deux étiquettes au plus, en mots');
});

test('sans prochain match annoncé (fin de saison) ou sans match joué : pas de ligne inventée', () => {
  assert.equal(C.contenu(modele([joue(8, 20, 10, '2026-09-05')])).prochain, null);
  const rien = C.contenu(modele([]));
  assert.equal(rien.afficher, false);
  assert.equal(C.contenu({}).afficher, false);
  // Le prochain match du moteur ne peut pas être antérieur au dernier joué : le calendrier prend le relais.
  const m = modele([joue(8, 20, 10, '2026-09-05'), aVenir(9, '2026-09-12')], { home: MOI, away: ADV[7], date: '2026-09-05' });
  assert.equal(C.contenu(m).prochain.adversaire, 'Tarbes Pyrénées XV');
});

test('jamais la même phrase deux fois de suite, quel que soit le calendrier', () => {
  for (const [pour, contre] of [[24, 15], [45, 10], [17, 15], [10, 20], [10, 45], [15, 17], [20, 20]]) {
    for (let longueur = 2; longueur <= 6; longueur++) {
      const cal = [];
      for (let k = 0; k < longueur; k++) cal.push(joue(8 + (k % 2), pour, contre, '2026-09-' + String(5 + k * 7).padStart(2, '0')));
      let precedent = null;
      for (let k = 1; k <= longueur; k++) {
        const c = C.contenu(modele(cal.slice(0, k)));
        if (precedent && precedent.gabi.cle.split(':')[0] === c.gabi.cle.split(':')[0]) assert.notEqual(precedent.gabi.texte, c.gabi.texte, `deux fois « ${c.gabi.texte} » de suite`);
        precedent = c;
      }
    }
  }
});

test('mots : aucun chiffre, aucune explication, aucune promesse, immersion préservée', () => {
  const tous = [];
  for (const liste of Object.values(C.TEXTES.gabi)) tous.push(...liste);
  for (const liste of Object.values(C.TEXTES.prochain)) tous.push(...liste);
  for (const t of tous) {
    assert.ok(t.length <= 80, `court : ${t}`);
    assert.doesNotMatch(t, /\d/, `aucun chiffre : ${t}`);
    assert.doesNotMatch(t, /fictif|test|récompense|bonus|reviens|reviendr|gagneras|promet/i, `ni méta, ni promesse : ${t}`);
  }
  for (const [cle, liste] of Object.entries(C.TEXTES.gabi)) { assert.ok(liste.length >= 3, 'au moins trois variantes : ' + cle); assert.equal(new Set(liste).size, liste.length); }
  assert.ok(Object.keys(C.TEXTES.gabi).length >= 9);
});

test('lecture seule : le modèle gelé n\'est jamais écrit', () => {
  const m = modele([joue(8, 20, 10, '2026-09-05'), joue(9, 22, 12, '2026-09-12')], { home: MOI, away: ADV[7], date: '2026-09-19', phase: 'league' });
  assert.doesNotThrow(() => C.contenu(m));
  assert.deepEqual(C.contenu(m), C.contenu(m), 'déterministe');
});
