'use strict';
// Fiche club (club_sheet) : chaque ligne de l'effectif porte la nationalité, le drapeau, les sélections,
// la taille et le poids du joueur, lus comme sur les autres écrans (nativePlayerAttributes(p).playerFacts).
// Avant le correctif, la fiche lisait p.playerFacts, absent des joueurs : ces colonnes restaient vides.
const assert = require('node:assert/strict');
const { test } = require('node:test');

test('Fiche club : identité des joueurs (nationalité, sélections, taille, poids) = faits du joueur', () => {
  const M = require('./helpers/carriere-monde.cjs');
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true });
  try {
    const model = M.creer(jeu, 0);
    const adverse = model.leagues.find(l => l.id === 'elite').rows.map(r => r.id).find(id => id !== 0);
    for (const club of [adverse, 0]) {
      const r = jeu.brut('club_sheet', { club });
      assert.equal(r.ok, true, r.error);
      const squad = r.model.clubSheet.squad;
      assert.ok(squad.length >= 25, 'effectif : ' + squad.length);
      const attendus = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(Object.fromEntries(S.clubs.find(c=>c.id===${JSON.stringify(club)}).players.map(p=>[String(p.id),nativePlayerAttributes(p).playerFacts])))`));
      for (const p of squad) {
        const f = attendus[p.id];
        assert.ok(f, 'faits du joueur ' + p.id);
        assert.equal(p.nationality, f.nationality ?? null, 'nationalité ' + p.id);
        assert.equal(p.flagCode, f.flagCode ?? null, 'drapeau ' + p.id);
        assert.equal(p.seniorCaps, f.seniorCaps ?? null, 'sélections ' + p.id);
        assert.equal(p.seniorNationName, f.seniorNationName ?? null, 'nation de sélection ' + p.id);
        assert.equal(p.heightCm, f.heightCm ?? null, 'taille ' + p.id);
        assert.equal(p.weightKg, f.weightKg ?? null, 'poids ' + p.id);
        assert.equal(p.onInternationalDuty, !!f.onInternationalDuty, 'en sélection ' + p.id);
      }
      // Aucune ligne vide : chaque joueur a une nationalité, une taille et un poids.
      assert.ok(squad.every(p => typeof p.nationality === 'string' && p.nationality.length > 0), 'nationalités renseignées (club ' + club + ')');
      assert.ok(squad.every(p => Number.isFinite(p.heightCm) && Number.isFinite(p.weightKg)), 'taille et poids renseignés (club ' + club + ')');
      assert.ok(squad.every(p => Number.isInteger(p.seniorCaps)), 'sélections renseignées (club ' + club + ')');
      // Aucune provenance exposée par la fiche.
      const texte = JSON.stringify(squad);
      for (const mot of ['Source"', 'observations', 'lnr.fr', 'premiershiprugby', 'unitedrugby', 'super.rugby', 'champrugby'])
        assert.ok(!texte.includes(mot), 'fiche sans « ' + mot + ' »');
    }
  } finally { jeu.fermer(); }
});
