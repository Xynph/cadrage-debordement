'use strict';
// Groupe du sélectionneur (22/12/2026), carrières Monde world-champ : le staff propose sa liste, le manager remplace un
// convoqué par un joueur appelable (commande national_set_groupe, lecture national_groupe).
//  a. sélectionneur seul : lecture seule, échange, refus, Niveau du nouveau convoqué connu, match joué avec lui, puis gardé ;
//     journal coupé rejoué à l'identique ; ligne sans la marque `groupeSelection` : commande refusée ;
//  b. double poste : un joueur de mon club appelé quitte la feuille du club et y est absent ; libéré, il y revient.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=3000', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test, after } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const E = require('./helpers/effets-simules.cjs');
const { jusqua, completer, poser, jouee, lire } = require('./helpers/feuille-selection-commun.cjs');

const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-groupe-'));
after(() => fs.rmSync(racine, { recursive: true, force: true }));
const etat = jeu => jeu.bridge.vm.run('JSON.stringify(S)');
const camp = (jeu, nation) => lire(jeu, `(c=>c.callups.find(r=>r.nation===${JSON.stringify(nation)}&&r.from<=c.date&&c.date<=r.through))(S.national.career)`);
const rassemblement = m => !!m.international.choicesBySlot;

test('(a) sélectionneur seul : remplacer un convoqué, refus, match, rejeu du journal', { timeout: 1800000 }, () => {
  const partie = path.join(racine, 'partie'), coupe = path.join(racine, 'coupe'), copie = path.join(racine, 'copie');
  const jeu = E.ouvrir(partie, { savePolicy: 'mois', deferredCommits: false });
  let attendu, avant;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', nationalRole: 'nation', nation: 'ENG' }));
    if (!rassemblement(model)) {
      assert.equal(jeu.brut('national_groupe').ok, false, 'hors rassemblement : pas de groupe');
      assert.equal(jeu.brut('national_set_groupe', { sortant: 'a', entrant: 'b' }).ok, false, 'hors rassemblement : refus');
      model = jusqua(jeu, model, rassemblement, 'rassemblement');
    }
    avant = etat(jeu);
    const groupe = jeu.call('national_groupe').nationalGroupe;
    assert.equal(etat(jeu), avant, 'lecture seule');
    assert.equal(groupe.nation, 'ENG');
    assert.deepEqual(groupe.convoques.map(p => p.id), camp(jeu, 'ENG').playerIds, 'le groupe du staff');
    assert.ok(groupe.convoques.every(p => typeof p.rating === 'number'), 'Niveau de mes convoqués connu');
    assert.ok(groupe.candidats.length > 0, 'des joueurs appelables');
    const pris = new Set(lire(jeu, 'S.national.career.callups.filter(r=>r.through>=S.national.career.date).flatMap(r=>r.playerIds)'));
    for (const p of groupe.candidats) {
      assert.ok(!pris.has(p.id), 'candidat libre : ' + p.id);
      assert.equal(p.rating ?? null, null, 'Niveau chiffré caché hors du groupe : ' + p.id);
      for (const k of ['attributesV2', 'positionRatings', 'potential', 'niveauLigne', 'connuSelection', 'estimeSelection', 'condition']) assert.equal(p[k], undefined, 'champ ' + k);
      // Le sélectionneur connaît les joueurs de son pays : chaque appelable a une estimation du staff, jamais « ? ».
      assert.ok(p.niveauCalcule || p.ratingRange && p.ratingRange.max - p.ratingRange.min >= 4, 'Niveau estimé de l’appelable : ' + p.id);
      assert.notEqual(p.knowledge?.stage, 'unobserved', 'appelable connu du staff : ' + p.id);
    }
    const parFamille = {};
    for (const p of groupe.candidats) parFamille[p.fam] = (parFamille[p.fam] ?? 0) + 1;
    assert.ok(Object.values(parFamille).every(n => n <= 8), 'huit propositions par famille au plus');

    // Le même poste, un joueur de club contre un autre.
    const entrant = groupe.candidats.find(p => !p.renfort && groupe.convoques.some(q => q.fam === p.fam));
    const sortant = [...groupe.convoques].reverse().find(p => p.fam === entrant.fam);
    for (const [quoi, payload] of [['inconnu', { sortant: sortant.id, entrant: 'personne' }], ['déjà convoqué', { sortant: sortant.id, entrant: groupe.convoques[0].id }],
      ['hors du groupe', { sortant: entrant.id, entrant: entrant.id }], ['incomplet', { sortant: sortant.id }], ['champ en trop', { sortant: sortant.id, entrant: entrant.id, x: 1 }]]) {
      assert.equal(jeu.brut('national_set_groupe', payload).ok, false, 'refus : ' + quoi);
    }
    assert.equal(etat(jeu), avant, 'refus sans effet');

    jeu.call('save');
    const graine = jeu.bridge.vm.seed();
    model = jeu.call('national_set_groupe', { sortant: sortant.id, entrant: entrant.id });
    assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage');
    const ids = camp(jeu, 'ENG').playerIds;
    assert.deepEqual(ids, groupe.convoques.map(p => p.id === sortant.id ? entrant.id : p.id), 'un pour un');
    const vu = model.international.squad.find(p => p.id === entrant.id);
    assert.ok(vu && typeof vu.rating === 'number' && vu.knowledge?.selection === true, 'nouveau convoqué : Niveau connu');
    assert.ok(!model.international.squad.some(p => p.id === sortant.id), 'joueur libéré hors de la feuille');
    const apres = jeu.call('national_groupe').nationalGroupe;
    assert.ok(apres.candidats.every(p => p.id !== entrant.id), 'il n’est plus appelable');

    // Journal coupé : même groupe à la reprise ; ligne sans marque : refusée, groupe du staff.
    attendu = lire(jeu, 'S.national');
    E.couper(partie, coupe); E.couper(partie, copie);
    const lignes = E.lignes(copie);
    const ligne = lignes.find(l => l.c === 'national_set_groupe');
    assert.equal(ligne?.groupeSelection, true, 'ligne marquée');
    fs.writeFileSync(path.join(E.profil(copie), 'journal-actions.jsonl'), lignes.map(l => { const { groupeSelection, ...reste } = l; return JSON.stringify(reste) + '\n'; }).join(''));

    // Le match : le nouveau convoqué joue, puis ne peut plus sortir du groupe.
    model = jusqua(jeu, model, m => !!m.international.currentManagedFixture, 'jour du match');
    const match = model.international.currentManagedFixture;
    const choix = model.international.choicesBySlot;
    const place = choix.lineup.findIndex(l => l.includes(entrant.id));
    assert.ok(place >= 0, 'le nouveau convoqué est proposé au XV');
    const force = { lineup: choix.lineup.map((l, i) => i === place ? [entrant.id] : l.filter(id => id !== entrant.id)), reserves: choix.reserves.map(l => l.filter(id => id !== entrant.id)) };
    const r = poser(jeu, completer(force));
    assert.equal(r.ok, true, r.error);
    jeu.call('national_play_match', { fromDate: match.date, fixtureId: match.id });
    assert.ok(jouee(jeu, match.id, 'ENG').includes(entrant.id), 'il a joué');
    const fin = jeu.brut('national_groupe');
    if (fin.ok) {
      assert.equal(fin.model.nationalGroupe.convoques.find(p => p.id === entrant.id).joue, true);
      const autre = fin.model.nationalGroupe.candidats[0];
      const refus = jeu.brut('national_set_groupe', { sortant: entrant.id, entrant: autre.id });
      assert.equal(refus.ok, false);
      assert.match(refus.error, /déjà joué/);
    }
    jeu.call('save');
  } finally { jeu.bridge.close(); }

  const rejouer = dir => {
    const j = E.ouvrir(dir);
    try { const m = j.call('snapshot'); return { notice: m.meta.autosave.notice, national: lire(j, 'S.national') }; } finally { j.bridge.close(); }
  };
  const b = rejouer(coupe);
  assert.deepEqual(b.national, attendu, 'reprise identique : ' + b.notice?.text);
  const c = rejouer(copie);
  assert.deepEqual(c.national, JSON.parse(avant).national, 'sans la marque : groupe du staff');
  // Sauvegarde complète relue après le match : groupe retouché valide.
  const d = rejouer(partie);
  assert.ok(d.national.career.appearances.length > 0);
});

