'use strict';
// Libres de valeur au début de la première saison (marque `libresDebut`, affaires-transferts.json libre.deValeur.debut) :
// les clubs gérés en prennent une partie dès la création, puis le reste au fil des quatorze premiers jours ; les deux
// meilleurs restent à notre portée. Chacun a aussi ses préférences (libre.deValeur.preferences) : rôle, et au début club. Sans la marque (carrières d'avant), personne ne bouge avant la semaine 13.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const RELEVE = `JSON.stringify((() => {
  const vivier = aiRosterValeurVivier(), garde = aiRosterLibresGardes(vivier);
  return { jour: S.preseason?.today ?? CDWorldCareer.calendarToday(S),
    ids: aiRosterValeurCibles(vivier, garde, aiRosterValeurReglages()).map(p => p.id),
    gardes: vivier.filter(p => garde.has(p.id)).length, debut: S.libresDebut?.passage ?? null,
    // Réponses des très bons libres encore là : au rôle que notre hiérarchie leur donne, et avec un rôle d'appoint.
    reponses: vivier.filter(p => p.rating >= 75).map(p => ({ id: p.id, mot: vedetteRefus(p) ? 'ambition' : aiRosterLibreRefus(p)?.code ?? 'oui',
      appoint: aiRosterLibreRefus(p, 'appoint')?.code ?? 'oui' })) };
})())`;

function jouer(libresDebut) {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-libres-debut-'));
  const options = { seed: 2812, testVm: true, journal: true, deferredCommits: true, savePolicy: 'mois', dataDir, libresDebut };
  let jeu = ouvrir(options);
  try {
    creer(jeu, 29); // Valence Romans : les meilleurs libres accepteraient d'y venir
    const releve = () => JSON.parse(jeu.bridge.vm.run(RELEVE));
    const releves = [releve()];
    // Un refus « attend mieux » ferme la négociation et la ligne du marché, sans rien changer.
    const attend = releves[0].reponses.find(r => r.mot === 'offre');
    if (attend) {
      const refus = jeu.brut('nego_ouvrir', { playerId: attend.id, kind: 'recruit' });
      assert.deepEqual([refus.ok, refus.error], [false, 'Il attend une meilleure offre.']);
      const ligne = jeu.call('snapshot').market.find(p => p.id === attend.id);
      assert.deepEqual([ligne.available, ligne.reason], [false, 'Il attend une meilleure offre.']);
      // Le renfort de dépannage ne le fait pas venir non plus.
      assert.equal(jeu.bridge.vm.run(`(() => { const p = S.economy.freeAgents.find(x => x.id === ${JSON.stringify(attend.id)}); if (!p) return false;
        const autres = new Set(S.economy.freeAgents.filter(x => x !== p).map(x => x.id));
        return Array.from({ length: 15 }, (_, slot) => budgetJoker(slot, autres)).some(Boolean); })()`), false, 'pas de dépannage');
    }
    for (let jour = 1; jour <= 15; jour++) {
      jeu.regler(jeu.call('advance_day', { fromDate: releve().jour }));
      releves.push(releve());
    }
    // Copie prise avant toute fermeture (coupure de courant) : la carrière se retrouve en rejouant son journal.
    const copie = dataDir + '-coupure';
    fs.cpSync(dataDir, copie, { recursive: true, filter: f => !/lock|verrou/i.test(path.basename(f)) });
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir: copie });
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.ok(notice?.replayed > 0 && notice.replayed === notice.total, 'journal rejoué : ' + JSON.stringify(notice));
    assert.deepEqual(releve(), releves.at(-1), 'carrière rejouée : mêmes signatures');
    return releves;
  } finally {
    jeu.fermer();
    for (const d of [dataDir, dataDir + '-coupure']) fs.rmSync(d, { recursive: true, force: true });
  }
}

const avec = jouer(true), sans = jouer(false);
const total = sans[0].ids.length;
assert.ok(total >= 6, 'des libres de valeur à la création : ' + total);
for (const r of sans) assert.deepEqual([r.ids.length, r.debut], [total, null], 'sans la marque : personne ne signe au ' + r.jour);
assert.ok(avec[0].ids.length < total, 'une partie est prise dès la création');
assert.ok(avec[0].ids.length >= total / 2, 'le plus gros reste à prendre le premier jour');
assert.ok(avec[7].ids.length < avec[0].ids.length && avec[7].ids.length > 0, 'encore à prendre après une semaine');
assert.deepEqual([avec[14].ids.length, avec[14].debut], [0, null], 'tous pris au bout de quatorze jours');
for (const r of avec) assert.equal(r.gardes, 2, 'les deux meilleurs restent à notre portée');
// La rapidité ne suffit plus : au premier matin, certains attendent mieux, d'autres viennent ; aucun ne prend un rôle d'appoint.
const premier = avec[0].reponses;
assert.ok(premier.some(r => r.mot === 'offre'), 'des libres attendent une meilleure offre');
assert.ok(premier.filter(r => r.mot === 'oui').length >= 2, 'une chance raisonnable reste à prendre');
assert.ok(premier.every(r => r.mot === 'ambition' || r.appoint === 'temps'), 'un très bon libre ne vient pas pour faire l’appoint');
assert.ok(avec[14].reponses.every(r => r.mot !== 'offre'), 'après le début de saison, plus personne n’attend');
assert.ok(sans[0].reponses.every(r => r.mot === 'oui' || r.mot === 'ambition') && sans[0].reponses.every(r => r.appoint === 'oui'), 'sans la marque : aucune préférence');
console.log('Libres de valeur au début de la première saison : OK (' + avec.filter((_, i) => i % 7 === 0).map(r => r.ids.length).join(' → ') + ' sur ' + total + ')');

// Dans un grand club, la place de titulaire qu'il exige se donne en négociation, même si notre hiérarchie le met plus bas.
const grand = ouvrir({ seed: 2812, testVm: true, libresDebut: true });
try {
  creer(grand, 0); // Toulouse
  const cible = JSON.parse(grand.bridge.vm.run(`JSON.stringify(aiRosterValeurVivier()
    .filter(p => S.market.some(m => m.id === p.id) && !vedetteRefus(p) && aiRosterLibreRole(p) === 'titulaire' && aiRosterLibreRefus(p)?.code === 'temps')
    .map(p => p.id))`));
  assert.ok(cible.length, 'un très bon libre qui exige une place que notre hiérarchie ne lui donne pas');
  const dossier = grand.call('nego_ouvrir', { playerId: cible[0], kind: 'recruit' }).clubLife.negoDonnant.dossiers['recruit:' + cible[0]];
  assert.equal(dossier.accord.role, 'titulaire', 'la place exigée est dans l’accord dès l’ouverture');
  grand.call('nego_signer', { cle: 'recruit:' + cible[0] });
  assert.ok(grand.bridge.vm.run(`S.clubs[S.club].players.some(p => p.id === ${JSON.stringify(cible[0])})`), 'signé');
  console.log('Place de titulaire exigée, donnée en négociation : OK');
} finally {
  grand.fermer();
}
