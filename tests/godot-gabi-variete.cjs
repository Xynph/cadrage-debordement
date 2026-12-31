'use strict';
// « Il ne faut pas que ça soit toujours les mêmes messages » (Léo, 30/12/2026), Gabi à l'écran : sur une demi-saison Monde réelle
// (un modèle par jour, tests/fixtures/gabi-demi-saison.json.br), son conseil et ses avis tournent, restent vrais et courts.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const compter = l => l.reduce((o, x) => o.set(x, (o.get(x) || 0) + 1), new Map());
function mesure(l) {
  const vus = new Map(); let ecart = Infinity, suite = 0;
  l.forEach((t, i) => { if (vus.has(t)) { ecart = Math.min(ecart, i - vus.get(t)); if (vus.get(t) === i - 1) suite++; } vus.set(t, i); });
  return { affiches: l.length, distincts: vus.size, plusRepete: Math.max(...compter(l).values()), ecartMin: ecart === Infinity ? null : ecart, deSuite: suite };
}

test('Gabi, demi-saison Monde : conseils, avis d’écran et mots d’après-match variés, vrais et courts', { skip: !godot && 'SDK Godot requis' }, () => {
  const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-gabi-variete-'));
  try {
    const jours = path.join(dossier, 'jours.json'), sortie = path.join(dossier, 'textes.json');
    fs.writeFileSync(jours, zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', 'gabi-demi-saison.json.br'))));
    const r = spawnSync(godot, ['--headless', '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'godot-gabi-variete.gd')],
      { encoding: 'utf8', timeout: 180000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: dossier, CD_GABI_JOURS: jours, CD_GABI_SORTIE: sortie } });
    const log = (r.stdout || '') + (r.stderr || '');
    assert.equal(r.status, 0, log.slice(-3000)); assert.doesNotMatch(log, /SCRIPT ERROR|Parse Error/u, log.slice(-3000));
    const lignes = JSON.parse(fs.readFileSync(sortie, 'utf8')), tableau = {};
    assert.ok(lignes.length >= 90, lignes.length + ' jours');
    assert.ok(lignes.every(l => l.stable), 'même jour, même texte ; modèle non modifié');
    const ecrans = Object.keys(lignes[0]).filter(k => !['jour', 'issue', 'score', 'stable', 'apres'].includes(k));
    for (const e of ecrans) {
      const l = lignes.map(x => x[e]);
      for (const t of l) {
        assert.ok(t.length > 10 && t.length <= 260, `${e} : ${t}`);
        assert.doesNotMatch(t, /[{}]|%[sd]|<null>|undefined|(?<!rendez-)\b(vous|votre|vos)\b|fictif/iu, `${e} : ${t}`);
      }
      tableau[e] = mesure(l);
      assert.equal(tableau[e].deSuite <= lignes.length * .1, true, `${e} : même texte deux jours de suite ${tableau[e].deSuite} fois`);
      assert.ok(tableau[e].plusRepete <= lignes.length * .3, `${e} : ${JSON.stringify(tableau[e])}`);
    }
    assert.ok(tableau.conseil.distincts >= lignes.length * .4, 'conseil du Bureau : ' + JSON.stringify(tableau.conseil));
    // Un mot par match : on le lit quand le score change ; le score est exact, une phrase ne revient jamais avant huit matchs.
    const matchs = lignes.filter((l, i) => l.apres && (i === 0 || lignes[i - 1].apres !== l.apres));
    for (const m of matchs) assert.ok(m.apres.includes(m.score), m.score + ' : ' + m.apres);
    const gabarits = matchs.map(m => m.apres.replace(/\d+-\d+/, '#').replace(/\p{Lu}[\p{L}-]+(?: \p{Lu}[\p{L}-]+)* XV/u, 'X'));
    gabarits.forEach((g, i) => assert.ok(!gabarits.slice(Math.max(0, i - 7), i).includes(g), 'même mot à moins de huit matchs : ' + g));
    console.log('GABI VARIETE ' + JSON.stringify(tableau));
  } finally { fs.rmSync(dossier, { recursive: true, force: true }); }
});
