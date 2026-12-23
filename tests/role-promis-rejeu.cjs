'use strict';
// Rôle promis au contrat (native/engine/role-contrat.cjs) : rejeu du journal, avec et sans la marque `rolesPromis`.
// Séparé de tests/role-promis.cjs (22/12/2026) : deux carrières jouées puis rejouées, trop long dans un seul fichier.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const jour = (jeu, m) => { m = jeu.regler(m); return m.meta.calendarCadence?.matchReady && m.next ? jeu.regler(M.jouerLeMatch(jeu, m)) : jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })); };
// Rejeu du journal (action-journal.cjs) : la marque `rolesPromis` de la ligne new_career décide seule. Le rôle est promis
// par la vraie négociation (commandes journalisées), puis le joueur reste hors du groupe.
const E = require('./helpers/effets-simules.cjs');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
function rejeu(marque) {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-role-rejeu-'));
  const partie = path.join(racine, 'partie'), coupe = path.join(racine, 'coupe');
  const options = { mandatoryPress: false, savePolicy: 'mois', ...(marque ? { rolesPromis: true } : {}) };
  const etat = j => j.bridge.vm.seed() + '|' + j.bridge.vm.run(`JSON.stringify({date:CDWorldCareer.calendarToday(S),marque:S.rolesPromis??null,
   joueurs:S.clubs[S.club].players.map(p=>[p.id,p.satisfaction?.score??null,p.rolePromis??null,p.roleContrat??null,p.condition,p.injury||0]),
   courriers:(S.clubMail?.mails||[]).filter(m=>m.type.startsWith('role_')).map(m=>[m.type,m.player])})`);
  let jeu = E.ouvrir(partie, options), fin;
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const hors = new Set(JSON.parse(jeu.bridge.vm.run('JSON.stringify([...S.lineup,...S.reserves])')));
    let id = null;
    for (const c of m.squad.filter(x => x.renewal?.available && !hors.has(x.id) && x.age >= 21 && !x.injury).sort((a, b) => a.rating - b.rating)) {
      const cle = 'renew:' + c.id;
      let r = jeu.brut('nego_ouvrir', { playerId: c.id, kind: 'renew' }); if (!r.ok) continue;
      if (!r.model.clubLife.negoDonnant.dossiers[cle].jetons.some(x => x.sujet === 'role' && x.valeur === 'titulaire')) { jeu.call('nego_rompre', { cle }); continue; }
      r = jeu.brut('nego_echange', { cle, donne: ['role'], demande: {} });
      if (!r.ok || r.model.clubLife.negoDonnant.dossiers[cle].accord.role !== 'titulaire') { jeu.brut('nego_rompre', { cle }); continue; }
      m = jeu.regler(jeu.call('nego_signer', { cle })); id = c.id; break;
    }
    assert.ok(id, 'une prolongation avec une place de titulaire promise');
    const P = `S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)})`;
    assert.equal(jeu.bridge.vm.run(`${P}.roleContrat.role+':'+(${P}.roleContrat.deduit===true)`), 'titulaire:false', 'rôle promis, pas déduit');
    // Quatre matchs sans lui : jugé au troisième, premier courrier après le quatrième (avec la marque).
    let joues = 0;
    for (let n = 0; n < 60 && joues < 4; n++) { const pret = !!(m.meta.calendarCadence?.matchReady && m.next); m = jour(jeu, m); if (pret) joues++; }
    for (let n = 0; n < 3; n++) m = jour(jeu, m);
    assert.equal(joues, 4);
    const suivi = JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${P}.rolePromis??null)`));
    const courriers = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((S.clubMail?.mails||[]).filter(m=>m.type.startsWith('role_')).map(m=>m.type))`));
    if (marque) { assert.equal(suivi?.palier, 1, JSON.stringify(suivi)); assert.deepEqual(courriers, ['role_avertissement']); }
    else { assert.equal(suivi, null); assert.deepEqual(courriers, []); assert.equal(jeu.bridge.vm.run('S.rolesPromis===undefined'), true); }
    fin = etat(jeu);
    E.couper(partie, coupe);
  } finally { jeu.bridge.close(); }
  try {
    const lignes = E.lignes(coupe).slice(1);
    assert.ok(lignes.length > 0, 'des lignes à rejouer');
    const creation = lignes.find(l => l.c === 'new_career');
    if (creation) assert.equal(creation.rolesPromis, marque ? true : undefined, 'marque de la ligne new_career');
    assert.equal(lignes.filter(l => l.c !== 'new_career').some(l => l.rolesPromis !== undefined), false, 'marque sur la seule ligne new_career');
    jeu = E.ouvrir(coupe, options.rolesPromis ? { ...options, rolesPromis: false } : { ...options, rolesPromis: true });
    try {
      const notice = jeu.call('snapshot').meta.autosave.notice;
      if (lignes.length) assert.deepEqual([notice?.replayed, notice?.alert], [lignes.length, false], notice?.text);
      // L'option du lancement ne compte pas : seule la carrière (sa marque) décide.
      assert.equal(etat(jeu), fin, 'carrière reprise identique');
    } finally { jeu.bridge.close(); }
    return lignes.length;
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
}
test('Journal : carrière marquée reprise à l’identique, sanction comprise', { timeout: 1800000 }, () => { rejeu(true); });
test('Journal : carrière sans la marque reprise à l’identique, sans sanction, même si le jeu est lancé avec', { timeout: 1800000 }, () => { rejeu(false); });
