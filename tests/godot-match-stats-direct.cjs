'use strict';
// Statistiques détaillées pendant le match (lien « Stats » du match 2D, présentation B) : carrière Monde préparée côté
// Node au jour d'un match, puis le vrai direct sans temps fort : clic pendant le jeu, chiffres affichés = faits montrés par
// le terrain 2D = compteurs du moteur, aucun recul, mini-fiche des deux équipes, Échap, réouverture, trois largeurs.
// CD_CAPTURES_STATS=<dossier> reçoit final-*.png. Jeu rendu : à lancer sur le bureau caché (godot-slot.ps1).
const assert = require('node:assert');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-stats-direct : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const {ouvrir, creer, jusquAuMatch} = require('./helpers/carriere-monde.cjs');
const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-match-stats-direct-'));
const dossier = process.env.CD_CAPTURES_STATS || path.join(directory, 'captures');
fs.mkdirSync(dossier, {recursive: true});
{
  const jeu = ouvrir({seed: 7});
  try {
    let model = jusquAuMatch(jeu, creer(jeu, 0));
    if (!model.selection.valid) model = jeu.call('auto_lineup');
    if (!model.selection.valid) model = jeu.call('promote_cover', {confirmed: true});
    fs.writeFileSync(path.join(directory, 'monde.json'), jeu.call('export').meta.exportText);
    // La fiche du club adverse, demandée en plein match par la fenêtre, est une lecture : la partie ne change pas.
    const direct = jeu.call('begin_match').live;
    const avant = jeu.call('export').meta.exportText;
    const fiche = jeu.call('club_sheet', {club: direct.teams[1 - (direct.direct?.camp ?? 0)].id});
    assert.ok(fiche.clubSheet?.squad?.length, 'fiche du club adverse lue pendant le match');
    assert.strictEqual(jeu.call('export').meta.exportText, avant, 'lire la fiche adverse ne change pas la partie');
  } finally { jeu.fermer?.(); }
}
// Horloge « Posée » (3 s par minute) : depuis #1906 le 2D ne retient plus de faits pour un temps fort qui ne vient pas, donc le match joue à la
// vraie cadence de l'horloge ; en « Éclair » (0,25 s par minute) il finissait en ~20 s de jeu, avant la fin de cet essai sur un runner lent
// (rendu logiciel), et chaque attente de « match en cours » courait jusqu'à son délai (1200 s au total).
const env = {...process.env, CD_GODOT_SELF_TEST: '0', CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_DATA_DIR: path.join(directory, 'jeu', 'PrototypeGodot'),
  CD_CAPTURES_STATS: dossier, CD_STATS_CARRIERES: directory, CD_MATCH_TEMPS_FORTS: '1', CD_MATCH_TEMPS_FORTS_HORLOGE: 'lente', CD_MATCH_TEMPS_FORTS_VITESSE: '8', CD_MATCH_TEMPS_FORTS_NIVEAU: 'aucun', CD_GODOT_SEED: '3'};
for (const name of ['CD_MATCH_GESTES', 'CD_MATCH_CHOREGRAPHE', 'CD_MATCH_TEMPS_FORTS_ENTRACTE', 'CD_MATCH_SORTIE', 'CD_VARIANTE_VISUELLE']) delete env[name];
const result = spawnSync(godot, ['--audio-driver', 'Dummy', '--max-fps', '60', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-stats-direct.gd')],
  {env, encoding: 'utf8', windowsHide: true, timeout: 1500000});
const output = (result.stdout || '') + (result.stderr || '');
if (process.env.CD_STATS_JOURNAL) fs.writeFileSync(process.env.CD_STATS_JOURNAL, output);
console.log(output.split(/\r?\n/).filter(l => /MATCH_STATS_DIRECT|ECHEC|SCRIPT ERROR|^  - |^\s+at: /.test(l)).join('\n'));
fs.rmSync(directory, {recursive: true, force: true});
process.exit(result.status !== 0 || /SCRIPT ERROR/.test(output) ? 1 : 0);
