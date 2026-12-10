'use strict';
// Adversaires amicaux choisis par le manager (08/12/2026), carrière Monde world-champ : quatre propositions par date,
// un clic choisit (et arrête le programme), « Gabi choisit » rend les adversaires habituels, recette et intensité suivent
// le choix, estimations arrondies ; journal repris à l'identique avec et sans choix ; sans choix, rien ne change.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { test, after } = require('node:test');
const A = require('./helpers/amicaux.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { settleClubMeetings } = require('./helpers/club-meetings.cjs');
const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');

let racine;
after(() => { if (racine) fs.rmSync(racine, { recursive: true, force: true }); });
const dossier = nom => { racine ??= fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-amicaux-choix-')); return path.join(racine, nom); };
const bloc = jeu => A.lire(jeu, 'S.reprise.amicaux??null');
const vue = model => model.clubLife.reprise.amicaux;
const adversaires = b => b.matchs.map(m => [m.adv, m.dom]);

function ouvrirPartie(nom, club) {
  const partie = dossier(nom), jeu = A.ouvrir(partie);
  const model = settleClubMeetings(jeu.call('new_career', { mode: 'world-champ', club, start: 'premiers-clubs', detailedLeagues: [] }), jeu.call);
  return { partie, jeu, model };
}
// Journal coupé puis rejoué : mêmes lignes toutes marquées, carrière identique.
function rejouer(jeu, partie, nom) {
  const attendu = A.empreinte(jeu), cible = dossier(nom + '-coupure'), lignes = A.lignes(partie).slice(1);
  A.couper(partie, cible);
  const reprise = A.ouvrir(cible);
  try {
    const notice = reprise.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [lignes.length, lignes.length, false], notice.text);
    assert.deepEqual(A.empreinte(reprise), attendu, 'carrière reprise identique (' + nom + ')');
  } finally { reprise.bridge.close(); }
  return lignes;
}

test('Choisir ses adversaires amicaux : propositions, choix, Gabi, effets et journal', { timeout: 1800000 }, () => {
  let { partie, jeu, model } = ouvrirPartie('choix', 9);
  let habituels;
  try {
    const avant = vue(model);
    assert.ok(avant, 'propositions montrées avant même le programme');
    assert.equal(avant.programme, 'equilibre');
    assert.deepEqual(avant.matches.map(m => m.date), ['2026-08-01', '2026-08-15', '2026-08-29']);
    for (const m of avant.matches) {
      assert.equal(m.proposals.length, 4, 'quatre propositions le ' + m.date);
      assert.deepEqual([m.proposals[0].adv, m.proposals[0].dom], [m.adv, m.dom], 'l’adversaire habituel est retenu d’office');
      for (const p of m.proposals) {
        assert.ok(p.adv !== 9 && p.name && p.league && p.stadium && p.receipts % 1000 === 0 && p.level >= -2 && p.level <= 2 && p.fatigue >= 0 && p.fatigue <= 2, JSON.stringify(p));
        assert.equal(p.trip === null, p.dom, 'trajet seulement à l’extérieur');
      }
    }
    const tous = avant.matches.flatMap(m => m.proposals.map(p => p.adv));
    assert.equal(new Set(tous).size, tous.length, 'jamais le même club sur deux dates');
    assert.equal(bloc(jeu), null, 'lire ne fige rien');
    habituels = avant.matches.map(m => [m.adv, m.dom]);

    // Un clic choisit : programme arrêté, adversaire figé, au calendrier.
    const [m1, m2] = avant.matches, choix = m2.proposals[3];
    model = jeu.regler(jeu.call('reprise_amical', { date: m2.date, adv: choix.adv }));
    let b = bloc(jeu);
    assert.equal(A.lire(jeu, 'S.reprise.program.id'), 'equilibre');
    assert.deepEqual(adversaires(b), [habituels[0], [choix.adv, choix.dom], habituels[2]]);
    assert.deepEqual(b.matchs[1].choisi.def, habituels[1]);
    assert.ok(b.matchs[1].choisi.ecart % 1000 === 0 && b.matchs[1].choisi.charge >= .8 && b.matchs[1].choisi.charge <= 1.25);
    assert.equal(model.amicaux[1].away.id === choix.adv || model.amicaux[1].home.id === choix.adv, true, 'calendrier à jour');
    assert.deepEqual(vue(model).matches[1].proposals.map(p => p.adv), m2.proposals.map(p => p.adv), 'liste stable après le choix');
    assert.equal(vue(model).matches[1].chosen, true);
    // Adversaire d'une autre date choisie : refusé ; club non proposé : refusé.
    assert.throws(() => jeu.call('reprise_amical', { date: m1.date, adv: choix.adv }));
    assert.throws(() => jeu.call('reprise_amical', { date: m1.date, adv: 9 }));
    // Gabi rend la date, puis tout.
    model = jeu.regler(jeu.call('reprise_amical', { date: m2.date, gabi: true }));
    assert.deepEqual(adversaires(bloc(jeu)), habituels);
    assert.ok(bloc(jeu).matchs.every(m => m.choisi === undefined), 'rien de choisi');
    for (const i of [0, 2]) model = jeu.regler(jeu.call('reprise_amical', { date: vue(model).matches[i].date, adv: vue(model).matches[i].proposals[2].adv }));
    model = jeu.regler(jeu.call('reprise_amical', { gabi: true }));
    assert.deepEqual(adversaires(bloc(jeu)), habituels);
    // Choix gardé quand le jeu continue ; changer de programme repart des adversaires du nouveau programme.
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'releve' }));
    assert.ok(bloc(jeu).matchs.every(m => m.choisi === undefined));
    const releve = vue(model).matches[0].proposals[1];
    model = jeu.regler(jeu.call('reprise_amical', { date: m1.date, adv: releve.adv }));
    // Le jour même l'amical attend le manager : le lendemain, « Jour suivant » l'a laissé au staff.
    model = A.jusqua(jeu, model, '2026-08-02');
    b = bloc(jeu);
    assert.ok(b.matchs[0].r && b.matchs[0].adv === releve.adv, 'l’adversaire choisi est joué');
    const nom = A.lire(jeu, `S.clubs[${releve.adv}].name`);
    assert.ok(A.lire(jeu, 'S.news').some(x => x.startsWith('Match amical 1/3 : ') && x.includes(nom)), 'courrier avec l’adversaire choisi');
    assert.equal(vue(model).matches[0].editable, false);
    assert.throws(() => jeu.call('reprise_amical', { date: m1.date, gabi: true }), 'un amical joué ne change plus');
    model = jeu.regler(jeu.call('reprise_amical', { date: m2.date, adv: vue(model).matches[1].proposals[1].adv }));
    jeu.bridge.vm.run('validateCareer(S)');
    const ecart = bloc(jeu).matchs.reduce((n, m) => n + (m.choisi?.ecart || 0), 0);
    model = jeu.regler(jeu.call('import', { text: jeu.call('export').meta.exportText }));
    assert.equal(bloc(jeu).matchs.filter(m => m.choisi).length, 2, 'choix gardés à la sauvegarde');
    // Recette : le barème du programme, plus l'écart des adversaires choisis.
    for (let i = 0; i < 60 && !A.lire(jeu, 'S.reprise.report'); i++) model = A.jour(jeu, model);
    const bilan = A.lire(jeu, 'S.reprise.report');
    // Barème « relevé » d'un club d'élite pour trois amicaux, tel qu'avant ce lot (part arrondie à -0,2) : -36 000 €.
    assert.ok(ecart !== 0 && bilan.friendlies === 3);
    assert.equal(bilan.receipts, -36000 + ecart);
    const lignes = rejouer(jeu, partie, 'choix');
    assert.ok(lignes.every(l => l.amicauxJouables === true));
  } finally { jeu.bridge.close(); }
});

