'use strict';
// Calendrier de presse façon FM (décision de Léo, 18/11/2026) : plus de conférence chaque lundi. Une rentrée la semaine
// du 1er match ; depuis le 30/11/2026, la conférence est obligatoire et convoquée de temps en temps : pas d'après-match
// juste après la rentrée, jamais de conférence tenue par Gabi.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const Monde = require('./helpers/carriere-monde.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

test('Champ Rugby : une seule conférence avant le 1er match, pas d’après-match juste derrière', { timeout: 400000 }, () => {
  const jeu = Monde.ouvrir();
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' });
    const conferences = [];
    // 1er match officiel : les amicaux (jouables, 11/12/2026) précèdent la rentrée et sont ici laissés à Gabi par « Jour
    // suivant » ; ils ne convoquent aucune conférence.
    const jourOfficiel = m => !!(m.meta.calendarCadence?.matchReady && m.next && m.next.competitionId !== 'amical');
    const amicaux = new Set();
    // Avance jusqu'au jour du 1er match officiel en notant chaque conférence ouverte.
    for (let j = 0; j < 160 && !jourOfficiel(model); j++) {
      const c = model.clubLife?.press?.conference;
      if (c?.available) conferences.push({ date: model.meta.calendarToday, moment: c.moment?.label || '', n: c.questions.length });
      model = settleClubMeetings(model, jeu.call);
      for (const decision of model?.clubLife?.reprise?.due || []) model = jeu.call('reprise_decide', { decision, option: 'staff' });
      if (jourOfficiel(model)) break;
      if (model.meta.calendarCadence?.matchReady && model.next?.competitionId === 'amical') amicaux.add(model.meta.calendarToday);
      model = jeu.call('advance_day', { fromDate: model.meta.calendarToday });
    }
    assert.ok(jourOfficiel(model), 'jour du 1er match officiel atteint');
    assert.ok(amicaux.size > 0, 'des amicaux traversés avant le 1er match officiel');
    assert.equal(conferences.length, 1, 'une seule conférence avant le 1er match : ' + JSON.stringify(conferences));
    assert.match(conferences[0].moment, /Arrivée au club|Conférence de rentrée/);
    const premierMatch = Date.parse(model.meta.calendarToday);
    assert.ok(premierMatch - Date.parse(conferences[0].date) <= 7 * 86400000, 'la rentrée tombe la semaine du 1er match');
    const kinds = (model.clubLife.press.invitations || []).map(i => i.kind);
    assert.ok(!kinds.includes('weekly'), 'plus de conférence de la semaine : ' + kinds);

    // Match délégué jusqu'à la validation du résultat : l'après-match est ouvert tout de suite.
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    model = skipMatchTalk(jeu.call('delegate'), jeu.call);
    if (model.live) model = skipMatchTalk(jeu.call('finish_round'), jeu.call);
    // Conférence obligatoire de temps en temps (décision de Léo, 30/11/2026 ; adaptation : accord de Léo via le
    // directeur, 30/11/2026) : la rentrée vient d'être tenue cette semaine, pas d'après-match convoqué derrière, et rien
    // n'est tenu par Gabi : la journée avance sans conférence.
    const press = model.clubLife.press, apres = press.conference;
    assert.equal(press.context.slot, 'apres', 'créneau après-match');
    assert.equal(apres.available, false, 'pas d’après-match la semaine de la rentrée');
    assert.equal(apres.required, false);
    const r = jeu.brut('advance_day', { fromDate: model.meta.calendarToday });
    assert.ok(r.ok, 'avance permise : ' + r.error);
    assert.notEqual(r.model.clubLife.press.lastOutcome?.delegated, true, 'rien tenu par Gabi');
  } finally { jeu.fermer(); }
});
