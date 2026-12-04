'use strict';

// Contrats courts (sans carrière) : le courrier du président, la tuile Saison du Bureau et la carte de chargement
// lisent le même jalon du conseil que les écrans, sans afficher l'ancienne cible pendant « Saison suivante ».
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');

const lire = fichier => fs.readFileSync(path.join(__dirname, '..', fichier), 'utf8');

// Fonctions internes du générateur de courrier, évaluées sur un faux contexte F.
function courrier() {
  const source = lire('native/engine/club-mail.cjs');
  const objectif = source.match(/const objectifConseil = F => \{[\s\S]*?\r?\n {2}\};/)?.[0];
  const president = source.match(/ {4}president\(F, t\) \{[\s\S]*?\r?\n {4}\},/)?.[0];
  assert.ok(objectif, 'le courrier lit le jalon du conseil');
  assert.ok(president, 'générateur du courrier du président');
  // Marque de rejeu des règles de direction : hors rejeu, le courrier suit les règles de la PR.
  const ancien = source.match(/const ancienCourrier = \(\) => [^\r\n]*;/)?.[0];
  assert.ok(ancien, 'le courrier lit la marque de rejeu');
  return new Function('pick', `${ancien}\n${objectif}\nreturn { objectifConseil, ...{ ${president.trim().replace(/,$/, '')} } };`)(liste => liste[0]);
}

function contexte({ statut, cible = 12, rang = 9, joues = 3 } = {}) {
  const lignes = Array.from({ length: 14 }, (_, i) => ({ clubId: i + 1 === rang ? 7 : 100 + i }));
  return {
    dow: 0, d: '2027-10-03', season: Array.from({ length: joues }),
    rows: () => lignes,
    s: { club: 7, round: 5, trust: 72, nativeBoardCalendar: { objectives: [
      { id: 'pres:2:7:rank', type: 'rank', target: cible, ...(statut ? { status: statut } : {}) }] } },
  };
}

test('Monde : le courrier du président reprend le jalon et le verdict du Bureau', () => {
  const { objectifConseil, president } = courrier();
  const t = { variantes: { haute: ['Continue comme ça, le projet avance.'] } };
  assert.equal(objectifConseil(contexte({ statut: 'met' })), 'Objectif du conseil : Top 12 · Atteint.');
  assert.equal(objectifConseil(contexte({ statut: 'missed' })), 'Objectif du conseil : Top 12 · Manqué.');
  assert.equal(objectifConseil(contexte({ statut: 'unverified' })), 'Objectif du conseil : Top 12 · Non vérifié.');
  // Saison en cours : mêmes seuils de tendance que le Bureau (cible − rang).
  assert.equal(objectifConseil(contexte({ rang: 9 })), 'Objectif du conseil : Top 12 · en avance.');
  assert.equal(objectifConseil(contexte({ rang: 11 })), 'Objectif du conseil : Top 12 · dans l’objectif.');
  assert.equal(objectifConseil(contexte({ rang: 14 })), 'Objectif du conseil : Top 12 · à portée.');
  assert.equal(objectifConseil(contexte({ cible: 1, rang: 6 })), 'Objectif du conseil : Titre · en retard.');
  assert.equal(objectifConseil(contexte({ joues: 0 })), 'Objectif du conseil : Top 12 · à lancer.');
  const [mail] = president(contexte({ statut: 'met' }), t);
  assert.equal(mail.vars.message, 'Continue comme ça, le projet avance. Objectif du conseil : Top 12 · Atteint.');
  const sansJalon = contexte();
  sansJalon.s.nativeBoardCalendar = null;
  assert.equal(president(sansJalon, t)[0].vars.message, 'Continue comme ça, le projet avance.');
});

test('Monde : la tendance du courrier suit les seuils de la tuile du Bureau', () => {
  const bureau = lire('native/godot/ui/immersive08/office_priorites_groupe.gd');
  for (const mot of ['en avance', 'dans l’objectif', 'à portée', 'en retard', 'Atteint', 'Manqué', 'Non vérifié'])
    assert.ok(bureau.includes(`"${mot}"`), `tendance du Bureau : ${mot}`);
});

test('Monde : le libellé de la tuile Saison affiche tout verdict définitif, comme son infobulle', () => {
  const saison = lire('native/godot/ui/immersive08/office_saison.gd');
  const ligne = saison.split(/\r?\n/).find(l => /var libelle := "Objectif · %s"/.test(l));
  assert.ok(ligne, 'libellé de la jauge d’objectif');
  for (const verdict of ['Atteint', 'Manqué', 'Non vérifié']) assert.ok(ligne.includes(`"${verdict}"`), verdict);
  assert.match(saison, /"aide": "Objectif du conseil : %s · %s" % \[objectif\.label, objectif\.trend\]/);
});

test('Monde : la carte de « Saison suivante » ne montre pas la cible de la saison achevée', () => {
  const etat = lire('native/godot/main_etat.gd');
  const bloc = etat.slice(etat.indexOf('static func command_wait_context('), etat.indexOf('static func wait_division('));
  assert.match(bloc, /if not objectif\.is_empty\(\) and command != "next_season":\s*\r?\n\s*facts\.append\("Objectif fixé par la direction/);
});
