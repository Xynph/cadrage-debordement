'use strict';
// Fixture de tests/marche-ia-journal-main.cjs : profil et journal écrits par le VRAI moteur de main, état continu relevé
// dans main. Usage, depuis le dépôt de la PR :
//   git archive 55384296c native dist data world-data tests | tar -x -C <dossier>
//   node scripts/fixture-marche-ia-journal-main.cjs <dossier> tests/fixtures/marche-ia-journal-main-55384296c.json.br
// Carrière Monde du club 102 (graine 4242), classement mené par des résultats fixés jusqu'à la semaine 37, sauvegarde
// complète, puis jours de mai joués par les commandes publiques (journal mensuel : aucune sauvegarde complète avant juin).
// Les fins de semaine passent par le marché des clubs IA (accords différés, indemnités) : le journal en porte les effets.
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');

const racine = path.resolve(process.argv[2]), sortie = path.resolve(process.argv[3]);
const M = require(path.join(racine, 'tests', 'helpers', 'carriere-monde.cjs'));
const worldCareer = require(path.join(racine, 'native', 'engine', 'world-career.cjs'));
const { FILE } = require(path.join(racine, 'native', 'engine', 'action-journal.cjs'));
const OPTIONS = { journal: true, savePolicy: 'mois', testVm: true, leanModel: true, dailyCalendar: true,
  mandatoryPress: false, internationalCareer: false, seed: 4242, now: 1794315600000 };
const SEMAINE = 37, FIN = '2027-05-31';

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-mia-fixture-'));
const profil = path.join(dataDir, 'PrototypeGodot');
const jeu = M.ouvrir({ dataDir, ...OPTIONS });
try {
  M.creer(jeu, 102);
  jeu.bridge.vm.run(`
    CDPreseason.open(S);
    const calendrier = (${worldCareer.toString()})(CDWorldCareer.edition(S), CDWorldCareer.active,
      CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
    while (S.round < ${SEMAINE}) {
      for (const f of CDWorldCareer.fixtures(S)) {
        const homeWins = f.homeId < f.awayId;
        const stats = [makeStats(), makeStats()];
        for (const st of stats) st.conversions = st.conversionAttempts = 1;
        stats[homeWins ? 0 : 1].goals = stats[homeWins ? 0 : 1].goalAttempts = 1;
        const r = { pair: [f.homeId, f.awayId], score: homeWins ? [10, 7] : [7, 10], tries: [1, 1], stats, weather: 'Sec', duration: 80 };
        if (f.phase !== 'league' && f.phase !== 'pool') {
          r.winner = homeWins ? f.homeId : f.awayId;
          r.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
        }
        S.history.push(CDWorldCareer.multiplex(S).entry(f, r));
      }
      S.worldMode.week++;
      calendrier.planStages(S);
      calendrier.sync(S);
    }
    validateCareer(S);
  `);
  jeu.call('save');

  let model = jeu.regler(jeu.call('snapshot'));
  for (let n = 0; n < 60 && model.meta.calendarToday < FIN; n++) {
    if (model.meta.calendarCadence?.matchReady && model.next) { model = M.jouerLeMatch(jeu, model); continue; }
    model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  }
  // Base du journal : dernière sauvegarde complète du profil (le journal porte son empreinte).
  const donnees = fs.readFileSync(path.join(profil, 'donnees.json'), 'utf8');
  const journal = fs.readFileSync(path.join(profil, FILE), 'utf8');
  const etat = JSON.parse(jeu.bridge.vm.run(`JSON.stringify({ cash: S.clubs.map(c => c.cash),
    transfers: S.economy.transfers, accords: S.calendrierMutations?.accordsIA ?? null,
    rapports: S.aiRoster?.reports?.map(r => [r.bought ?? 0, r.sold ?? 0]) ?? null, today: CDWorldCareer.calendarToday(S) })`));
  etat.graine = jeu.bridge.vm.seed();
  fs.writeFileSync(sortie, zlib.brotliCompressSync(Buffer.from(JSON.stringify({ options: OPTIONS, donnees, journal, continue: etat }))));
  console.log('lignes', journal.trim().split('\n').length, 'jour', etat.today, 'accords', etat.accords?.length, 'octets', fs.statSync(sortie).size);
} finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
