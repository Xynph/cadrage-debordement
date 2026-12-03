'use strict';
const assert = require('node:assert/strict');
const M = require('./helpers/carriere-monde.cjs');

const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, rapide: true });
const vm = source => jeu.bridge.vm.run(source);
const json = source => JSON.parse(vm(`JSON.stringify(${source})`));
const ecarts = (avant, apres) => avant.flatMap((id, i) => id === apres[i] ? [] : [i]);
const ordre = (a, b) => a - b;

function ouvrirClub(id, { semaine = false } = {}) {
  M.creer(jeu, id);
  if (semaine) jeu.regler(jeu.call('finish_round'));
  jeu.call('auto_lineup');
  assert.deepEqual(json('sheetErrors()'), [], 'feuille de départ valide');
  vm('var base = [...S.lineup, ...S.reserves]; var depart = base.slice();');
  return json('base');
}

function combler({ complet = true } = {}) {
  vm('var XV = depart.slice(0, 15), banc = depart.slice(15);');
  const etat = vm('JSON.stringify(S)'), graine = jeu.bridge.vm.seed();
  const f = 'nativePositionAptitudes.comblerFeuille(club(), XV, banc)';
  const resultat = json(f);
  assert.deepEqual(json(f), resultat, 'deux appels donnent le même résultat');
  assert.equal(vm('JSON.stringify(S)'), etat, 'carrière et effectif inchangés');
  assert.equal(jeu.bridge.vm.seed(), graine, 'aucun tirage');
  const avant = json('depart');
  assert.deepEqual(json('[...XV, ...banc]'), avant, 'arguments inchangés');
  assert.equal(resultat.lineup.length, 15);
  assert.equal(resultat.bench.length, 8);
  const apres = [...resultat.lineup, ...resultat.bench];
  assert.deepEqual(resultat.vides, apres.flatMap((id, i) => id === null ? [i] : []));
  assert.deepEqual(resultat.changes.map(c => c.slot).sort(ordre), ecarts(avant, apres));
  for (const c of resultat.changes) {
    assert.equal(c.playerId, apres[c.slot]);
    const origine = c.playerId === null ? -1 : avant.indexOf(c.playerId);
    assert.equal(c.from, origine < 0 ? null : origine);
  }
  const controles = json(`(() => {
    const r = ${JSON.stringify(resultat)};
    const prev = [S.lineup, S.reserves];
    S.lineup = r.lineup; S.reserves = r.bench;
    try {
      return {
        erreurs: sheetErrors(),
        quota: CDWorldJapanQuota.nominations(S, club(), r.lineup, r.bench, { partial: ${!complet} }),
        retenus: [...r.lineup, ...r.bench].filter(id => id).every(id => {
          const p = club().players.find(p => p.id === id);
          const match = CDWorldCareer.fixtures(S).find(f => f.homeId === S.club || f.awayId === S.club);
          return p && !p.injury && !p.suspension && !(match && CDWorldCareer.clubReleaseOn(S, id, match.date));
        })
      };
    } finally { [S.lineup, S.reserves] = prev; }
  })()`);
  assert.ok(controles.quota, 'inscriptions et quotas League One valides');
  assert.ok(controles.retenus, 'seuls les joueurs disponibles du club sont retenus');
  assert.equal(new Set(apres.filter(Boolean)).size, apres.filter(Boolean).length);
  if (complet) {
    assert.deepEqual(controles.erreurs, []);
    assert.deepEqual(resultat.vides, []);
  }
  return { ...resultat, apres };
}

function blesse(...slots) {
  vm(`for (const k of ${JSON.stringify(slots)}) player(base[k]).injury = 2;`);
}