test('Sans choix : mêmes adversaires, aucune trace, journal repris', { timeout: 1800000 }, () => {
  let { partie, jeu, model } = ouvrirPartie('sans', 9);
  try {
    const habituels = vue(model).matches.map(m => [m.adv, m.dom]);
    model = jeu.regler(jeu.call('reprise_decide', { decision: 'amicaux', option: 'equilibre' }));
    assert.deepEqual(adversaires(bloc(jeu)), habituels, 'ceux que le jeu choisit');
    jeu.bridge.vm.run('save()');
    model = A.jusqua(jeu, model, '2026-08-02');
    const b = bloc(jeu);
    assert.ok(b.matchs[0].r && b.matchs.every(m => m.choisi === undefined));
    assert.equal(A.lire(jeu, "'amicauxPrevus' in S.reprise"), false);
    rejouer(jeu, partie, 'sans');
  } finally { jeu.bridge.close(); }
});

test('Quatre amicaux, puis la saison suivante : choix faits à l’intersaison et retrouvés', { timeout: 1800000 }, () => {
  const jeu = M.ouvrir({ testVm: true, rapide: true, mandatoryPress: false, internationalCareer: false });
  try {
    let model = jeu.call('new_career', { mode: 'world-champ', club: 30, start: 'premiers-clubs' });
    assert.equal(vue(model).matches.length, 4, 'club à quatre amicaux');
    assert.ok(vue(model).matches.every(m => m.proposals.length === 4));
    terminerCalendrier(jeu.bridge.vm);
    model = jeu.call('snapshot');
    const suivante = vue(model);
    assert.ok(suivante && suivante.season === 2 && suivante.matches.every(m => m.editable), 'amicaux de la saison suivante à choisir');
    const voulu = suivante.matches[0].proposals[2];
    model = jeu.call('reprise_amical', { date: suivante.matches[0].date, adv: voulu.adv });
    assert.equal(A.lire(jeu, 'S.reprise.amicauxPrevus.season'), 2);
    assert.equal(vue(model).matches[0].adv, voulu.adv);
    jeu.bridge.vm.run('validateCareer(S)');
    model = jeu.call('next_season', { confirmed: true });
    const b = bloc(jeu);
    assert.equal(b.season, 2);
    assert.deepEqual([b.matchs[0].adv, b.matchs[0].dom], [voulu.adv, voulu.dom], 'choix retrouvé à la nouvelle saison');
    assert.equal(new Set(b.matchs.map(m => m.adv)).size, b.matchs.length, 'jamais deux fois le même club');
    assert.equal(A.lire(jeu, "'amicauxPrevus' in S.reprise"), false);
    jeu.bridge.vm.run('validateCareer(S)');
  } finally { jeu.fermer(); }
});

