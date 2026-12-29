'use strict';
// Masse tenue (décision de Léo du 29/12/2026) : aucun club géré ne dépasse ce qu'il s'autorise en salaires, ni à la création,
// ni après les prolongations du 1er juillet, ni après sa fenêtre de recrutement. Sans la marque `masseTenue` (ancienne ligne de
// journal), les règles d'avant se rejouent. Carrière Monde (world-champ).
const assert = require('node:assert/strict');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 29 }));
  const run = src => jeu.bridge.vm.run(src), lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
  const CLUBS = `S.clubs.filter(c=>c.id!==S.club).map(c=>({id:c.id,ligue:budgetLigue(c.id),masse:aiRosterPayroll(c),max:Math.min(aiRosterWageLimit(c),aiRosterLeagueCap(c)),n:c.players.length,cash:c.cash}))`;
  const dessus = L => L.filter(c => c.masse > c.max).map(c => `${c.ligue} ${c.id} : ${c.masse}/${c.max}`);
  assert.deepEqual(dessus(lire(CLUBS)), [], 'À la création, aucun club géré au-dessus de sa limite');

  run('globalThis.__depart=JSON.stringify(S)');
  // Fin de saison : un contrat sur deux s'achève ; les prolongations du 1er juillet passent.
  const juillet = ancien => {
    run(`S=JSON.parse(__depart);globalThis.nativeAncienMasseTenue=${ancien};
      for(const c of S.clubs)if(c.id!==S.club)c.players.forEach((p,i)=>{p.contractEnd=S.season+(i%2);});
      globalThis.__xv=Object.fromEntries(S.clubs.filter(c=>c.id!==S.club).map(c=>[c.id,c.players.filter(p=>p.age+1<p.dev.retireAge).sort((a,b)=>roleNote(b)-roleNote(a)||a.id.localeCompare(b.id)).slice(0,10).map(p=>p.id)]));
      globalThis.__salaires=Object.fromEntries(S.clubs.flatMap(c=>c.players.map(p=>[p.id,p.salary])));
      calContratsIAJuillet();`);
    const r = { clubs: lire(CLUBS), partis: lire(`S.clubs.filter(c=>c.id!==S.club&&c.cash>1e6).flatMap(c=>__xv[c.id].filter(id=>!c.players.some(p=>p.id===id)))`),
      baisses: lire(`S.clubs.filter(c=>c.id!==S.club).flatMap(c=>c.players.filter(p=>__salaires[p.id]&&p.salary<Math.min(__salaires[p.id],Math.max(aiRosterFloorWage(c),__salaires[p.id]*.85))-.5).map(p=>[c.id,__salaires[p.id],p.salary]))`) };
    run('delete globalThis.nativeAncienMasseTenue');
    return r;
  };
  const avant = juillet(true), apres = juillet(false);
  assert.ok(dessus(avant.clubs).length >= 10, 'Règle d’avant : des clubs dépassent leur limite après leurs prolongations (' + dessus(avant.clubs).length + ')');
  assert.deepEqual(dessus(apres.clubs), [], 'Prolongations du 1er juillet : aucun club géré au-dessus de sa limite');
  assert.deepEqual(apres.partis, [], 'Aucun cadre perdu pour tenir la masse dans un club qui a de quoi prolonger');
  assert.deepEqual(apres.baisses, [], 'Personne ne prolonge à plus de 15 % de baisse, ni sous le plancher du championnat');
  const taille = (r, l) => { const L = r.clubs.filter(c => c.ligue === l); return L.reduce((n, c) => n + c.n, 0) / L.length; };
  for (const l of ['nationale', 'champ', 'jlo-d2', 'accession']) assert.ok(taille(apres, l) >= taille(avant, l) - 2, `${l} : effectifs du même ordre (${taille(avant, l).toFixed(1)} → ${taille(apres, l).toFixed(1)})`);

  // Fenêtre d'hiver : une recrue entre sous la limite, au besoin contre un remplaçant.
  run(`S=JSON.parse(__depart);S.round=13;S.economy.aiRecruitmentWindow=null;for(const c of S.clubs)if(c.id!==S.club)c.cash+=3000000;aiRosterRecruitmentWeek();`);
  const signatures = lire('S.aiRoster.reports.filter(r=>r.season===S.season).reduce((n,r)=>n+r.recruited,0)');
  assert.ok(signatures > 0, 'Les clubs gérés recrutent encore à la fenêtre');
  assert.deepEqual(dessus(lire(CLUBS)), [], 'Fenêtre de recrutement : aucun club géré au-dessus de sa limite');

  // En pleine saison, blessures en cascade : les renforts d'urgence complètent la feuille sans dépasser la limite.
  const urgence = ancien => {
    run(`S=JSON.parse(__depart);globalThis.nativeAncienMasseTenue=${ancien};
      for(const c of S.clubs)if(['nationale','champ'].includes(budgetLigue(c.id))&&c.id!==S.club){
        c.players.filter(p=>naturalSlot(p,2)||naturalSlot(p,0)).forEach(p=>{p.injury=8;});S.aiRoster.academies.find(a=>a.clubId===c.id).players=[];CDFranceCareer.ensureAISheet(c);}`);
    const r = lire(CLUBS).filter(c => ['nationale', 'champ'].includes(c.ligue)), feuilles = lire(`S.clubs.filter(c=>c.id!==S.club&&['nationale','champ'].includes(budgetLigue(c.id))).every(c=>{const s=buildSheet(c);return [...s.lineup,...s.bench].filter(Boolean).length===23})`);
    run('delete globalThis.nativeAncienMasseTenue');
    return { clubs: r, feuilles };
  };
  const urgenceAvant = urgence(true), urgenceApres = urgence(false);
  assert.ok(dessus(urgenceAvant.clubs).length > 0, 'Règle d’avant : un renfort d’urgence à 2 000 € par semaine fait dépasser la limite');
  assert.equal(urgenceApres.feuilles, true, 'Feuilles de match complètes');
  assert.deepEqual(dessus(urgenceApres.clubs), [], 'Renforts d’urgence : aucun club géré au-dessus de sa limite');
  console.log(`masse des clubs gérés : OK (${dessus(avant.clubs).length} dépassements avant la règle, 0 après, ${signatures} recrues d’hiver)`);
} finally { jeu.fermer(); }
