'use strict';
// Revue de presse, articles de nos matchs (30/12/2026) : sur une saison réelle entière (carrière Monde, relevée du moteur), chaque joueur
// nommé a joué ce match, chaque chiffre cité est celui du moteur, les tournures tournent, les titres tiennent sur deux lignes au plus.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const zlib = require('node:zlib');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');

const lire = nom => JSON.parse(zlib.brotliDecompressSync(fs.readFileSync(path.join(__dirname, 'fixtures', nom))));

const RT = process.env.RUNNER_TEMP && path.join(process.env.RUNNER_TEMP, 'resultats'); if (RT) { process.env.CD_PRESSE_TEXTES = RT; process.env.CD_PRESSE_CAPTURES = RT; }
const moteur = process.env.CD_GODOT_EXECUTABLE, sauter = { skip: !moteur && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' };
const SAISONS = ['a', 'b', 'c'];   // trois clubs, trois saisons entières : 85 matchs
const captures = process.env.CD_PRESSE_CAPTURES;

function lancer(script, profil, modele, extra = {}, graphique = false) {
  const entree = path.join(profil, 'modele.json');
  fs.writeFileSync(entree, JSON.stringify(modele));
  const args = [...(graphique ? ['--display-driver', 'x11', '--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080'] : ['--headless']),
    '--audio-driver', 'Dummy', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, script)];
  const xvfb = graphique && !process.env.DISPLAY;
  const r = spawnSync(xvfb ? 'xvfb-run' : moteur, xvfb ? ['-a', '-s', '-screen 0 2560x1440x24', moteur, ...args] : args,
    { env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: profil, CD_PRESSE_MODELE: entree, ...extra }, encoding: 'utf8', timeout: 400000 });
  const journal = (r.stdout || '') + (r.stderr || '');
  if (r.error) throw r.error;
  assert.equal(r.status, 0, journal.split('\n').filter(l => /FAIL|ERROR/u.test(l)).join('\n') + journal.slice(-3000));
  assert.doesNotMatch(journal, /SCRIPT ERROR|Parse Error/u, journal.slice(-3000));
}

for (const nom of SAISONS) test('Revue de presse : nos joueurs, faits exacts et tournures variées (saison ' + nom + ')', sauter, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-presse-joueurs-'));
  try {
    const { modele, verite } = lire('presse-saison-' + nom + '.json.br'), sortie = path.join(profil, 'articles.json');
    lancer('godot-presse-joueurs.gd', profil, modele, { CD_PRESSE_SORTIE: sortie });
    if (process.env.CD_PRESSE_TEXTES) fs.copyFileSync(sortie, path.join(process.env.CD_PRESSE_TEXTES, 'presse-textes-' + nom + '.json'));
    if (RT) lancer('tmp-avant.gd', profil, modele, { CD_PRESSE_SORTIE: path.join(RT, 'presse-avant-' + nom + '.json') });
    controler(JSON.parse(fs.readFileSync(sortie, 'utf8')), modele, verite);
  } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});

test('Revue de presse : Journal, article et Historique entiers aux trois tailles, joueur cliquable', sauter, () => {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-presse-ecran-'));
  try { lancer('godot-presse-joueurs-ecran.gd', profil, lire('presse-saison-a.json.br').modele, {}, !!captures); } finally { fs.rmSync(profil, { recursive: true, force: true }); }
});

