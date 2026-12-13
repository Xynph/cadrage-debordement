'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { gzipSync } = require('node:zlib');
const { CURSEURS, fichierTemoin } = require('../tests/helpers/temoins-banc.cjs');

// La source est une copie de 5be6ded35 (voir tests/fixtures/banc/README.md).
if (!process.argv[2]) throw Error('Indiquer le dossier du moteur 5be6ded35.');
const { context } = require(path.resolve(process.argv[2], 'tests/monde-harness.cjs'));
const champs = (objet, noms) => Object.fromEntries(noms.filter(k => Object.hasOwn(objet, k)).map(k => [k, objet[k]]));

function joueur(p) {
  const fiche = champs(p, ['id', 'name', 'pos', 'fam', 'age', 'rating', 'skillBase', 'skills', 'condition',
    'injury', 'commotion', 'attributesV2', 'hiddenTraitsV2', 'nativeAttributesV1', 'familiarite', 'physicalLoad', 'managerLoad',
    'gameplayPosition', 'lnrRatingsVersion', 'espoirLoan', 'academy']);
  if (p.dev?.specialization) fiche.dev = { specialization: p.dev.specialization };
  if (p.rosterProfile?.position) fiche.rosterProfile = { position: champs(p.rosterProfile.position, ['primary', 'qualifications']) };
  return fiche;
}

function etatDuMatch(s) {
  const monde = s.worldMode, elite = new Set(monde.leagues.elite.members);
  const clubs = s.clubs.map(c => elite.has(c.id)
    ? { ...champs(c, ['id', 'name', 'abbr', 'base', 'morale', 'form']), players: c.players.map(joueur) }
    : { id: c.id, players: [] });
  // Le staff peut appeler un Espoir pour la journée, jusque dans un match entre deux clubs IA.
  const academies = s.aiRoster.academies.filter(a => elite.has(a.clubId))
    .map(a => ({ clubId: a.clubId, players: a.players.map(joueur) }));
  const joueurs = new Set([...clubs, ...academies].flatMap(c => c.players.map(p => p.id)));
  const inscrits = table => Object.fromEntries(Object.entries(table).filter(([id]) => joueurs.has(id)));
  // Les semaines de coupe d'Europe interviennent dans la rotation précédant une affiche d'élite.
  const fixtures = monde.fixtures.filter(f => elite.has(f.homeId) || elite.has(f.awayId)).map(f =>
    champs(f, ['id', 'competitionId', 'season', 'phase', 'round', 'week', 'date', 'homeId', 'awayId', 'neutral']));
  const people = s.staffCareer.people.flat().filter(p => elite.has(p.clubId) && ['coach', 'assistant'].includes(p.role))
    .map(p => champs(p, ['id', 'clubId', 'role', 'roleLabel', 'level', 'contractEnd']));
  // En fin de match l'IA joue le bonus selon sa place au classement avant la journée.
  const history = s.history.filter(r => r.competitionId === 'elite').map(r => ({
    ...champs(r, ['pair', 'score', 'tries', 'fixtureId', 'competitionId', 'season', 'round', 'competitionRound', 'week', 'phase']),
    stats: r.stats.map(equipe => champs(equipe, ['goals', 'drops'])),
  }));
  return {
    ...champs(s, ['commonDatabase', 'club', 'round', 'season', 'phase', 'difficulty', 'developmentFocusVersion',
      'physicalLoadVersion', 'collectivePrepVersion', 'morale', 'careerVariation']),
    clubs, history, worldMode: { ...champs(monde, ['version', 'catalogue', 'week', 'leagues', 'previousRanks', 'draws']), fixtures },
    aiRoster: { version: s.aiRoster.version, academies },
    espoirsMatch: { ...champs(s.espoirsMatch, ['version', 'season']),
      clubs: Object.fromEntries(Object.entries(s.espoirsMatch.clubs).filter(([id]) => elite.has(Number(id)))) },
    // La forme des dernières rencontres intervient dans le choix du XV par l'ordinateur.
    matchNotes: { joueurs: Object.fromEntries(Object.entries(inscrits(s.matchNotes.joueurs))
      .map(([id, notes]) => [id, { f: notes.f }])) },
    staffCareer: { version: s.staffCareer.version, people },
    staffJudgement: { version: s.staffJudgement.version, confiance: inscrits(s.staffJudgement.confiance), vu: inscrits(s.staffJudgement.vu) },
    jiff: { ...champs(s.jiff, ['version', 'deductions', 'deductionSeason']),
      players: Object.fromEntries(Object.entries(s.jiff.players).map(([k, v]) => [k, inscrits(v)])) },
    interclubWorld: { pairs: Object.fromEntries(Object.entries(s.interclubWorld.pairs)
      .filter(([cle]) => cle.split(':').every(id => elite.has(Number(id)))).map(([cle, paire]) => [cle, { tension: paire.tension }])) },
  };
}

const temoins = new Map();
for (const [graine, attendu] of CURSEURS) {
  const jeu = context(graine, { club: 102, console: false });
  try {
    jeu.toMatch();
    if (!jeu.run("CDWorldEditions.forState(S)?.mode === 'world-champ' && S.club === 102 && !S.identityPack")) throw Error('Carrière Monde sans pack attendue.');
    const rng = jeu.seed();
    if (rng !== attendu) throw Error(`Curseur différent du moteur 5be6ded35 pour la graine ${graine}.`);
    temoins.set(graine, gzipSync(JSON.stringify({ rng, etat: etatDuMatch(jeu.state()) }), { level: 9 }));
  } finally {
    jeu.close();
  }
}
for (const [graine, contenu] of temoins) {
  const fichier = fichierTemoin(graine);
  fs.mkdirSync(path.dirname(fichier), { recursive: true });
  fs.writeFileSync(fichier, contenu);
  console.log(graine, contenu.length, 'octets');
}