// Toulouse Capitole porte l'identifiant 0 : jamais pris pour « pas d'adversaire ».
test('Toulouse (identifiant 0) : aucune date perdue, et on peut le choisir', { timeout: 1800000 }, () => {
  const { partie, jeu, model: debut } = ouvrirPartie('toulouse', 1);
  let model = debut;
  try {
    const avant = vue(model);
    const i = avant.matches.findIndex(m => m.adv === 0);
    assert.ok(i >= 0, 'Toulouse est un adversaire habituel de Bordeaux');
    // Un clic sur une autre date : les trois amicaux restent, Toulouse compris.
    const autre = avant.matches[(i + 1) % 3];
    model = jeu.regler(jeu.call('reprise_amical', { date: autre.date, adv: autre.proposals[1].adv }));
    assert.equal(bloc(jeu).matchs.length, 3, 'les trois amicaux restent');
    assert.equal(bloc(jeu).matchs[i].adv, 0);
    assert.equal(vue(model).matches.length, 3);
    // On le remplace puis on le reprend.
    model = jeu.regler(jeu.call('reprise_amical', { date: avant.matches[i].date, adv: vue(model).matches[i].proposals[1].adv }));
    model = jeu.regler(jeu.call('reprise_amical', { date: avant.matches[i].date, adv: 0 }));
    assert.equal(bloc(jeu).matchs[i].adv, 0);
    assert.equal(bloc(jeu).matchs.length, 3);
    jeu.bridge.vm.run('validateCareer(S)');
    rejouer(jeu, partie, 'toulouse');
  } finally { jeu.bridge.close(); }
});

