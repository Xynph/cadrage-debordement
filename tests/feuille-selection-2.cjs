'use strict';
// Feuille de match de la sélection « comme FM » (04/12/2026), partie 2/2 : double poste (club + sélection).
// Réglage propre à la sélection (04/12/2026) : « Je fais moi-même » par défaut même quand le staff compose au club, et un
// choix fait en sélection ne change pas le réglage du club (ni l'inverse) ; « Le staff complète » garde les choix du
// manager et comble seulement les trous.
const { test } = require('node:test');
const { assert, VIDE_XV, VIDE_BANC, selectionneur, jusqua, completer, poser, jouee, lire } = require('./helpers/feuille-selection-commun.cjs');

test('Double poste : réglage de sélection indépendant du club, feuille vide refusée, trous comblés en « vides »', () => {
  const { jeu, model: depart, nation } = selectionneur('dual', 'staff');
  try {
    let model = jusqua(jeu, depart, m => !!m.international.choicesBySlot, 'rassemblement');
    const f = model.international.feuille;
    assert.ok(f, 'model.international.feuille exposée');
    assert.deepEqual([f.mode, f.compte, f.complete], ['manuel', 0, false]);
    const cinq = completer(model.international.choicesBySlot).map((id, i) => i < 5 ? id : null);

    // Pas de fuite : un convoqué d'un AUTRE club a son Niveau lisible sur la feuille de la sélection, mais reste « ? » au
    // Recrutement (marché) et dans la fiche de son club (commande club_sheet, celle de la fiche joueur d'un autre club).
    // knowledge.exact y reste vrai (option « Précises » : qualités en clair) ; c'est le Niveau qui doit rester inconnu.
    const camp = new Set(model.international.callups.filter(c => c.nation === nation).flatMap(c => c.playerIds));
    const clubDe = lire(jeu, 'Object.fromEntries(nativeInternationalRoster().filter(p=>p.clubId!=null&&p.clubId!==S.club).map(p=>[p.id,p.clubId]))');
    const autres = model.international.squad.filter(p => camp.has(p.id) && clubDe[p.id] != null);
    assert.ok(autres.length > 0, 'au moins un convoqué d’un autre club dans la feuille');
    const autre = autres[0];
    assert.equal(typeof autre.rating, 'number', 'feuille de sélection : Niveau du convoqué lisible');
    assert.equal(autre.knowledge?.selection, true);
    assert.equal(autre.knowledge?.exact, true);
    const r0 = jeu.brut('club_sheet', { club: Number(clubDe[autre.id]) });
    assert.equal(r0.ok, true, r0.error);
    const dansSonClub = (r0.model.clubSheet?.squad || []).find(p => p.id === autre.id);
    assert.ok(dansSonClub, 'le convoqué figure dans la fiche de son club');
    const auMarche = (r0.model.market || []).find(p => p.id === autre.id);
    for (const [ou, vu] of [['fiche de son club', dansSonClub], ['Recrutement', auMarche]]) {
      if (!vu) continue;
      assert.equal(vu.rating ?? null, null, ou + ' : Niveau inconnu (« ? »)');
      assert.notEqual(vu.knowledge?.selection, true, ou + ' : pas de marque de sélection');
    }
    assert.ok(!JSON.stringify(r0.model.clubSheet).includes('connuSelection'), 'marque interne absente de la fiche du club');

    model = jusqua(jeu, model, m => !!m.international.currentManagedFixture, 'jour du match');
    const match = model.international.currentManagedFixture;
    let r = jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.equal(r.ok, false, 'feuille vide refusée');
    assert.match(r.error, /Feuille 0\/23/);
    assert.deepEqual([...model.international.feuille.lineup, ...model.international.feuille.reserves], [...VIDE_XV, ...VIDE_BANC]);

    // Cinq choix puis « Le staff comble » : les cinq restent à leur place, le staff complète les 18 autres.
    r = poser(jeu, cinq);
    assert.equal(r.ok, true, r.error);
    r = jeu.brut('national_set_feuille_mode', { mode: 'vides' });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.model.meta.feuilleMode, 'staff', 'réglage du club inchangé par la sélection');
    assert.equal(r.model.international.feuille.mode, 'vides');
    assert.equal(r.model.international.feuille.complete, true, 'le staff complète au coup d’envoi');
    r = jeu.brut('set_delegation', { key: 'feuille', mode: 'manuel' });
    assert.equal(r.ok, true, r.error);
    assert.equal(r.model.international.feuille.mode, 'vides', 'réglage de la sélection inchangé par le club');
    r = jeu.brut('set_delegation', { key: 'feuille', mode: 'staff' });
    assert.equal(r.ok, true, r.error);
    r = jeu.brut('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.equal(r.ok, true, r.error);
    const entres = jouee(jeu, match.id, nation);
    assert.ok(entres && entres.length > 15 && new Set(entres).size === entres.length, 'XV complet joué');
    assert.deepEqual(entres.slice(0, 5), cinq.slice(0, 5), 'choix du manager gardés à leur place');
  } finally { jeu.fermer(); }
});
