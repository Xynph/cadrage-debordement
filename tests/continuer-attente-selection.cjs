'use strict';
// « Continuer » et l'attente de la réouverture (sélectionneur en intersaison) : le signal de continuer.cjs appelle la
// seule règle du moteur (regleAttenteReouverture, international-native.cjs) au lieu d'en recopier l'expression.
// Équivalence prouvée contre l'ancienne expression (texte d'avant, recopié ici) : table de cas limites dans un
// contexte factice, puis sur une vraie carrière Monde en attente puis rouverte (signal, plan proposé, avance).
const assert = require('node:assert/strict');
const vmNode = require('node:vm');
const { test } = require('node:test');
const C = require('../native/engine/continuer.cjs');
const { regleAttenteReouverture } = require('../native/engine/international-native.cjs');
const { ouvrir } = require('./helpers/carriere-monde.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
const competitions = require('../native/engine/international-competitions.cjs');
const convocations = require('../native/engine/international-callups.cjs');
const { createInternationalCareer } = require('../native/engine/international-career.cjs');
const { createManagerRole } = require('../native/engine/international-manager.cjs');

// 14/12/2026 : « Nouvelle saison » s'ouvre au jour de la reprise du club (CDReprise.jourOuverture), à défaut l'ouverture du
// calendrier : l'expression de référence suit la même ouverture ; la règle commune doit en rester l'équivalent exact.
const NOUVELLE = /waiting=!!off&&\(\(date, finie, ouverture\) => [^\n]*?\)\(off,\(\)=>s\.phase==='ended',\(\)=>\(typeof CDReprise!=='undefined'\?CDReprise\.jourOuverture\(s\):null\)\?\?CDWorldCareer\.nextOpening\(s\)\);/;
const ANCIENNE_EXPRESSION = "waiting=!!off&&off<((typeof CDReprise!=='undefined'?CDReprise.jourOuverture(s):null)??CDWorldCareer.nextOpening(s));";
const ANCIEN_SIGNAL = C.SIGNAL_SOURCE.replace(NOUVELLE, ANCIENNE_EXPRESSION);
// Ancienne attenteReouverture (moteur, avant la règle commune).
const ancienneAttente = (date, finie, ouverture) => date !== null && !!finie && date < ouverture;

test('la règle est bien appelée par le signal, et l’ancienne expression en est retirée', () => {
  assert.notEqual(ANCIEN_SIGNAL, C.SIGNAL_SOURCE, 'le signal contient l’appel de la règle commune');
  assert.ok(C.SIGNAL_SOURCE.includes(String(regleAttenteReouverture)));
  assert.ok(!C.SIGNAL_SOURCE.includes('off<CDWorldCareer.nextOpening'));
});

test('table de cas limites : ancienne expression et règle commune donnent le même signal', () => {
  const OUVERTURE = '2027-08-16';
  const dates = ['2027-07-10', '2027-08-15', OUVERTURE, '2027-09-01', '', null, undefined, 0, '2027-8-1'];
  let cas = 0;
  for (const date of dates) for (const phase of ['ended', 'league']) for (const monde of [true, false])
    for (const national of ['carriere', 'sans-date', 'sans-carriere', 'absent']) {
      const signal = source => {
        const nat = national === 'absent' ? {} : { national: { role: { club: false, nation: 'JPN' },
          ...(national === 'carriere' ? { career: { date } } : national === 'sans-date' ? { career: {} } : {}) } };
        const S = { phase, club: 0, clubs: [{ players: [], name: 'Club' }], worldMode: { day: 0, fixtures: [] }, round: 0, season: 1, ...nat };
        const ctx = vmNode.createContext({ S,
          nativeDailyStatus: () => ({ day: 0, matchReady: false, canAdvance: S.phase !== 'ended' }),
          nativeSystems: { domain: () => ({ requiresConference: () => false, stops: () => [], shortage: () => null }) },
          CDWorldCareer: { active: () => monde, calendarToday: () => '2027-07-05', nextOpening: () => OUVERTURE,
            leagueId: () => 'ligue', rows: () => [] } });
        return JSON.parse(JSON.stringify(vmNode.runInContext(source, ctx)));
      };
      const avant = signal(ANCIEN_SIGNAL), apres = signal(C.SIGNAL_SOURCE);
      assert.deepEqual(apres, avant, JSON.stringify({ date, phase, monde, national }));
      cas++;
    }
  assert.equal(cas, 9 * 2 * 2 * 4);
  // Moteur (saison suivante grisée, récap) : même valeur que l'ancienne attenteReouverture, et lectures paresseuses.
  for (const date of dates) for (const finie of [true, false]) for (const ouverture of [OUVERTURE, '2027-07-01']) {
    let lues = 0;
    const regle = regleAttenteReouverture(date, () => { lues++; return finie; }, () => { lues++; return ouverture; });
    assert.equal(regle, ancienneAttente(date, finie, ouverture), JSON.stringify({ date, finie, ouverture }));
    if (date === null) assert.equal(lues, 0, 'date nulle : rien d’autre n’est lu');
    else if (!finie) assert.equal(lues, 1, 'saison en cours : l’ouverture n’est pas lue');
  }
});

// Sélectionneur dont le club a fini sa saison : sélection à 3 jours du jour de reprise du club (ouverture de « Nouvelle saison »).
function carriere() {
  const jeu = ouvrir({ testVm: true, internationalCareer: false, mandatoryPress: false });
  const vm = jeu.bridge.vm;
  jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
  terminerCalendrier(vm);
  const national = createInternationalCareer(competitions, convocations);
  vm.run(`S.national=${JSON.stringify({ career: national.initial('2027-07-06', 4242), role: createManagerRole({ date: '2027-07-06' }, []), mail: [] })}`);
  vm.run('S.national.career.date=new Date(Date.parse(CDReprise.jourOuverture(S))-3*86400000).toISOString().slice(0,10)');
  return jeu;
}

// Ce que « Continuer » propose et fait, sous la source de signal donnée.
function parcours(source) {
  const propre = C.SIGNAL_SOURCE;
  C.SIGNAL_SOURCE = source;
  const jeu = carriere(), vm = jeu.bridge.vm;
  try {
    const lire = () => ({ signalAncien: JSON.parse(vm.run('JSON.stringify(' + ANCIEN_SIGNAL + ')')),
      signalNouveau: JSON.parse(vm.run('JSON.stringify(' + propre + ')')), attente: vm.run('nativeSaisonEnAttente()') });
    const ouverture = vm.run('CDReprise.jourOuverture(S)');
    const avant = jeu.call('snapshot'), lu = lire();
    // Appuis successifs sur « Continuer » jusqu'à l'ouverture (arrêts intermédiaires possibles : courrier, etc.).
    const appuis = [];
    let model = avant;
    for (let i = 0; i < 6 && lire().attente; i++) {
      const r = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
      appuis.push({ ok: r.ok, error: r.error ?? null, today: r.model?.meta?.calendarToday ?? null, avance: r.model?.meta?.advanceUntilEvent ?? null,
        plan: r.model?.meta?.continuePlan ?? null, saison: r.model?.meta?.canAdvanceSeason ?? null, signal: lire().signalNouveau });
      if (!r.ok) break;
      model = r.model;
    }
    const rouvert = lire(), suite = jeu.brut('advance_until_event', { fromDate: model.meta.calendarToday });
    return { ouverture, lu, rouvert, appuis,
      avant: { plan: avant.meta.continuePlan, today: avant.meta.calendarToday, cadence: avant.meta.calendarCadence, saison: avant.meta.canAdvanceSeason },
      apres: { today: model.meta.calendarToday, saison: model.meta.canAdvanceSeason },
      suite: { ok: suite.ok, error: suite.error ?? null, avance: suite.model?.meta?.advanceUntilEvent ?? null } };
  } finally { C.SIGNAL_SOURCE = propre; jeu.fermer(); }
}

test('Monde : sélectionneur en attente puis rouvert, « Continuer » propose et fait la même chose qu’avant', () => {
  // Le pont lit bien C.SIGNAL_SOURCE à chaque appel : une source cassée fait disparaître le plan proposé.
  const propre = C.SIGNAL_SOURCE;
  const jeu = carriere();
  try {
    assert.ok('continuePlan' in jeu.call('snapshot').meta, 'plan calculé avec la vraie source (null : aucun arrêt prévisible)');
    C.SIGNAL_SOURCE = '(function(){throw Error("source témoin")})()';
    assert.ok(!('continuePlan' in jeu.call('snapshot').meta), 'le pont relit la source exportée');
  } finally { C.SIGNAL_SOURCE = propre; jeu.fermer(); }

  const nouveau = parcours(C.SIGNAL_SOURCE), ancien = parcours(ANCIEN_SIGNAL);
  // En attente : le jour suivant est permis, la saison suivante grisée ; la règle du moteur dit la même chose.
  assert.equal(nouveau.lu.attente, true);
  assert.deepEqual([nouveau.lu.signalNouveau.canAdvance, nouveau.lu.signalNouveau.ended], [true, false]);
  assert.deepEqual(nouveau.lu.signalNouveau, nouveau.lu.signalAncien, 'en attente : même signal');
  assert.equal(nouveau.avant.saison, false);
  // Rouvert : l'avance s'arrête au jour de reprise du club, la saison suivante redevient possible.
  assert.equal(nouveau.apres.today, nouveau.ouverture);
  assert.ok(nouveau.appuis.length >= 1 && nouveau.appuis.every(a => a.ok && a.avance.days >= 1), JSON.stringify(nouveau.appuis.map(a => a.avance)));
  assert.equal(nouveau.appuis.reduce((n, a) => n + a.avance.days, 0), 3, 'trois jours d’attente avancés');
  assert.equal(nouveau.rouvert.attente, false);
  assert.deepEqual([nouveau.rouvert.signalNouveau.canAdvance, nouveau.rouvert.signalNouveau.ended], [false, true]);
  assert.deepEqual(nouveau.rouvert.signalNouveau, nouveau.rouvert.signalAncien, 'rouvert : même signal');
  assert.equal(nouveau.apres.saison, true);
  // Même proposition, même avance, même refus après l'ouverture, sous l'ancienne et la nouvelle source.
  assert.deepEqual(nouveau, ancien);
});
