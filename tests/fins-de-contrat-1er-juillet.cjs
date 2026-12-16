'use strict';
// Fins de contrat et prêts au 1er juillet (décisions de Léo du 16/12/2026), Castres (club 9) : le joueur en fin de contrat non
// prolongé est libre le 1er juillet (club du manager comme clubs gérés), les prêts du centre et ceux des clubs gérés rentrent ce
// jour-là, la bascule ne refait rien, et le récap de fin de saison permet encore de reprendre un joueur parti.
if (!process.execArgv.some(a => a.startsWith('--max-old-space-size'))) {
  const r = require('node:child_process').spawnSync(process.execPath, ['--max-old-space-size=4096', ...process.execArgv, __filename, ...process.argv.slice(2)], { stdio: 'inherit' });
  process.exit(r.status ?? 1);
}
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');
const J = require('./helpers/mouvements-juillet.cjs');

const CLUB = 9;

test('Le 1er juillet : fins de contrat libérées, prêts du centre et des clubs gérés rentrés, rien refait à la bascule', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const vm = () => jeu.bridge.vm;
  const L = J.lire(jeu);
  const run = s => { const r = vm().run(s); jeu.call('save'); return r; };
  try {
    let model = creer(jeu, CLUB);
    const saison = L('S.season');
    // Sans délégation des contrats : sinon le directeur sportif prolonge les joueurs que l'essai laisse expirer.
    run('club().cash=Math.max(club().cash,20e6);S.manager.delegation.contracts=false');
    const centre = (c, q = {}) => { model = jeu.call(c, { ...model.clubLife.academyPathways.context, ...q, confirmed: true }); };
    centre('academy_activate');
    const jeune = L(`(()=>{const c=club(),p=S.development.academy.find(q=>q.age>=18);S.development.academy=S.development.academy.filter(q=>q!==p);
      Object.assign(p,{academy:false,age:20,salary:1200,contractEnd:S.season+2});c.players.push(p);return p.id;})()`);
    jeu.call('save');
    J.semaine(jeu);
    model = jeu.regler(jeu.call('snapshot'));
    let hote = null;
    for (const h of model.clubLife.academyPathways.loanClubs) {
      try { centre('academy_loan', { playerId: jeune, to: h.id }); hote = h.id; break; } catch (e) { model = jeu.call('snapshot'); }
    }
    assert.ok(hote !== null, 'un prêt du centre');

    // Veille de la dernière semaine (28 juin).
    preparerFin(jeu, { derniereSemaine: true });
    // Trois joueurs du club en fin de contrat : un qui reste sans prolongation, un prolongé, un pris au récap plus tard.
    const pose = L(`(()=>{
      const c=club(),libre=c.players.filter(p=>!p.espoirLoan&&p.id!=='${jeune}'&&p.dev&&p.age+3<p.dev.retireAge).slice(0,2);
      for(const p of libre)p.contractEnd=S.season;
      const garde=c.players.find(p=>!libre.includes(p)&&!p.espoirLoan&&p.id!=='${jeune}');garde.contractEnd=S.season+2;
      // Prêt d'un club géré : un joueur passe d'un club à un autre jusqu'à la fin de saison.
      const gere=S.clubs.filter(x=>x.id!==S.club),de=gere[0],vers=gere[1];
      const q=de.players.find(p=>p.contractEnd>S.season&&p.dev&&p.age+3<p.dev.retireAge);
      de.players=de.players.filter(p=>p!==q);vers.players.push(q);
      S.clubDirections.loans.push({playerId:q.id,from:de.id,to:vers.id,until:S.season});
      return {libre:libre.map(p=>p.id),garde:garde.id,pretIA:{id:q.id,de:de.id,vers:vers.id}};
    })()`);
    jeu.call('save');
    // Fin de carrière : il prend sa retraite à la bascule, il ne devient pas libre.
    const fins = () => L(`club().players.filter(p=>p.contractEnd<=S.season&&!p.espoirLoan&&!(p.dev&&p.age+1>=p.dev.retireAge)).length`);
    const finsIA = () => L(`S.clubs.filter(c=>c.id!==S.club).reduce((n,c)=>n+c.players.filter(p=>p.contractEnd<=S.season&&!p.espoirLoan&&!(p.dev&&p.age+1>=p.dev.retireAge)).length,0)`);
    const club9 = () => L('club().players.map(p=>p.id)');
    assert.ok(finsIA() > 50, 'des fins de contrat chez les clubs gérés');
    assert.equal(club9().includes(jeune), false, 'le jeune est prêté avant le 1er juillet');

    J.semaine(jeu);
    assert.ok(L('CDWorldCareer.calendarToday(S)') > (2026 + saison) + '-07-01', '1er juillet franchi');

    // Club du manager : les non-prolongés sont libres, le prolongé reste, le prêté du centre est revenu.
    for (const id of pose.libre) {
      assert.equal(club9().includes(id), false, 'fin de contrat : parti le 1er juillet ' + id);
      assert.deepEqual(L(`(()=>{const p=S.economy.freeAgents.find(q=>q.id==='${id}');return p?[p.contractEnd,S.market.some(q=>q.id===p.id)]:null;})()`), [null, true], 'libre et sur le marché');
    }
    assert.ok(club9().includes(pose.garde), 'le prolongé reste');
    assert.equal(fins(), 0, 'plus aucune fin de contrat échue au club');
    assert.ok(club9().includes(jeune), 'le prêté du centre est revenu');
    assert.equal(L('(S.v78to81?.loans||[]).filter(l=>l.season===S.season).length'), 0);
    // Clubs gérés : contrats réglés, prêt rentré.
    assert.equal(finsIA(), 0, 'clubs gérés : plus aucune fin de contrat non réglée');
    assert.equal(L(`S.clubs[${pose.pretIA.de}].players.some(p=>p.id==='${pose.pretIA.id}')||S.economy.freeAgents.some(p=>p.id==='${pose.pretIA.id}')`), true, 'le prêté d’un club géré est rentré (ou libéré)');
    assert.equal(L(`S.clubs[${pose.pretIA.vers}].players.some(p=>p.id==='${pose.pretIA.id}')`), false);
    assert.equal(L('S.clubDirections.loans.filter(l=>l.until<=S.season).length'), 0);
    // Aucun doublon (effectifs et libres), effectifs suffisants, masse de Finances = effectif.
    assert.deepEqual(L(`(()=>{const v=new Set(),d=[];for(const p of [...S.clubs.flatMap(c=>c.players),...S.economy.freeAgents]){if(v.has(p.id))d.push(p.id);v.add(p.id);}return d;})()`), [], 'aucun joueur en double');
    assert.ok(L('Math.min(...S.clubs.map(c=>c.players.length))') >= 23, 'aucun club sous 23 joueurs');
    const masse = () => { const c = J.controler(jeu, 'masse'); assert.equal(c.ecart, 0, 'masse Finances ' + c.annuelle + ' ≠ ' + c.masse * 52); };
    masse();
    jeu.bridge.vm.run('validateCareer(S)');

    // Sauvegarde puis rechargement : même état.
    const etat = J.empreinte(jeu);
    reprendre(jeu);
    assert.deepEqual(J.empreinte(jeu), etat, 'état identique après rechargement');

    // Récap : les partis du 1er juillet y sont encore, et « Prolonger » les reprend au passage de saison.
    model = jeu.regler(jeu.call('snapshot'));
    assert.equal(model.meta.phase, 'ended');
    const recap = model.seasonRecap;
    for (const id of pose.libre) {
      assert.ok(recap.contracts.some(c => c.id === id), 'au récap des contrats : ' + id);
      assert.ok(recap.soiree.departs.some(c => c.id === id && c.raison === 'contrat'), 'annoncé parmi les départs : ' + id);
    }
    const [repris, parti] = pose.libre;
    jeu.call('recap_contract', { playerId: repris, choice: 'prolonger' });
    // La demande est acceptée telle quelle (le marchandage n'est pas l'objet de l'essai).
    vm().run(`{const s=reservationWage;reservationWage=(j,m,a)=>j.id==='${repris}'?1000:s(j,m,a);}`);
    jeu.regler(jeu.call('next_season', { confirmed: true }));
    assert.equal(L('S.season'), saison + 1);
    assert.ok(club9().includes(repris), 'repris au récap');
    assert.ok(L(`club().players.find(p=>p.id==='${repris}').contractEnd`) >= saison + 1);
    assert.equal(club9().includes(parti), false, 'l’autre reste parti');
    assert.ok(club9().includes(jeune));
    assert.deepEqual(L(`(()=>{const v=new Set(),d=[];for(const p of [...S.clubs.flatMap(c=>c.players),...S.economy.freeAgents]){if(v.has(p.id))d.push(p.id);v.add(p.id);}return d;})()`), [], 'aucun doublon après la bascule');
    masse();
    jeu.bridge.vm.run('validateCareer(S)');
  } finally { jeu.fermer(); }
});

