'use strict';

const assert = require('node:assert/strict');
const path = require('node:path');
const {test, after} = require('node:test');

const {context} = require(path.join(__dirname, 'monde-harness.cjs'));

// Carrière Monde neuve (lot du renvoi) : la vraie rencontre du club porte la version du renvoi depuis sa mise au calendrier.
const h = context(82389, {club: 40}).toMatch(), base = h.checkpoint();
after(() => h.close());

test('Le contrôle d’un direct seul accepte une rencontre décrite à part (CDWorldValidation.live, comme avant le lot)', () => {
  h.restore(base);
  const etat = h.run(`(() => {
    const pair = nextMatch();
    const l = createRugbyMatch(pair, null, false);
    const version = l.renvoiScoreVersion;
    // Rencontre décrite à part (sans version) : le contrôle du direct seul ne connaît pas le calendrier de la sauvegarde.
    const f = {id: 'vm:urc:league', competitionId: 'urc', phase: 'league', season: 1, week: S.round, homeId: pair[0], awayId: pair[1]};
    l.worldContext = f;
    let erreur = null;
    try { CDWorldValidation.live(l, f, 5); } catch (e) { erreur = String(e.message || e); }
    return {version, erreur};
  })()`);
  assert.equal(etat.version, 1, 'le direct d’une rencontre du lot garde le nouveau renvoi');
  assert.equal(etat.erreur, null);
});

test('La sauvegarde refuse toujours un direct au nouveau renvoi sur une rencontre d’avant le lot', () => {
  h.restore(base);
  const sain = h.run(`(() => {
    S.live = createRugbyMatch(nextMatch(), null, false);
    try { validateCareer(S); return null; } catch (e) { return String(e.message || e); }
  })()`);
  assert.equal(sain, null, 'direct du lot sur sa rencontre du lot : partie normale acceptée');
  const ancien = h.run(`(() => {
    // Rencontre mise au calendrier avant le lot : ni le calendrier ni le contexte du direct ne portent la version.
    const f = S.worldMode.fixtures.find(x => x.id === S.live.worldContext.id);
    delete f.renvoiScoreVersion;
    delete S.live.worldContext.renvoiScoreVersion;
    try { validateCareer(S); return null; } catch (e) { return String(e.message || e); }
  })()`);
  assert.match(String(ancien), /version du renvoi hors de sa rencontre/);
});
