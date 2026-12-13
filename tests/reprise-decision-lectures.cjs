'use strict';
// « La reprise » ouverte, le bouton principal doit rester « LA REPRISE » (chasse du 12/12/2026). L'écran de la
// Préparation lit la fiche d'un club : la réponse de cette lecture remplaçait le modèle sans `meta.decisionsDue`,
// le bouton redevenait « Continuer » et son clic finissait sur le refus du moteur (« Gabi attend le programme des
// matchs amicaux… ») dans une fenêtre d'erreur. Les lectures à part (fiche club, prêts, rencontre, statistiques)
// portent désormais la décision attendue comme le modèle ordinaire.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { createBridge } = require('../native/engine/worker.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const C = require('../native/engine/continuer.cjs');

const FACULTATIFS = Object.keys(C.STOPS).filter(k => !C.STOPS[k].mandatory);

test('décision de reprise attendue : les lectures à part la gardent dans le modèle', { timeout: 600000 }, t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-reprise-lectures-'));
  const b = createBridge({ dataDir: dir, seed: 27, now: 1794178800000, dailyCalendar: true });
  let id = 0;
  const brut = (command, payload = {}) => b.handle({ id: ++id, command, payload });
  const go = (command, payload = {}) => { const r = brut(command, payload); assert.equal(r.ok, true, command + ' : ' + r.error); return r.model; };
  t.after(() => { b.close(); fs.rmSync(dir, { recursive: true, force: true }); });
  let m = settleClubMeetings(go('new_career', { mode: 'world-champ', club: 0, start: 'premiers-clubs' }), go);
  for (let i = 0; i < 20 && !(m.meta.decisionsDue || []).length; i++) {
    m = settleClubMeetings(m, go);
    if ((m.meta.decisionsDue || []).length) break;
    const r = brut('advance_until_event', { fromDate: m.meta.calendarToday, stops: { messages: 'aucun', ignorer: FACULTATIFS } });
    assert.equal(r.ok, true, r.error);
    m = r.model;
  }
  assert.deepEqual(m.meta.decisionsDue, ['amicaux'], 'le programme des amicaux est attendu');
  const club = m.club.id;
  const lectures = {
    club_sheet: go('club_sheet', { club }),
    prets_sheet: go('prets_sheet'),
    match_sheet: go('match_sheet', { fixture: String(m.next?.id ?? 'inconnue') }),
    competition_stats: go('competition_stats', { league: String(m.meta.leagueId ?? m.club.leagueId ?? 'top14') })
  };
  for (const [commande, modele] of Object.entries(lectures)) {
    assert.deepEqual(modele.meta.decisionsDue, ['amicaux'], commande + ' : décision attendue gardée');
    assert.deepEqual(modele.meta.continuePlan, m.meta.continuePlan, commande + ' : prochain arrêt gardé');
  }
  // Le moteur refuse toujours d'avancer : la décision se prend dans « La reprise » (Continuer y mène).
  const refus = brut('advance_until_event', { fromDate: m.meta.calendarToday });
  assert.equal(refus.ok, false);
  assert.match(refus.error, /programme des matchs amicaux/);
});
