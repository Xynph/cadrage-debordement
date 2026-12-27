'use strict';
// Libellés Godot d'un fait d'en-but (écran intermédiaire 2D, ligne d'état de la 3D, bandeau de la liaison) : l'équipe
// qui attaque est nommée pour l'en-avant, le porteur tenu et le coup de pied aplati. Les faits viennent du VRAI moteur :
// match de la carrière du film (scripts/match-filme.ps1 : club 102) où le test pose des ballons d'en-but, projection `live.direct` de
// native/engine/match-direct.cjs (plans des temps forts, déroulé 2D) et journal. Ignoré sans SDK Godot.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path'), assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot || !fs.existsSync(godot)) { console.log('SKIP godot-match-en-but-libelles : SDK Godot absent (CD_GODOT_EXECUTABLE/CD_GODOT_EXE).'); process.exit(0); }
const { ouvrir, creer, jusquAuMatch } = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

const CAUSES = ['held-up', 'ingoal-knock-on', 'attacking-kick-grounded'];
const faits = [], legendes = [];
// Carrière du film (scripts/match-filme.ps1 : club 102, cadence hebdomadaire) préparée une fois, arrêtée au coup d'envoi. Dans le
// match, une action sur six de l'équipe qui attaque arrive dans l'en-but et s'y termine par l'une des trois causes, tour à tour
// (resolveInGoal, la fonction du moteur) : le fait, sa scène, le renvoi et la projection sont ceux du jeu. On joue jusqu'à avoir
// assez de plans ET de déroulés 2D (au moins 2 de chaque, d'au moins 2 causes différentes : le libellé se choisit par cause, avec
// le même code pour un plan et pour un déroulé ; deux de chaque sur deux causes exercent donc les deux chemins et deux causes, plus
// n'ajouterait que des répétitions). Un match suffit ; trois au plus, sinon échec.
const MINUTES = 80, MATCHS = 3;
const POSER = `{const jouer=advanceCausalPlay,causes=${JSON.stringify(CAUSES)};let n=0,k=0;advanceCausalPlay=function(l){
  if(l!==S.live||l.flow.advantage||l.minute>=periodBoundary(l)||++n%6)return jouer.apply(this,arguments);
  l.territory=l.possession===0?97:3;return resolveInGoal(l,l.possession,causes[k++%causes.length])}}0`;
const suffisant = () => faits.filter(f => f.source === 'plan').length >= 2 && faits.filter(f => f.source === 'deroule').length >= 2 && new Set(faits.map(f => f.fait.cause)).size >= 2;
const base = ouvrir({ seed: 1, hebdomadaire: true });
let texte;
try {
  let model = jusquAuMatch(base, creer(base, 102));
  if (!model.selection.valid) model = base.call('auto_lineup');
  if (!model.selection.valid) model = base.call('promote_cover', { confirmed: true });
  base.call('begin_match');
  texte = base.call('export').meta.exportText;
} finally { base.fermer(); }
const essais = [], premiere = Number(process.env.CD_GRAINE_ESSAI || 11);
for (let graine = premiere; !suffisant() && graine < premiere + MATCHS; graine++) {
  const jeu = ouvrir({ seed: graine, hebdomadaire: true, testVm: true, leanModel: true, deferredCommits: true, journal: true, savePolicy: 'mois' });
  const avant = faits.length, vus = new Set();
  try {
    jeu.call('import', { text: texte });
    jeu.bridge.vm.run(POSER);
    let model = skipMatchTalk(jeu.call('begin_match'), jeu.call);
    const lire = live => {
      const equipes = live.teams;
      for (const p of live.direct?.tempsFort?.plans || []) {
        const fait = live.events[p.index]?.scene;
        if (fait?.kind !== 'ingoal' || !CAUSES.includes(fait.cause) || vus.has('p' + p.index)) continue;
        vus.add('p' + p.index);
        // Bandeau 3D (légende du plan, projection du direct) : le sigle de l'équipe qui attaque y figure.
        const abbr = String(equipes[fait.team]?.abbr || '');
        if (!abbr || !p.texte.includes(abbr)) legendes.push(`${fait.cause} équipe ${fait.team} (${abbr}) : ${p.texte}`);
        faits.push({ source: 'plan', graine, index: p.index, equipes, plan: p, fait: { kind: fait.kind, cause: fait.cause, team: fait.team }, texte: live.events[p.index].text });
      }
      for (const d of live.direct?.deroule || []) {
        const fait = live.events[d.i]?.scene;
        if (fait?.kind !== 'ingoal' || !CAUSES.includes(fait.cause) || vus.has('d' + d.i)) continue;
        vus.add('d' + d.i);
        faits.push({ source: 'deroule', graine, index: d.i, equipes, item: d, fait: { kind: fait.kind, cause: fait.cause, team: fait.team }, texte: live.events[d.i].text });
      }
    };
    for (let ticks = 0; ticks < 120 && !model.live.finished && model.live.minute < MINUTES && !suffisant(); ticks++) {
      model = skipMatchTalk(model, jeu.call);
      if (model.live.paused) model = jeu.call('pause', { paused: false });
      model = jeu.call('tick', { minute: true, temps_forts: 'dynamique' });
      lire(model.live);
    }
  } finally { jeu.fermer(); }
  essais.push(`${graine} : ${faits.length - avant} fait(s)`);
}
assert.ok(suffisant(), `faits d'en-but réels insuffisants (${faits.filter(f => f.source === 'plan').length} plans, ${faits.filter(f => f.source === 'deroule').length} déroulés) ; graines vues : ${essais.join(' ; ')}`);
assert.deepEqual(legendes, [], 'légendes du bandeau 3D sans nom d’équipe');
const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-en-but-libelles-'));
fs.writeFileSync(path.join(dossier, 'faits.json'), JSON.stringify(faits));
const result = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-match-en-but-libelles.gd')],
  { encoding: 'utf8', windowsHide: true, timeout: 300000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_EN_BUT_FAITS: path.join(dossier, 'faits.json') } });
const output = (result.stdout || '') + (result.stderr || ''); console.log(output);
fs.rmSync(dossier, { recursive: true, force: true });
if (result.error) throw result.error;
assert.equal(result.status, 0, output);
assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
assert.match(output, /EN_BUT_LIBELLES \d+ controles, 0 echec/);
