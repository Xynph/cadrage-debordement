'use strict';
// Génère tests/fixtures/direction-publication-refusee.br, lue par tests/world-direction-publication-refusee.cjs :
// carrière promue de main (fixture journal-direction-montee.br, samedi 11/09/2027, club 21 monté en Top 14) menée sans
// journal par le moteur courant jusqu'au dimanche 10/10/2027, résultats des semaines 4 à 6 posés sur les vraies affiches
// (victoire du plus petit numéro, comme world-objectif-montee-coupure.cjs), courrier du président du lundi 11/10 rendu
// éligible. Aucune ouverture n'a corrigé le jalon : le profil enregistré garde le « Top 4 » de main.
// Contenu : u32 LE longueur de l'en-tête JSON, en-tête (fichiers : nom, taille, sha256), puis les fichiers bout à bout. Brotli.
// Usage : node scripts/fixture-direction-publication-refusee.cjs, puis reporter l'empreinte affichée dans le test.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { brotliCompressSync, brotliDecompressSync, constants } = require('node:zlib');
const { ouvrir } = require('../tests/helpers/carriere-monde.cjs');
const fabriquerCalendrier = require('../native/engine/world-career.cjs');
const J = require('../native/engine/action-journal.cjs');

const DIMANCHE = '2027-10-10';
const fixtures = path.join(__dirname, '..', 'tests', 'fixtures');
const cible = path.join(fixtures, 'direction-publication-refusee.br');
const racine = fs.mkdtempSync(path.join(process.env.TEMP || os.tmpdir(), 'rl27-fixture-dirpub-'));
const fichier = path.join(racine, 'PrototypeGodot', 'donnees.json');
try {
  const octets = brotliDecompressSync(fs.readFileSync(path.join(fixtures, 'journal-direction-montee.br')));
  fs.mkdirSync(path.dirname(fichier), { recursive: true });
  fs.writeFileSync(fichier, octets.subarray(4 + octets.readUInt32LE(0)));
  const jeu = ouvrir({ testVm: true, leanModel: true, mandatoryPress: false, internationalCareer: false, dataDir: racine, seed: 3 });
  try {
    let model = jeu.regler(jeu.call('snapshot'));
    while (model.meta.calendarToday < '2027-09-13') model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    jeu.bridge.vm.run(`(() => {
      const calendrier = (${fabriquerCalendrier})(CDWorldCareer.edition(S), s => CDWorldCareer.active(s),
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      const w = S.worldMode, joues = new Set(S.history.map(r => r.fixtureId));
      for (const f of w.fixtures.filter(f => f.week < 7 && !joues.has(f.id))) {
        const pair = [f.homeId, f.awayId], tries = pair.map(id => id === Math.min(...pair) ? 5 : 0);
        const stats = tries.map(k => ({ ...makeStats(), conversions: k, conversionAttempts: k }));
        S.round = f.week;
        S.history.push(CDWorldCareer.multiplex(S).entry(f, { pair, score: tries.map(k => k * 7), tries, stats, duration: 80, weather: 'Sec' }));
      }
      w.week = 7;
      if (w.day !== undefined) w.day = 0;
      calendrier.sync(S);
      const ordre = new Map(w.fixtures.map((f, i) => [f.id, i]));
      S.history.sort((a, b) => ordre.get(a.fixtureId) - ordre.get(b.fixtureId));
    })()`);
    model = jeu.regler(jeu.call('snapshot'));
    assert.ok(model.meta.calendarToday > '2027-10-02' && model.meta.calendarToday <= DIMANCHE, model.meta.calendarToday);
    while (model.meta.calendarToday < DIMANCHE) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
    assert.equal(model.meta.calendarToday, DIMANCHE);
    assert.equal(jeu.bridge.vm.run('!!S.live'), false);
    jeu.bridge.vm.run(`S.clubMail.memo.lastType.president = '2027-09-01'`);
    jeu.call('save');
  } finally { jeu.fermer(); }
  const dossier = path.dirname(fichier);
  const noms = fs.readdirSync(dossier).filter(f => f !== 'profil.lock').sort();
  assert.ok(noms.includes('donnees.json'), noms.join());
  const profil = fs.readFileSync(fichier);
  const jalon = JSON.parse(JSON.parse(profil.toString('utf8')).store['bdt-v1']).nativeBoardCalendar.objectives.find(o => o.type === 'rank');
  assert.deepEqual([jalon.target, jalon.division, jalon.status], [4, undefined, 'pending'], 'jalon de main dans le profil');
  // Fichiers du dossier PrototypeGodot (donnees.json et la sauvegarde précédente), dans l'ordre de l'en-tête.
  const contenus = noms.map(nom => fs.readFileSync(path.join(dossier, nom)));
  const entete = Buffer.from(JSON.stringify({ calendarToday: DIMANCHE, fichiers: noms.map((nom, i) => [nom, contenus[i].length, J.sha256(contenus[i])]) }));
  const longueur = Buffer.alloc(4);
  longueur.writeUInt32LE(entete.length);
  const brut = Buffer.concat([longueur, entete, ...contenus]);
  const sortie = brotliCompressSync(brut, { params: { [constants.BROTLI_PARAM_QUALITY]: 11, [constants.BROTLI_PARAM_SIZE_HINT]: brut.length } });
  fs.writeFileSync(cible, sortie);
  console.log(path.relative(process.cwd(), cible), sortie.length, 'octets, sha256', J.sha256(sortie));
} finally { fs.rmSync(racine, { recursive: true, force: true }); }
