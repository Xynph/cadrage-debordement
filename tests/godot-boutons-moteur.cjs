'use strict';
// Commandes du moteur restées longtemps sans bouton (22/12/2026), dans le vrai jeu, carrière Monde (club d'Élite 7) :
//  - fiche joueur : « Lui donner ce rôle » (set_player_role) ;
//  - Effectif › Prêts : liste des prêts, accepter et refuser une offre (pret_pro_lister / accepter / refuser) ;
//  - fiche d'un jeune appelé : « Le rendre au centre » (espoir_rendre) ;
//  - joueur qui demande à partir : statut de l'Effectif et de l'onglet Contrat.
// CD_BOUTONS_CAPTURES=<dossier> (+ CD_BOUTONS_TAILLE=LxH) : captures.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');

const PILIER_GAUCHE_MANQUANT = `(()=>{const c=S.clubs[S.club],starter=S.lineup[0];for(const p of c.players)if(p.id!==starter&&(p.pos==='Pilier gauche'||p.nationaleQualifications?.includes('Pilier gauche')))p.injury=3;S.reserves[1]=null;S.trained=true;})()`;

function preparer(sortie) {
  const jeu = M.ouvrir({ testVm: true, hebdomadaire: true, rolesPromis: true });
  const lire = x => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + x + ')'));
  try {
    M.creer(jeu, 7);
    const libres = lire('(()=>{const h=new Set([...S.lineup,...S.reserves]);return S.clubs[S.club].players.filter(p=>!h.has(p.id)&&!p.injury&&p.contractEnd>S.season).sort((a,b)=>b.rating-a.rating||(a.id<b.id?-1:1)).slice(0,8).map(p=>p.id);})()');
    for (const id of libres.slice(0, 6)) jeu.call('pret_pro_lister', { playerId: id, oui: true });
    // Deux offres acceptables au moins, pour deux joueurs différents.
    const offres = () => (jeu.call('prets_sheet').pretsSheet.offres || []).filter((o, i, t) => o.blocage === null && t.findIndex(x => x.joueur === o.joueur && x.blocage === null) === i);
    // … une semaine où le club joue (on n'appelle un jeune que pour une rencontre).
    const rencontre = () => lire('!!CDWorldCareer.matchFixture(S)');
    for (let w = 0; w < 10 && (offres().length < 2 || !rencontre()); w++) jeu.regler(jeu.call('finish_round'));
    const deux = offres().slice(0, 2);
    assert.equal(deux.length, 2, 'deux offres');
    const pris = new Set(deux.map(o => o.joueur));
    const part = lire('S.clubs[S.club].players.filter(p=>!p.espoirLoan&&!p.injury&&p.contractEnd>S.season).map(p=>p.id)').find(id => !pris.has(id));
    // Demande de départ posée telle que la règle l'écrit (tests/role-promis.cjs la fait venir match après match).
    jeu.bridge.vm.run(`(()=>{const p=S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(part)});roleContratPoser(p,'titulaire',false);p.rolePromis={club:S.club,fin:p.contractEnd,n:9,ok:0,palier:3,ep:S.season+':3',depart:'demande'};})()`);
    // Plus de pilier gauche remplaçant apte chez les pros : un jeune du centre est appelé pour la place 17.
    jeu.bridge.vm.run(PILIER_GAUCHE_MANQUANT);
    const place = jeu.call('snapshot').selection.espoirs?.slots?.[0];
    assert.ok(place, 'une place pour un jeune');
    const jeune = place.candidates[0].id;
    jeu.call('espoir_appeler', { assignments: [{ slot: 16, playerId: jeune }] });
    fs.writeFileSync(sortie, jeu.call('export').meta.exportText);
    return { accepter: deux[0].joueur, refuser: deux[1].joueur, part, jeune };
  } finally { jeu.fermer(); }
}

test('Boutons des commandes du moteur (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-boutons-godot-'));
  const exportPath = path.join(profile, 'carriere.json');
  const cas = preparer(exportPath);
  console.log('INFO ' + JSON.stringify(cas));
  const captures = process.env.CD_BOUTONS_CAPTURES;
  const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
    ...(captures ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
    '--script', path.resolve(__dirname, 'godot-boutons-moteur.gd'),
  ], {
    env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profile, 'donnees'), CD_BOUTONS_EXPORT: exportPath, CD_BOUTONS_CAS: JSON.stringify(cas) },
    encoding: 'utf8', windowsHide: true, timeout: 600000,
  });
  const output = (result.stdout || '') + (result.stderr || '');
  console.log(output.trim().split('\n').filter(l => /BOUTONS|FAIL|ERROR|INFO/.test(l)).join('\n'));
  if (result.error) throw result.error;
  assert.equal(result.status, 0, output.slice(-6000));
  assert.match(output, /BOUTONS \d+ controles, 0 echec/);
  assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
  fs.rmSync(profile, { recursive: true, force: true });
});
