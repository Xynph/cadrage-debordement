'use strict';
// Planificateur › « Après le 1er juillet » dans le vrai jeu (tests/godot-planificateur-juillet.gd) : carrière Monde réelle (club 102)
// où le moteur a vraiment : une prolongation en négociation (contre-offre de l'agent), un pré-contrat signé pour une arrivée au
// 1er juillet, des joueurs en fin de contrat. Le tableau lit la projection de l'alerte « Effectif au 1er juillet » (commande de
// lecture `effectif_juillet`) ; « Prolonger » ouvre la négociation existante ; au retour le tableau se relit.
// CD_PJ_CAPTURES=<dossier> (+ CD_PJ_GRAPHICS=1, rendu graphique) : captures 1280×720 et 1920×1080.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { test } = require('node:test');
const M = require('./helpers/carriere-monde.cjs');
const R = require('../native/engine/calendrier-mutations.json');

function preparer(sortie) {
  const jeu = M.ouvrir({ testVm: true });
  try {
    M.creer(jeu, 102);
    const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    // Pré-contrat réel : un joueur d'un autre club en fin de contrat rejoindra le club le 1er juillet (période simulée ouverte).
    jeu.bridge.vm.run('club().cash=Math.max(club().cash,9e6)');
    jeu.bridge.vm.run('(()=>{const e=budgetTransfertsEtat(true);e.enveloppe=Math.max(e.enveloppe,5e6);})()');
    const avantMois = R.preContrats.moisAvantFin;
    R.preContrats.moisAvantFin = 12;
    let pre = '';
    try {
      const marche = lire("nativeSystems.domain('interclubMarket').project()");
      const c = marche.candidates.filter(x => x.preContract?.available).sort((a, b) => a.preContract.premium - b.preContract.premium || (a.id < b.id ? -1 : 1))[0];
      if (c) {
        const r = jeu.brut('precontract_offer', { playerId: c.id, sellerId: c.clubId, salary: c.preContract.salary, years: 1, confirmed: true });
        if (r.ok) pre = c.id;
      }
    } finally { R.preContrats.moisAvantFin = avantMois; }
    // Vraie offre de prolongation au salaire plancher : l'agent fait une contre-offre (négociation en cours).
    const info = lire(`({plancher:typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000,
      joueurs:S.clubs[S.club].players.filter(p=>p.contractEnd===S.season).map(p=>{const annees=Math.max(1,p.contractEnd-contractBase()+2);
        return {id:p.id,annees,demande:reservationWage(p,'renew',annees)};}).sort((a,b)=>b.demande-a.demande)})`);
    const cible = info.joueurs.find(j => j.demande > info.plancher);
    if (!cible) return { nego: '', pre, libre: '', salaire: 0, annees: 0 };
    const model = jeu.call('extend_contract', { playerId: cible.id, salary: info.plancher, years: cible.annees, confirmed: true });
    const nego = model.squad.find(p => p.id === cible.id)?.renewal?.negotiation?.status === 'counter' ? cible.id : '';
    // Un autre joueur en fin de contrat, sans négociation : « Prolonger » le concerne (et le test le prolonge vraiment).
    const autre = info.joueurs.find(j => j.id !== cible.id && j.demande > 0);
    // Un vrai trou à l'arrière (comme pour l'alerte) : tous ceux qui tiennent le poste finissent leur contrat, le centre n'a personne de prêt.
    jeu.bridge.vm.run(`(function(){const c=S.clubs[S.club],tient=p=>CDFamiliarite.niveaux(p,nativePositionAptitudes.structure(p))[14]>=3;for(const p of c.players.filter(tient))if(!(S.economy.talks&&S.economy.talks[talkKey(p.id,'renew')]))p.contractEnd=S.season;S.development.academy=S.development.academy.filter(p=>!tient(p));})()`);
    fs.writeFileSync(sortie, jeu.call('export').meta.exportText);
    return { nego, pre, libre: autre?.id || '', salaire: autre ? Math.ceil(autre.demande) : 0, annees: autre?.annees || 0 };
  } finally { jeu.fermer(); }
}

test('Planificateur › Après le 1er juillet : qui reste, part, arrive, trous par poste, Prolonger (carrière Monde)', { skip: !process.env.CD_GODOT_EXECUTABLE && 'SDK Godot requis : CD_GODOT_EXECUTABLE absent' }, () => {
  const profile = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-plan-juillet-'));
  try {
    const exportPath = path.join(profile, 'carriere.json');
    const ids = preparer(exportPath);
    assert.ok(ids.nego, 'un joueur en négociation (contre-offre de l’agent)');
    assert.ok(ids.libre, 'un autre joueur en fin de contrat');
    assert.ok(ids.pre, 'un pré-contrat signé pour le 1er juillet');
    const captures = process.env.CD_PJ_CAPTURES || '';
    const graphique = process.env.CD_PJ_GRAPHICS === '1' || !!captures;
    const result = spawnSync(process.env.CD_GODOT_EXECUTABLE, [
      ...(graphique ? [] : ['--headless']), '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'),
      '--script', path.resolve(__dirname, 'godot-planificateur-juillet.gd'),
    ], {
      env: { ...process.env, CD_NODE_EXECUTABLE: process.env.CD_NODE_EXECUTABLE || process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: path.join(profile, 'donnees'),
        CD_PJ_EXPORT: exportPath, CD_PJ_NEGO: ids.nego, CD_PJ_PRE: ids.pre, CD_PJ_LIBRE: ids.libre, CD_PJ_SALAIRE: String(ids.salaire), CD_PJ_ANNEES: String(ids.annees), CD_PJ_CAPTURES: captures },
      encoding: 'utf8', windowsHide: true, timeout: 480000,
    });
    const output = (result.stdout || '') + (result.stderr || '');
    fs.writeFileSync(path.join(profile, 'godot.log'), output);
    console.log(output.trim().split('\n').filter(l => /PLANIFICATEUR JUILLET|FAIL|ERROR/.test(l)).join('\n'));
    if (result.error) throw result.error;
    assert.equal(result.status, 0, output.slice(-6000));
    assert.doesNotMatch(output, /SCRIPT ERROR|Parse Error/);
    assert.match(output, /PLANIFICATEUR JUILLET : \d+ contrôles ; 0 échec/);
  } finally { fs.rmSync(profile, { recursive: true, force: true }); }
});