// Le Cap et l'Afrique du Sud : test du 22/08, un club plein de sélectionnables.
test('(b) double poste : mon joueur appelé quitte la feuille du club, libéré il redevient disponible', { timeout: 1800000 }, () => {
  const jeu = M.ouvrir({ seed: 4242, testVm: true });
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 52, start: 'premiers-clubs', feuille: 'manuel', nationalRole: 'dual', nation: 'RSA' }));
    assert.equal(model.international.role, 'dual');
    model = jusqua(jeu, model, rassemblement, 'rassemblement');
    const groupe = jeu.call('national_groupe').nationalGroupe, date = lire(jeu, 'S.national.career.date');
    const absent = id => lire(jeu, `!!CDWorldCareer.clubReleaseOn(S,${JSON.stringify(id)},S.national.career.callups.find(r=>r.nation==='RSA'&&r.from<=${JSON.stringify(date)}&&${JSON.stringify(date)}<=r.through).through)`);
    const mien = lire(jeu, 'S.club');
    const entrant = groupe.candidats.find(p => p.clubId === mien);
    assert.ok(entrant, 'un joueur de mon club est appelable');
    const sortant = groupe.convoques.find(p => !p.joue && p.clubId !== mien);
    assert.equal(absent(entrant.id), false);
    // Posé sur la feuille du club : appelé, il n'y reste que si le prochain match du club tombe hors du rassemblement.
    model = jeu.call('snapshot');
    const libre = model.selection.slots.find(p => p.eligibleIds.includes(entrant.id));
    if (libre && !model.selection.slots.some(p => p.playerId === entrant.id)) jeu.call('set_lineup', { slot: libre.slot, playerId: entrant.id });
    jeu.call('national_set_groupe', { sortant: sortant.id, entrant: entrant.id });
    assert.equal(absent(entrant.id), true, 'appelé : absent du club');
    const [surLaFeuille, manque] = lire(jeu, `(()=>{const f=CDWorldCareer.userFixture(S)?.date,id=${JSON.stringify(entrant.id)};return [S.lineup.includes(id),!!f&&!!CDWorldCareer.clubReleaseOn(S,id,f)]})()`);
    console.log('PROCHAIN_MATCH_MANQUE ' + manque);
    if (manque) assert.equal(surLaFeuille, false, 'jamais sur la feuille d’un match qu’il manque');
    jeu.call('national_set_groupe', { sortant: entrant.id, entrant: sortant.id });
    assert.equal(absent(entrant.id), false, 'libéré : de retour au club');
    assert.deepEqual([...camp(jeu, 'RSA').playerIds].sort(), groupe.convoques.map(p => p.id).sort(), 'groupe du staff retrouvé');
  } finally { jeu.fermer(); }
});