function controler(lu, modele, verite) {
  assert.deepEqual(lu.banques, [], 'chaque sujet a ses titres, ses chapeaux et ses citations');
  const nous = verite.club, matchs = verite.h;
  // Le moteur, ligne `detail` : [semaine, adversaire, compétition, minutes, note×10, essais, plaquages, mètres, homme du match, …, pour, contre].
  const feuille = r => {
    const k = r.pair[0] === nous ? 0 : 1, out = new Map();
    for (const [id, lignes] of Object.entries(verite.notes)) for (const l of lignes)
      if (l[1] === r.pair[1 - k] && String(l[2]) === String(r.competitionId) && l.at(-2) === r.score[k] && l.at(-1) === r.score[1 - k] && Math.abs(l[0] - r.week) <= 1)
        out.set(id, { essais: l[5], plaquages: l[6], metres: l[7], homme: l[8] === 1, pied: l[17] - 5 * l[5] });
    return out;
  };
  const texte = a => [a.titre, a.chapo, ...a.corps, a.citation].join(' ').replace(/\u00a0/gu, ' ');
  const nos = [];
  for (const [i, r] of matchs.entries()) {
    const a = lu.journal[i]?.find(x => x.match === r.fixtureId && x.sujet);
    assert.ok(a, 'chaque match du club a son article le soir même (' + r.fixtureId + ')');
    nos.push(a);
    const k = r.pair[0] === nous ? 0 : 1, f = feuille(r), t = texte(a);
    for (const j of a.joueurs) assert.ok(f.has(j.id) || ['premier_essai', 'debut'].includes(a.sujet), `${j.nom} a joué ce match : ${t}`);
    const vedette = f.get(a.joueurs[0]?.id);
    const dit = x => assert.ok(new RegExp(`(^|\\D)${x}(\\D|$)`, 'u').test(a.titre + ' ' + a.chapo), `${a.sujet} : ${x} attendu dans « ${a.titre} / ${a.chapo} »`);
    if (a.sujet === 'double') assert.equal(vedette.essais, 2, t);
    if (a.sujet === 'triple') { assert.ok(vedette.essais >= 3, t); dit(vedette.essais); }
    if (a.sujet === 'homme') assert.equal(vedette.homme, true, t);
    if (a.sujet === 'plaqueur') dit(vedette.plaquages);
    if (a.sujet === 'percees') dit(vedette.metres);
    // Tout « N plaquages » ou « N mètres » du texte est celui d'un joueur cité.
    for (const [mot, cle] of [['plaquages', 'plaquages'], ['mètres', 'metres'], ['points au pied', 'pied']]) for (const m of t.matchAll(new RegExp(`(\\d+) ${mot}`, 'gu')))
      assert.ok(a.joueurs.some(j => f.get(j.id)?.[cle] === Number(m[1])), `« ${m[0]} » lu sur la feuille d'un joueur cité : ${t}`);
    if (a.sujet === 'serie_marqueur' || a.sujet === 'jalon_essais') {
      const lignes = verite.notes[a.joueurs[0].id].filter(l => l[3] > 0), ici = lignes.findIndex(l => l[1] === r.pair[1 - k] && l.at(-2) === r.score[k] && l.at(-1) === r.score[1 - k]);
      let marque = 0; while (ici - marque >= 0 && lignes[ici - marque][5] > 0) marque++;
      if (a.sujet === 'serie_marqueur') { assert.ok(marque >= 3, t); dit(marque); } else dit(lignes.slice(0, ici + 1).reduce((s, l) => s + l[5], 0));
    }
    // Séries, première victoire, score.
    const issue = x => { const q = x.pair[0] === nous ? 0 : 1; return Math.sign(x.score[q] - x.score[1 - q]); };
    let suite = 0; while (suite <= i && issue(matchs[i - suite]) === issue(r)) suite++;
    if (a.sujet === 'serie_v') { assert.equal(issue(r), 1); dit(suite); }
    if (a.sujet === 'serie_d') { assert.equal(issue(r), -1); dit(suite); }
    if (a.sujet === 'premiere_victoire') assert.equal(matchs.slice(0, i).filter(x => issue(x) === 1).length, 0);
    if (a.sujet === 'record_points') assert.ok(matchs.slice(0, i).every(x => x.score[x.pair[0] === nous ? 0 : 1] < r.score[k]));
    assert.ok(t.includes(`${r.score[k]}-${r.score[1 - k]}`) || t.includes(`${r.score[1 - k]}-${r.score[k]}`) || (t.includes(String(r.score[k])) && t.includes(String(r.score[1 - k]))), 'score exact : ' + t);
    // Le même article dans l'Historique, une fois la saison avancée (capitaine et minute de mi-temps : dernier match seulement).
    const garde = lu.archives.flat().find(x => x.match === r.fixtureId && x.sujet);
    if (garde) assert.equal(garde.titre, a.titre, 'même titre au Journal et dans l’Historique');
  }
  // Français : aucun gabarit oublié, élisions et accords au singulier.
  const tous = [...lu.journal.flat(), ...lu.archives.flat()];
  for (const a of tous) {
    const t = texte(a);
    assert.doesNotMatch(t, /[{}]|%[sd]|  |<null>/u, 'gabarit rempli : ' + t);
    assert.doesNotMatch(t, /(^|[^\p{L}])[Dd]e (?=[AEIOUÀÂÉÈÊÎÔÛaeiouàâéèêîôû])/u, 'élision : ' + t);
    assert.doesNotMatch(t, /(^|\D)1 (points|essais|matchs|victoires|défaites|plaquages|mètres|semaines|pénalités)(?!\p{L})/u, 'singulier : ' + t);
    assert.doesNotMatch(t, / (de|à) (Le|Les) /u, 'article contracté : ' + t);
    assert.ok(a.lignes[0] <= 2 && a.lignes[1] <= 2, 'titre sur deux lignes au plus : ' + a.titre);
  }
  // Variété : jamais le même sujet nommé deux matchs de suite, une tournure ne revient qu'après les autres.
  for (let i = 1; i < nos.length; i++) if (nos[i].sujet !== 'simple') assert.notEqual(nos[i].sujet, nos[i - 1].sujet, 'sujet du titre : pas deux matchs de suite');
  const suites = matchs.map(r => lu.gabarits[r.fixtureId]);
  for (let i = 1; i < suites.length; i++) for (const g of suites[i]) assert.ok(!suites[i - 1].includes(g), 'tournure reprise deux matchs de suite : ' + g);
  const nommes = nos.filter(a => a.joueurs.length).length;
  assert.ok(nommes >= nos.length * 0.7, `articles qui nomment un joueur : ${nommes}/${nos.length}`);
  assert.ok(new Set(nos.map(a => a.sujet)).size >= 6, 'au moins six sujets différents dans la saison');
  console.log('PRESSE JOUEURS : ' + JSON.stringify({ matchs: nos.length, nommes, ...mesure(nos.map(a => a.titre)), sujets: compter(nos.map(a => a.sujet)) }));
}

const compter = liste => liste.reduce((o, x) => (o[x] = (o[x] || 0) + 1, o), {});
const mesure = titres => ({ titres: titres.length, differents: new Set(titres).size, plusRepete: Math.max(...Object.values(compter(titres))) });
