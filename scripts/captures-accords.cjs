'use strict';
// Entretiens, accords, affaire perdue et confirmation du sponsor (branche de captures, jamais dans la PR).
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const M = require('../tests/helpers/carriere-monde.cjs');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const sortie = path.resolve(process.env.CD_ACC_OUTPUT || 'temp/captures-accords'); fs.mkdirSync(sortie, { recursive: true });
const neuf = profil => {
  const jeu = M.ouvrir({ dataDir: profil, mandatoryPress: false, testVm: true });
  try {
    jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    const run = s => jeu.bridge.vm.run(s), lire = s => JSON.parse(run('JSON.stringify(' + s + ')'));
    const conc = o => run('Object.assign(nativeAffairesReglages.concurrence,' + JSON.stringify(o) + ')');
    run(`calInterclub=()=>({ouverte:true,reouverture:null,raison:'',note:''});S.budgetTransferts.enveloppe=8e6;club().cash=3e7`);
    run('for(const p of club().players){p.rating=Math.min(95,p.rating+6);if(p.dev.potential<p.rating)p.dev.potential=p.rating;}');
    const c = lire(`(()=>{const m=nativeSystems.domain('interclubMarket');return m.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee>=300000&&c.fee<=2e6).map(c=>{const dv=m.devisVendeur(c.id,c.clubId);return {id:c.id,sellerId:c.clubId,plancher:dv.plancher,n:m.rivauxDetail(dv).length};}).filter(c=>c.n>0&&careerContractYears(S.clubs[c.sellerId].players.find(p=>p.id===c.id))>=1).slice(0,6);})()`);
    const offre = x => jeu.call('affaire_offre', { playerId: x.id, sellerId: x.sellerId, fee: Math.ceil(x.plancher / 5000) * 5000 }).meta.affaire;
    const contrat = b => { let d = jeu.call('affaire_devis_contrat', { id: b.id }).meta.devis.agent.demande;
      for (let k = 0; k < 3 && b.rival?.statut !== 'en_lice' && b.statut === 'a_traiter' && b.etape === 3; k++) { b = jeu.call('affaire_contrat', { id: b.id, salaire: Math.max(1000, Math.min(100000, d.salaire)), saisons: d.saisons }).meta.affaire; if (b.agent?.demande) d = b.agent.demande; } return b; };
    conc({ probaBase: { club: 1, contrat: 0 }, probaMax: 1 });
    const r1 = offre(c[0]);
    conc({ probaBase: { club: 0, contrat: 1 }, probaParRival: 0, probaParBesoin: 0 });
    const r2 = contrat(offre(c[1]));
    conc({ probaBase: { club: 0, contrat: 0 }, probaParRival: 0, probaParBesoin: 0 });
    const achat = contrat(offre(c[2]));
    let libre = '';
    for (const p of jeu.call('snapshot').market.filter(p => /Ailier|Centre|ligne/u.test(p.pos))) { try { const d = jeu.brut('affaire_devis_contrat', { playerId: p.id }); if (!d.ok || d.model.meta.devis.refus.length) continue; libre = jeu.call('affaire_contrat', { playerId: p.id, ...d.model.meta.devis.agent.demande }).meta.affaire.id; break; } catch (e) { console.log('note', e.message); } }
    jeu.call('save');
    return { mode: 'neuf', libre, reponse: r1.id, contrat: r2.id, achat: achat.id, etats: [r1, r2, achat].map(x => [x.statut, x.etape, x.rival?.statut]) };
  } finally { jeu.fermer(); }
};
const joue = profil => {
  const jeu = M.ouvrir({ dataDir: profil, testVm: true, hebdomadaire: true });
  try {
    const model = M.creer(jeu);
    const libres = model.market.filter(p => { const r = jeu.brut('affaire_devis_contrat', { playerId: p.id }); return r.ok && !r.model.meta.devis.refus.length; }).slice(0, 2);
    const negocier = p => { const d = jeu.call('affaire_devis_contrat', { playerId: p.id }).meta.devis; return jeu.call('affaire_contrat', { playerId: p.id, ...d.agent.demande }).meta.affaire; };
    const signe = negocier(libres[0]); jeu.call('affaire_signer', { id: signe.id });
    M.jusquAuMatch(jeu, jeu.call('snapshot'));
    jeu.bridge.vm.run(`(()=>{const p=player(${JSON.stringify(signe.playerId)});p.injury=0;S.trained=true;S.manager.delegation.matchLineup=false;const slot=POS.findIndex((_,i)=>slotEligible(p,i));const f=buildSheet(club(),POS.map((_,i)=>i===slot?p.id:null));S.lineup=f.lineup;S.reserves=f.bench;})()`);
    M.jouerLeMatch(jeu, jeu.call('snapshot'));
    jeu.bridge.vm.run('club().players[4].injury=6;club().players[20].injury=3;club().players[11].injury=2');
    try { negocier(libres[1]); } catch (e) { console.log('note', e.message); }
    jeu.bridge.vm.run("for(const p of club().players)if(/BOOTH/i.test(p.name))p.injury=0");
    const cm = jeu.call('snapshot').clubLife.clubMeetings; console.log('ACCORDS réunions', JSON.stringify({ scene: !!cm?.scene, file: cm?.queue?.length }));
    jeu.call('save');
    return { mode: 'joue', signe: signe.id };
  } finally { jeu.fermer(); }
};
let rouge = 0;
for (const [nom, prep] of [['joue', joue]]) {
  const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-accords-'));
  try {
    const attendu = prep(profil); console.log('ACCORDS prêt', JSON.stringify(attendu));
    const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120', '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-accords.gd')], {
      encoding: 'utf8', timeout: 1500000, maxBuffer: 1 << 28, env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1', CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil, CD_HARNAIS_NEGO_CLASSIQUE: '1', CD_ACC_OUTPUT: sortie, CD_ACC_ATTENDU: JSON.stringify(attendu) } });
    const j = (r.stdout || '') + (r.stderr || '');
    console.log(j.split('\n').filter(l => /^ACCORDS|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).slice(0, 200).join('\n'));
    if (r.error || /SCRIPT ERROR|Parse Error|ACCORDS-ALERTE/.test(j) || !/ACCORDS : [1-9]/.test(j)) rouge = 1;
  } catch (e) { rouge = 1; console.log('ACCORDS-ALERTE', nom, e.stack); }
  finally { fs.rmSync(profil, { recursive: true, force: true }); }
}
process.exit(rouge);
