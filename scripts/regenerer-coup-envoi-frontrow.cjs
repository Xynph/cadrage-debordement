'use strict';
// Coup d'envoi figé du test tests/match-rejeu-sans-incident-frontrow.cjs (voir tests/fixtures/rejeu-frontrow/README.md).
// Usage, depuis la racine du dépôt : node --max-old-space-size=1500 scripts/regenerer-coup-envoi-frontrow.cjs "<copie de bb703c230>"
const fs = require('node:fs');
const path = require('node:path');
const { gzipSync } = require('node:zlib');

const FICHIER = path.join(__dirname, '..', 'tests', 'fixtures', 'rejeu-frontrow', 'coup-envoi.json.gz');

// Toute personne (joueur, staff, dirigeant, agent, arbitre, journaliste) reçoit un nom neutre : « Joueur n » pour qui
// a un poste, « Personne n » sinon, numérotés dans l'ordre de lecture de S. Les clubs gardent le leur. Chaque
// occurrence du nom est remplacée, y compris dans les textes (journal, courrier, presse).
function anonymiser(S) {
  const clubs = new Set(S.clubs), noms = new Map();
  let joueurs = 0, personnes = 0;
  (function parcourir(o) {
    if (Array.isArray(o)) return o.forEach(parcourir);
    if (!o || typeof o !== 'object') return;
    for (const cle of ['name', 'nom']) {
      const v = o[cle];
      if (typeof v === 'string' && v && !clubs.has(o) && !noms.has(v)) noms.set(v, 'pos' in o ? 'Joueur ' + ++joueurs : 'Personne ' + ++personnes);
    }
    Object.values(o).forEach(parcourir);
  })(S);
  const echapper = s => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  const liste = [...noms.keys()].sort((a, b) => b.length - a.length || (a < b ? -1 : a > b ? 1 : 0));
  const motif = new RegExp('(?<![\\p{L}\\p{N}])(?:' + liste.map(echapper).join('|') + ')(?![\\p{L}\\p{N}])', 'gu');
  return { etat: JSON.parse(JSON.stringify(S).replace(motif, m => noms.get(m))), noms };
}

// Parties de S que le match rejoué ne lit pas : retirées seulement après contrôle (empreintes de bb703c230
// identiques avec et sans elles sur cinq graines, voir le README). Restent le direct, les deux clubs de l'affiche,
// leurs entraîneurs et adjoints, le catalogue du Monde et les quelques champs lus par le moteur du match.
const RETIRES = ['aiRoster', 'potentialEvolution', 'jiff', 'agentsJoueurs', 'economy', 'market', 'matchNotes', 'clubDirections',
  'development', 'clubInvest', 'clubBudget', 'history', 'worldManagement', 'youthNational', 'schedule', 'interclubWorld', 'clubSheet',
  'clubMeetings', 'youthMatches', 'pressConference', 'espoirsMatch', 'calendarMail', 'manager', 'contextualMatch', 'ledger',
  'staffJudgement', 'pressPeople', 'sceneInvitations', 'news', 'doublons', 'academyFollowUp', 'calendrierMutations',
  'nativeBoardCalendar', 'careerManagement', 'startingSalaries', 'lineup', 'groupHistory', 'pressRelations', 'budgetTransferts', 'v39',
  'cashHistory', 'blessuresSaison', 'reserves', 'a2r', 'rosterFoundation', 'intensiteAuto', 'presidentReprise', 'releveQualites',
  'tactic', 'difficulty', 'defence', 'training', 'collectiveFocus', 'phase', 'playoff', 'lastReport', 'trained', 'trust', 'version',
  'physicalLoadVersion', 'collectivePrepVersion', 'developmentFocusVersion', 'recruitmentIntelVersion', 'salaryDemandVersion',
  'satisfactionVersion', 'relationsVersion', 'objectivesVersion', 'v39Version', 'integratedManagementVersion', 'worldVersion',
  'marketWeek', 'aiRosterVersion', 'seniorCalibrationVersion', 'academyGroupPolicy'];
function reduire(S) {
  const r = { ...S }, paire = new Set(S.live.pair);
  for (const cle of RETIRES) delete r[cle];
  r.clubs = S.clubs.map(c => paire.has(c.id) ? c : { id: c.id, players: [] });
  r.staffCareer = { version: S.staffCareer.version,
    people: S.staffCareer.people.map(g => g.filter(p => paire.has(p.clubId) && ['coach', 'assistant'].includes(p.role))) };
  r.worldMode = { version: S.worldMode.version, catalogue: S.worldMode.catalogue };
  return r;
}

module.exports = { FICHIER, anonymiser, reduire, RETIRES };

if (require.main === module) {
  if (!process.argv[2]) throw Error('Indiquer le dossier du moteur bb703c230.');
  const { ouvrir, creer, jusquAuMatch, jouerLeMatch } = require(path.resolve(process.argv[2], 'tests/helpers/carriere-monde.cjs'));
  const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true, matchResume: false });
  try {
    // Carrière Monde, club 0, base fictive du jeu, arrêtée juste après le premier coup d'envoi du manager.
    jouerLeMatch(jeu, jusquAuMatch(jeu, creer(jeu, 0)), { delegue: false });
    if (!jeu.bridge.vm.run("CDWorldEditions.forState(S)?.mode === 'world-champ' && S.club === 0 && !S.identityPack && !!S.live")) throw Error('Carrière Monde sans pack, en direct, attendue.');
    const texte = JSON.stringify(reduire(anonymiser(JSON.parse(jeu.bridge.vm.run('JSON.stringify(S)'))).etat));
    const traces = [jeu.dataDir, require('node:os').homedir(), require('node:os').hostname(), require('node:os').userInfo().username]
      .filter(t => t && t.length > 2 && new RegExp('(?<![A-Za-z0-9])' + t.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '(?![A-Za-z0-9])').test(texte));
    if (/[A-Za-z]:[\\/]{1,2}(?:Users|Windows|Program)|\/home\/|\/tmp\/|AppData/u.test(texte) || traces.length) throw Error('Chemin ou nom de machine dans le coup d\'envoi : ' + traces.join(', '));
    const contenu = gzipSync(texte, { level: 9 });
    fs.mkdirSync(path.dirname(FICHIER), { recursive: true });
    fs.writeFileSync(FICHIER, contenu);
    console.log(path.relative(process.cwd(), FICHIER), contenu.length, 'octets');
  } finally {
    jeu.fermer();
  }
}