try {
  assert.equal(vm('typeof nativePositionAptitudes.comblerFeuille'), 'function', 'comblerFeuille exportée');

  const base = ouvrirClub(102);
  vm('for (const p of club().players) p.condition = 85;');
  const candidatsBanc = json(`(() => {
    const j = staffSheetJudges(club());
    const joueurs = S.reserves.map(player).filter(p => slotEligible(p, 10));
    joueurs.sort((a, b) => staffSlotNote(j, b, 10) - staffSlotNote(j, a, 10)
      || (a.id < b.id ? -1 : 1));
    return joueurs.map(p => p.id);
  })()`);
  const meilleurBanc = candidatsBanc[0];
  blesse(10);
  let r = combler();
  const maillotBanc = base.indexOf(meilleurBanc);
  assert.equal(r.apres[10], meilleurBanc, 'meilleur remplaçant apte promu à forme égale');
  assert.ok(!base.includes(r.apres[maillotBanc]), 'le banc est complété par un hors-23');
  assert.deepEqual(ecarts(base, r.apres), [10, maillotBanc]);
  assert.equal(r.message, '');

  const joueurFrais = candidatsBanc.filter(id => base.indexOf(id) >= 18).at(-1);
  assert.ok(joueurFrais && joueurFrais !== meilleurBanc);
  vm(`for (const id of S.reserves) player(id).condition = 69;
    player(${JSON.stringify(joueurFrais)}).condition = 70;`);
  assert.ok(vm(`(() => {
    const j = staffSheetJudges(club());
    return staffSlotNote(j, player(${JSON.stringify(meilleurBanc)}), 10)
      > staffSlotNote(j, player(${JSON.stringify(joueurFrais)}), 10);
  })()`), 'le joueur sous le seuil reste mieux noté');
  r = combler();
  assert.equal(r.apres[10], joueurFrais, 'remplaçant à 70 % préféré au mieux noté sous ce seuil');
  assert.deepEqual(ecarts(base, r.apres), [10, base.indexOf(joueurFrais)]);
  vm('for (const id of S.reserves) player(id).condition = 85;');

  vm('player(base[10]).injury = 0;');
  blesse(22);
  r = combler();
  assert.deepEqual(ecarts(base, r.apres), [22]);
  assert.ok(!base.includes(r.apres[22]));
  assert.equal(r.message, '');

  blesse(10);
  vm('player(base[11]).suspension = 1;');
  r = combler();
  const promus = [10, 11].map(k => base.indexOf(r.apres[k]));
  assert.ok(promus.every(k => k >= 15 && k !== 22), 'les deux titulaires sont remplacés depuis le banc');
  assert.deepEqual(ecarts(base, r.apres), [10, 11, 22, ...promus].sort(ordre));
  assert.ok([22, ...promus].every(k => !base.includes(r.apres[k])));
  assert.equal(r.message, '');

  vm('for (const k of [10, 11, 22]) { player(base[k]).injury = 0; player(base[k]).suspension = 0; } depart.fill(null);');
  assert.equal(combler().changes.length, 23, 'feuille de saison entièrement remplie');

  const front = ouvrirClub(100);
  const cas = json(`(() => {
    const postes = [0, 1, 2, 15, 16, 17];
    const apte = (p, k) => k < 15 ? slotEligible(p, k) : benchEligible(p, k - 15);
    const libres = club().players.filter(p => !base.includes(p.id) && !p.injury && !p.suspension);
    for (const cible of postes.slice(3)) {
      for (const donneur of postes.filter(k => k !== cible)) {
        if (!apte(player(base[donneur]), cible)) continue;
        const entrant = libres.find(p => !apte(p, cible) && apte(p, donneur));
        if (entrant) return { cible, donneur, entrant: entrant.id, directs: libres.filter(p => apte(p, cible)).map(p => p.id) };
      }
    }
    return null;
  })()`);
  assert.ok(cas, 'cas réel de première ligne ouvrant un seul déplacement');
  blesse(cas.cible);
  vm(`for (const id of ${JSON.stringify(cas.directs)}) player(id).injury = 2;`);
  r = combler();
  assert.equal(ecarts(front, r.apres).length, 2, 'un seul joueur valide déplacé');
  assert.ok(front.includes(r.apres[cas.cible]));
  assert.match(r.message, /première ligne/i);

  vm(`for (const p of club().players) {
    if (!base.includes(p.id)) p.injury = 2;
  }`);
  r = combler({ complet: false });
  assert.deepEqual(r.vides, [cas.cible], 'place vide sans spécialiste de première ligne mobilisable');
  assert.deepEqual(ecarts(front, r.apres), [cas.cible]);
  assert.equal(r.message, '');

  vm(`{
    const f = S.worldMode.fixtures.find(f => f.competitionId === 'nationale' && f.phase === 'league'
      && (f.homeId === S.club || f.awayId === S.club));
    S.round = f.week;
    for (const p of club().players) p.injury = !base.includes(p.id) || p.id === base[0] ? 2 : 0;
  }`);
  r = combler({ complet: false });
  assert.equal(r.vides.length, 1, 'feuille de Nationale complétée à 22');
  assert.ok(vm(`CDNationaleReducedBench.vacancy({ ...S,
    lineup: ${JSON.stringify(r.lineup)}, reserves: ${JSON.stringify(r.bench)}
  }) === ${r.vides[0] + 1}`), 'vacance autorisée par le règlement');
  assert.deepEqual(ecarts(front, r.apres), [0, r.vides[0]], 'un seul pilier monte du banc');

  const japon = ouvrirClub(68);
  vm(`{
    const categories = CDWorldCareer.edition(S).registry.japanCategories;
    let autre = 0;
    for (const p of club().players) {
      const k = base.indexOf(p.id);
      const category = k >= 0 ? (k < 8 || k >= 17 ? 'A-1' : 'A-2') : (autre++ === 0 ? 'A-1' : 'C');
      categories[p.id] = {category, basis: 'official-2026-27'};
      if (k < 0) p.condition = category === 'A-1' ? 70 : 100;
    }
  }`);
  assert.ok(vm('CDWorldJapanQuota.nominations(S, club(), S.lineup, S.reserves)'));
  blesse(22);
  r = combler();
  assert.deepEqual(ecarts(japon, r.apres), [22], 'quota japonais tenu en ne touchant que le banc blessé');
  assert.equal(vm(`CDWorldJapanQuota.classified(S, player(${JSON.stringify(r.apres[22])})).category`), 'A-1');

  vm(`{
    const inscrits = CDWorldJapanQuota.registrationIds(S, club());
    const exclu = club().players.find(p => !inscrits.has(p.id));
    if (exclu) { player(base[22]).injury = 0; depart[22] = exclu.id; }
  }`);
  assert.notEqual(vm('depart[22]'), japon[22], 'joueur réel non inscrit injecté');
  assert.deepEqual(ecarts(json('depart'), combler().apres), [22], 'joueur non inscrit écarté');

  const france = ouvrirClub(0, { semaine: true });
  const qualifie = vm(`(() => {
    const q = club().players.find(p => !base.includes(p.id) && !p.injury && benchEligible(p, 7));
    for (const p of club().players) {
      CDJiff.setStatus(S, p.id, p === q || p.id === base[22] ? [1, 0, 5] : [0, 0, 0]);
      p.condition = 85;
    }
    return q.id;
  })()`);
  blesse(22);
  r = combler();
  assert.deepEqual(ecarts(france, r.apres), [22]);
  assert.equal(r.apres[22], qualifie, 'le seul JIFF disponible préserve le nombre de qualifiés');
  vm(`player(${JSON.stringify(qualifie)}).injury = 2;`);
  r = combler();
  assert.deepEqual(ecarts(france, r.apres), [22], 'absence de JIFF disponible : feuille complète et légale');
  assert.notEqual(r.apres[22], qualifie);

  console.log('Combler la feuille : disponibilité, banc, première ligne, quotas et pureté vérifiés');
} finally {
  jeu.fermer();
}
