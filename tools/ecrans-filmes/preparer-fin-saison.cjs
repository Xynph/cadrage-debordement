'use strict';
// Récap de saison filmé : prépare une carrière Monde (club et graine donnés) menée À VITESSE MAXIMALE (journées
// terminées par le moteur, comme tests/carriere-monde-fin-de-saison.cjs) jusqu'à l'arrêt de fin de saison
// (phase « ended », canAdvanceSeason), puis l'exporte. Écrit aussi le récap réel (model.seasonRecap) à côté
// (<export>.recap.json) pour comparer avec ce que Godot affiche.
//
//   node tools/ecrans-filmes/preparer-fin-saison.cjs <export.json> --club 40 [--graine 4242]
const fs = require('node:fs');
const path = require('node:path');
const { ouvrir, creer } = require('../../tests/helpers/carriere-monde.cjs');

const args = process.argv.slice(2);
const sortie = args.find(a => !a.startsWith('--') && !/^\d+$/.test(a));
const opt = n => { const i = args.indexOf('--' + n); return i >= 0 ? Number(args[i + 1]) : undefined; };
if (!sortie || !path.isAbsolute(sortie)) throw new Error('Chemin absolu de l’export attendu.');
const club = opt('club'), graine = opt('graine') ?? 4242;
const jeu = ouvrir({ seed: graine, testVm: true, simulation: true });
try {
  creer(jeu, club);
  jeu.bridge.vm.run('while(S.phase!=="ended")finishRound();""', 900000);
  let model = jeu.call('snapshot');
  model = jeu.regler(model);
  // Saison close : la date du calendrier journalier doit atteindre la prochaine ouverture (meta.canAdvanceSeason),
  // journée par journée comme « Continuer ».
  for (let j = 0; j < 400 && !model.meta.canAdvanceSeason && model.meta.calendarCadence?.canAdvance; j++) model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
  console.log('FIN_SAISON ' + JSON.stringify({ phase: model.meta.phase, can: model.meta.canAdvanceSeason, saison: model.meta.season, club: model.club && model.club.name, recap: !!model.seasonRecap, verdict: model.seasonRecap && model.seasonRecap.verdict }));
  fs.mkdirSync(path.dirname(sortie), { recursive: true });
  fs.writeFileSync(sortie, jeu.call('export').meta.exportText);
  fs.writeFileSync(sortie + '.recap.json', JSON.stringify(model.seasonRecap, null, 1));
} finally { jeu.fermer(); }
