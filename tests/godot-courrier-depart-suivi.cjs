'use strict';
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const assert = require('node:assert/strict');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

// Carrière préparée par le vrai moteur : trois joueurs suivis prennent leur retraite à la vraie bascule de saison (une lettre
// à trois cartes), puis un quatrième quitte le circuit en cours de saison (une lettre à une carte). Le vrai Godot rouvre cette
// partie. CD_DEPART_SUIVI_CAPTURES=<dossier> : captures (hors --headless).
function preparer(dossier) {
  const M = require('./helpers/carriere-monde.cjs');
  const { terminerCalendrier } = require('./helpers/calendrier-monde-synthetique.cjs');
  const ouvrir = () => M.ouvrir({ dataDir: dossier, journal: true, deferredCommits: true, savePolicy: 'mois', testVm: true, internationalCareer: false });
  let jeu = ouvrir();
  try {
    const run = src => jeu.bridge.vm.run(src);
    const lire = src => JSON.parse(run(`JSON.stringify(${src})`));
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 0, start: 'premiers-clubs' }));
    const ids = lire('S.clubs.slice(1,9).map(c=>c.players.filter(p=>p.age>=24&&p.age<=29).slice(0,2).map(p=>p.id)).flat()');
    const [a, b, c, reste, quatrieme] = ids;
    for (const id of [a, b, c, quatrieme]) jeu.call('suivi_epingler', { playerId: id, categorie: 'cibles' });
    jeu.call('suivi_epingler', { playerId: reste, categorie: 'jeunes' });
    for (const id of [a, b, c]) run(`(()=>{for(const c of S.clubs){const p=c.players.find(x=>x.id==='${id}');if(p)p.dev.retireAge=p.age;}})()`);
    run("nativeSystems.domain('listeSuivi').observe()");
    terminerCalendrier(jeu.bridge.vm);
    jeu.regler(jeu.call('next_season', { confirmed: true }));
    // En cours de saison : un joueur suivi disparaît du circuit, le relevé suivant (commande ordinaire) écrit sa lettre.
    run(`(()=>{for(const c of S.clubs)c.players=c.players.filter(p=>p.id!=='${quatrieme}');S.market=(S.market||[]).filter(p=>p.id!=='${quatrieme}');S.economy.freeAgents=S.economy.freeAgents.filter(p=>p.id!=='${quatrieme}');})()`);
    const jour = jeu.regler(jeu.call('snapshot')).meta.calendarToday;
    jeu.call('advance_day', { fromDate: jour });
    jeu.regler(jeu.call('snapshot'));
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir();
    const model = jeu.regler(jeu.call('snapshot'));
    const l = model.clubLife.clubMail.mails.filter(m => m.type === 'depart_suivi');
    assert.deepEqual(l.map(m => m.cartes.length).sort(), [1, 3], 'deux lettres : trois cartes, une carte');
    jeu.call('save');
  } finally { jeu.fermer(); }
}

test('Lettre de départ du suivi : Godot réel, une carte par joueur, sans bulle, à 1280 et 1920', {
  skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent',
  timeout: 1200000,
}, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-depart-suivi-'));
  preparer(profile);
  const graphique = !!process.env.CD_DEPART_SUIVI_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(graphique ? ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--max-fps', '120', '--path', 'native/godot',
    '--script', path.resolve(__dirname, 'godot-courrier-depart-suivi.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profile },
    encoding: 'utf8', windowsHide: true, timeout: 900000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim());
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error|ERROR:/);
  assert.match(output, /COURRIER DEPART SUIVI : [1-9][0-9]* contrôles, 0 échec/);
  fs.rmSync(profile, { recursive: true, force: true });
});