// Journal écrit par la base 1e7bf192b (Bath, « relevé », Toulouse au programme) : mêmes adversaires, même carrière.
test('Journal de la base (Bath, relevé) : rejoué à l’identique, quatre amicaux', { timeout: 1800000 }, () => {
  const base = JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'amicaux-main-1e7bf192b-30-releve.json.br'))).toString('utf8'));
  assert.equal(base.amicaux.matchs.length, 4);
  assert.ok(base.amicaux.matchs.some(m => m.adv === 0), 'Toulouse au programme de la base');
  const partie = dossier('base');
  fs.mkdirSync(A.profil(partie), { recursive: true });
  for (const [f, t] of Object.entries(base.fichiers)) fs.writeFileSync(path.join(A.profil(partie), f), t);
  const jeu = A.ouvrir(partie);
  try {
    const notice = jeu.call('snapshot').meta.autosave.notice;
    assert.deepEqual([notice.replayed, notice.total, notice.alert], [base.lignes, base.lignes, false], notice.text);
    assert.deepEqual(bloc(jeu), base.amicaux, 'mêmes amicaux que la base');
    assert.deepEqual(A.empreinte(jeu), base.continu, 'carrière identique à celle de la base');
  } finally { jeu.bridge.close(); }
});

// Chaque proposition affichée est acceptée au clic, même après un amical joué contre un adversaire choisi.
test('Après un amical joué : toute proposition affichée se choisit, jamais le même club deux fois', { timeout: 1800000 }, () => {
  const { jeu, model: debut } = ouvrirPartie('joue', 9);
  let model = debut;
  try {
    const [m1, m2] = vue(model).matches, choisi = m1.proposals[2].adv;
    model = jeu.regler(jeu.call('reprise_amical', { date: m1.date, adv: choisi }));
    model = A.jusqua(jeu, model, new Date(Date.parse(m1.date) + 86400000).toISOString().slice(0, 10));
    assert.ok(bloc(jeu).matchs[0].r, 'premier amical joué');
    const bilan = vue(model).matches[0].report;
    assert.ok(bilan && Array.isArray(bilan.blesses) && Array.isArray(bilan.jeunes), 'compte rendu de l’amical joué');
    for (const m of vue(model).matches.slice(1)) assert.ok(!m.proposals.some(p => p.adv === choisi), 'l’adversaire joué n’est plus proposé le ' + m.date);
    for (const rang of [1, 2]) {
      for (let k = 0; k < vue(model).matches[rang].proposals.length; k++) {
        const m = vue(model).matches[rang], p = m.proposals[k];
        model = jeu.regler(jeu.call('reprise_amical', { date: m.date, adv: p.adv }));
        assert.equal(vue(model).matches[rang].adv, p.adv);
        assert.equal(new Set(bloc(jeu).matchs.map(x => x.adv)).size, 3, 'trois clubs différents');
      }
    }
    assert.equal(m2.date, vue(model).matches[1].date);
  } finally { jeu.bridge.close(); }
});

// Date de reprise changée : un choix reste à sa date quand elle existe encore, sinon passe à la date la plus proche.
test('Changer la date de reprise garde les choix', { timeout: 1800000 }, () => {
  const { jeu, model: debut } = ouvrirPartie('date', 9);
  let model = debut;
  try {
    const [m1, , m3] = vue(model).matches;
    model = jeu.regler(jeu.call('reprise_amical', { date: m1.date, adv: m1.proposals[1].adv }));
    model = jeu.regler(jeu.call('reprise_amical', { date: m3.date, adv: m3.proposals[2].adv }));
    const voulus = [m1.proposals[1].adv, m3.proposals[2].adv];
    const dates = model.clubLife.reprise.options.map(o => o.date);
    for (const date of dates) {
      model = jeu.regler(jeu.call('reprise_choose', { date }));
      const b = bloc(jeu), gardes = b.matchs.filter(m => m.choisi).map(m => m.adv);
      assert.equal(gardes.length, Math.min(2, b.matchs.length), 'choix gardés à la reprise du ' + date + ' : ' + JSON.stringify(b.matchs.map(m => [m.date, m.adv, !!m.choisi])));
      assert.ok(gardes.every(a => voulus.includes(a)));
      assert.equal(new Set(b.matchs.map(m => m.adv)).size, b.matchs.length);
    }
    assert.ok(dates.length > 1, 'plusieurs dates de reprise possibles');
  } finally { jeu.bridge.close(); }
});