test('Ligne de journal sans la marque `finsJuillet` : fins de contrat et prêts attendent la bascule, comme avant', { timeout: 900000 }, () => {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true, journal: true, savePolicy: 'mois' });
  const L = J.lire(jeu);
  try {
    creer(jeu, CLUB);
    jeu.bridge.vm.run('S.manager.delegation.contracts=false');
    preparerFin(jeu, { derniereSemaine: true });
    const id = L(`(()=>{const p=club().players.find(p=>!p.espoirLoan&&p.dev&&p.age+3<p.dev.retireAge);p.contractEnd=S.season;return p.id;})()`);
    jeu.call('save');
    jeu.bridge.vm.run('globalThis.nativeAncienFinsJuillet = true');
    J.semaine(jeu);
    jeu.bridge.vm.run('delete globalThis.nativeAncienFinsJuillet');
    assert.ok(L('CDWorldCareer.calendarToday(S)') > (2026 + L('S.season')) + '-07-01');
    assert.equal(L(`club().players.some(p=>p.id==='${id}')`), true, 'ancien rejeu : encore au club après le 1er juillet');
    const fs = require('node:fs'), path = require('node:path');
    const journal = fs.readFileSync(path.join(jeu.call('snapshot').meta.dataDir, 'journal-actions.jsonl'), 'utf8').trim().split('\n').map(JSON.parse);
    const avance = journal.filter(l => l.c === 'finish_round' || l.c === 'begin_match');
    assert.ok(avance.length > 0 && avance.every(l => l.finsJuillet === true), 'marque `finsJuillet` écrite sur les lignes qui avancent le temps');
    // Carrière d'avant sauvegardée après le 1er juillet : rattrapée une fois.
    assert.equal(jeu.bridge.vm.run('calJuilletObserver()'), true);
    assert.equal(L(`club().players.some(p=>p.id==='${id}')`), false);
    assert.equal(jeu.bridge.vm.run('calJuilletObserver()'), false, 'une seule fois');
  } finally { jeu.fermer(); }
});
