'use strict';
// Fenêtres de la fiche d'un club, onglets d'un prêté (et d'un emprunté), note du conseil avant le premier bilan.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis'); process.exit(2); }
Object.assign(process.env, { CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0' });
const M = require('../tests/helpers/carriere-monde.cjs');
const sortie = path.resolve(process.env.CD_FC_OUTPUT || 'temp/captures-fiches-club'); fs.mkdirSync(sortie, { recursive: true });
const textes = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-fc-textes-')), profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-fc-'));
const ecrire = (jeu, nom) => fs.writeFileSync(path.join(textes, nom), jeu.call('export').meta.exportText);
const infos = {};
{
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
  M.creer(jeu, 7);
  const c = (jeu.call('prets_entrants_sheet').pretsEntrantsSheet.candidats || []).filter(x => x.parts.find(p => p.part === 75)?.blocage === null);
  const oui = c.find(x => jeu.brut('pret_entrant_demander', { playerId: x.id, part: 75, duree: 8 }).model?.meta.pretEntrant?.accepte);
  infos.emprunte = oui?.id || ''; ecrire(jeu, 'juillet.txt'); jeu.fermer();
}
{
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true });
  M.creer(jeu, 7);
  const f = jeu.call('prets_sheet').pretsSheet, choix = [];
  for (const [id, par] of Object.entries(f.reponses)) for (const [club, r] of Object.entries(par)) if (!r.blocage && r.temps !== 'appoint') choix.push({ id, club: +club, r });
  choix.sort((a, b) => Number(b.r.rappel) - Number(a.r.rappel));
  const p = choix.find(x => jeu.brut('pret_pro_conclure', { playerId: x.id, club: x.club }).ok);
  infos.prete = p.id; infos.accueil = p.club;
  let m; for (let i = 0; i < 2; i++) m = jeu.regler(jeu.call('finish_round'));
  ecrire(jeu, 'pret0.txt');
  m = M.jouer(jeu, m, 7); ecrire(jeu, 'pret1.txt'); jeu.fermer();
}
console.log('FC infos', JSON.stringify(infos));
fs.writeFileSync(path.join(textes, 'infos.json'), JSON.stringify(infos));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-fiches-club.gd')],
  { env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_GODOT_DATA_DIR: profil, CD_FC_OUTPUT: sortie, CD_FC_TEXTES: textes }, encoding: 'utf8', timeout: 2100000, maxBuffer: 1 << 28 });
const j = (r.stdout || '') + (r.stderr || '');
console.log(j.split('\n').filter(l => /^FC|SCRIPT ERROR|Parse Error|^ERROR|^\s+at: /.test(l)).slice(0, 200).join('\n'));
process.exit(!r.error && /FC : [1-9]\d* captures/.test(j) && !/SCRIPT ERROR|Parse Error|FC-ALERTE/.test(j) ? 0 : 1);
