'use strict';
// Staff du club joué renouvelé par le directeur sportif (décision de Léo, 17/11/2026, suite de #874/#875 ;
// native/engine/staff-renouvellement.cjs, courrier ds_staff de club-mail.json).
//   1. Plan pur : prolonge les utiles, laisse partir surnombre, retraite et nettement moins bons que le marché ;
//      recrues à la portée du club (plafond de niveau selon la base et la consigne), jamais de poste laissé vide.
//   2. Carrière Monde (Toulouse) : régression de #875 — case décochée, le staff dont le contrat expire part et le
//      club n'a plus personne aux postes clés ; case cochée, le directeur sportif prolonge en mars et remplace les
//      départs à la saison suivante ; un courrier résume ; sauvegarde valide.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const R = require('../native/engine/staff-renouvellement.cjs');
const M = require('./helpers/carriere-monde.cjs');

const CORE = ['coach', 'assistant', 'formation', 'scout', 'analyst'];
const membre = (id, role, estime, extra = {}) => ({ id, role, estime, age: 50, ansMax: 15, ...extra });

test('Plan pur : prolonge les utiles, laisse partir surnombre, retraite et moins bons que le marché', () => {
  const x = { base: 78, besoin: { coach: 1, assistant: 2, scout: 1 }, restants: { assistant: 1 }, marche: { coach: 70, assistant: 72, scout: 80 } };
  const plan = R.planifier([membre('c', 'coach', 75), membre('a1', 'assistant', 74), membre('a2', 'assistant', 73), membre('s', 'scout', 66), membre('v', 'coach', 80, { ansMax: 1 })], x);
  const par = Object.fromEntries(plan.map(d => [d.id, d]));
  assert.equal(par.v.raison, 'retraite');
  assert.equal(par.c.decision, 'prolonge');
  assert.equal(par.a1.decision, 'prolonge');
  assert.equal(par.a2.raison, 'surnombre', 'un adjoint suffit en plus de celui encore sous contrat');
  assert.equal(par.s.raison, 'mieux', 'le marché offre 80 contre 66');
  const stable = R.planifier([membre('b', 'scout', 74)], { ...x, marche: { scout: 84 } });
  assert.equal(stable[0].decision, 'prolonge', 'un membre au niveau du club reste, même si le marché offre mieux');
  assert.ok(plan.filter(d => d.decision === 'prolonge').every(d => d.ans >= 2 && d.ans <= 3), 'prolongation = au moins une saison de plus');
  // Un même candidat libre ne justifie qu'un seul départ : le 2e membre faible se compare au 2e meilleur libre, etc.
  const faibles = ['s1', 's2', 's3', 's4'].map((id, i) => membre(id, 'scout', 60 - i));
  const besoin4 = { ...x, besoin: { scout: 4 }, restants: {} };
  const seul = R.planifier(faibles, { ...besoin4, marche: { scout: 80 } });
  assert.deepEqual(seul.map(d => d.raison), ['mieux', 'continuite', 'continuite', 'continuite'], 'un seul libre : un seul départ « mieux »');
  const deux = R.planifier(faibles, { ...besoin4, marche: { scout: [64, 80, 75] } });
  assert.deepEqual(deux.map(d => [d.id, d.raison]), [['s1', 'mieux'], ['s2', 'mieux'], ['s3', 'continuite'], ['s4', 'continuite']],
    '80 et 75 justifient deux départs, 64 n’est nettement mieux ni que 58 ni que 57');
  assert.deepEqual(R.planifier([...[membre('c', 'coach', 75), membre('a1', 'assistant', 74)]].reverse(), x), R.planifier([membre('c', 'coach', 75), membre('a1', 'assistant', 74)], x), 'ordre sans effet');
});

test('Plan pur : recrues à la portée du club, jamais de poste vide', () => {
  assert.equal(R.plafondNiveau(70, 'equilibre'), 78);
  assert.equal(R.plafondNiveau(70, 'econome'), 73);
  assert.equal(R.plafondNiveau(90, 'equilibre'), 85);
  const cand = [{ id: 'top', role: 'coach', level: 85, estime: 86, ansMax: 10 }, { id: 'bon', role: 'coach', level: 76, estime: 74, ansMax: 10 }, { id: 'moyen', role: 'coach', level: 60, estime: 63, ansMax: 10 },
    { id: 'cher', role: 'analyst', level: 84, estime: 84, ansMax: 10 }, { id: 'cher2', role: 'analyst', level: 82, estime: 80, ansMax: 1 }];
  const r = R.recruter({ coach: 2, analyst: 1 }, cand, 78);
  assert.deepEqual(r.map(x => x.id), ['bon', 'moyen', 'cher2'], 'les deux meilleurs à sa portée, puis le moins exigeant faute de mieux');
  assert.ok(r.every(x => x.ans >= 1));
});

const COMPTE = `JSON.stringify(Object.fromEntries(${JSON.stringify(CORE)}.map(r=>[r,S.staffCareer.people.flat().filter(p=>p.clubId===S.club&&p.role===r).length])))`;
// Bascule du staff seule (comme à la fin de saison) : contrats échus, clubs IA complétés, club joué laissé tel quel.
const BASCULE = 'S.season++;CDStaffCareer.advance(S,S.season-1)';

test('Carrière Monde : sans délégation le staff tombe à zéro, avec le directeur sportif il est renouvelé', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true });
  const r = x => jeu.bridge.vm.run(x);
  try {
    M.creer(jeu, 0);
    const depart = JSON.parse(r(COMPTE));
    assert.ok(CORE.every(x => depart[x] >= 1), 'staff complet au départ : ' + JSON.stringify(depart));
    const etat = r('JSON.stringify(S)');
    // Échéances de toute l'équipe cette saison (au départ, tous les contrats durent deux saisons).
    const echoir = 'for(const p of S.staffCareer.people.flat())if(p.clubId===S.club)p.contractEnd=S.season;';

    // Régression : case décochée, personne ne renouvelle.
    r(echoir + 'S.manager.delegation.contracts=false;');
    assert.equal(r('dsStaffObserver("2027-03-10")'), false, 'case décochée : rien');
    r(BASCULE);
    r('dsStaffObserver("2027-08-10")');
    const vide = JSON.parse(r(COMPTE));
    assert.ok(CORE.every(x => vide[x] === 0), 'sans directeur sportif : postes clés vides ' + JSON.stringify(vide));

    // Case cochée (défaut) : prolongations en mars, remplacements à la saison suivante.
    r('S=JSON.parse(' + JSON.stringify(etat) + ');' + echoir);
    assert.equal(r('dsStaffObserver("2026-08-20")'), false, 'été : postes déjà pourvus, échéances pas encore ouvertes');
    assert.equal(r('dsStaffObserver("2027-03-10")'), true);
    const desk = JSON.parse(r('JSON.stringify(S.manager.staffDesk)'));
    assert.ok(desk.decisions.length >= 5, desk.decisions.length + ' décisions');
    const prol = desk.decisions.filter(d => d.d === 'prolonge');
    console.log(`Toulouse : ${prol.length} prolongés, ${desk.decisions.length - prol.length} laissés partir (${desk.decisions.filter(d => d.d === 'libere').map(d => d.raison).join(', ')})`);
    assert.ok(prol.length >= 3, 'il garde des membres utiles');
    assert.equal(r('dsStaffObserver("2027-03-11")'), false, 'une seule décision par membre');
    assert.doesNotThrow(() => r('validateCareer(JSON.parse(JSON.stringify(S)))'), 'sauvegarde valide');
    r(BASCULE);
    r('dsStaffObserver("2027-07-14")');
    const apres = JSON.parse(r(COMPTE));
    assert.ok(CORE.every(x => apres[x] >= 1), 'postes clés pourvus après la bascule ' + JSON.stringify(apres));
    const lots = JSON.parse(r('JSON.stringify(S.manager.staffDesk.lots)'));
    assert.ok(lots.some(l => l.prolonges.length) && lots.some(l => l.recrues.length || l.departs.length === 0), 'prolongations et arrivées tracées');
    const plafond = R.plafondNiveau(r('club().base'), 'equilibre');
    const recrues = JSON.parse(r(`JSON.stringify(S.staffCareer.history.filter(e=>e.kind==='hire'&&e.season===S.season).map(e=>S.staffCareer.people.flat().find(p=>p.id===e.id)?.level))`));
    assert.ok(recrues.every(l => l <= plafond), 'recrues à la portée du club : ' + recrues.join(', ') + ' ≤ ' + plafond);

    // Courrier qui résume.
    r("{const d=nativeSystems.domain('clubMail');for(let i=14;i<=20;i++)d.recevoir(S,'2027-07-'+i);}");
    const mails = JSON.parse(r("JSON.stringify(S.clubMail.mails.filter(m=>m.type==='ds_staff').map(m=>({id:m.id,vars:m.vars})))"));
    assert.ok(mails.length >= 1, 'courrier du directeur sportif');
    assert.ok(mails.every(m => /directeur sportif/.test(m.vars.signature) && m.vars.resume.length > 20));
    assert.ok(mails.some(m => /Arrivés au club/.test(m.vars.resume)), mails.map(m => m.vars.resume).join(' | '));
    // Réponse facultative (31/12/2026) : la lettre garde ses réponses mais, lue, ne retient plus « Continuer ».
    const vues = JSON.parse(r("JSON.stringify(nativeSystems.domain('clubMail').project().mails.filter(m=>m.type==='ds_staff'))"));
    assert.ok(vues.length && vues.every(m => m.facultative === true && m.arret === false), 'réponse facultative : ' + JSON.stringify(vues.map(m => [m.facultative, m.arret])));
    // Bascule partielle (staff seul) : on vérifie le bureau, pas toute la carrière.
    assert.doesNotThrow(() => r('nativeStaffRenouvellement.valider(S.manager,S.season)'));
    assert.throws(() => r('{const s=JSON.parse(JSON.stringify(S));s.manager.staffDesk.decisions.push({id:"x",name:"x",role:"chef",d:"prolonge",raison:"solide",date:"2027-03-10"});nativeStaffRenouvellement.valider(s.manager,s.season)}'), /staff/);
  } finally { jeu.fermer(); }
});

// Régression (24/11/2026) : gros staff japonais (Lances de la Baie, 70 membres) dont tous les contrats échoient ensemble ;
// le directeur sportif laissait partir 49 personnes dans un seul lot de courrier, au-delà des 40 noms admis par la forme de
// sauvegarde : la carrière refusait sa propre sauvegarde (« décisions du directeur sportif sur le staff »).
test('Gros staff : les décisions du directeur sportif restent dans une sauvegarde valide', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, seed: 2026 });
  const r = x => jeu.bridge.vm.run(x);
  try {
    M.creer(jeu, 71);
    assert.ok(r('S.staffCareer.people.flat().filter(p=>p.clubId===S.club).length') > 60, 'gros staff attendu');
    r('for(const p of S.staffCareer.people.flat())if(p.clubId===S.club)p.contractEnd=S.season;');
    assert.equal(r('dsStaffObserver("2027-03-10")'), true);
    assert.doesNotThrow(() => r('nativeStaffRenouvellement.valider(S.manager,S.season)'), 'fins de contrat en masse');
    const liberes = r("S.manager.staffDesk.decisions.filter(d=>d.d==='libere').length");
    r(BASCULE);
    r('dsStaffObserver("2027-08-10")');
    assert.doesNotThrow(() => r('nativeStaffRenouvellement.valider(S.manager,S.season)'), 'recrues en masse');
    const lots = JSON.parse(r('JSON.stringify(S.manager.staffDesk.lots)'));
    assert.ok(lots.every(l => ['prolonges', 'departs', 'recrues'].every(k => l[k].length <= R.LOT_MAX)));
    assert.equal(lots.reduce((n, l) => n + l.departs.length, 0), liberes, 'aucun départ perdu dans le découpage');
  } finally { jeu.fermer(); }
  const lot = { id: '2:2027-03-10:1', date: '2027-03-10', prolonges: [], departs: Array.from({ length: 49 }, (_, i) => ({ name: 'n' + i, role: 'r', raison: 'mieux' })), recrues: [], refus: 2 };
  const series = R.decouperLot(lot);
  assert.deepEqual(series.map(l => [l.id, l.departs.length, l.refus]), [['2:2027-03-10:1', 40, 2], ['2:2027-03-10:1.2', 9, 0]]);
  assert.deepEqual(R.decouperLot({ ...lot, departs: lot.departs.slice(0, 40) }).length, 1);
});

// Régression (25/11/2026) : gros staff japonais (clubs 71 et 80, 33 à 70 membres). Chaque membre était comparé au seul
// meilleur candidat libre de son poste : ce même candidat justifiait des dizaines de départs « le marché offre nettement
// mieux », tous réembauchés à l'été. Désormais chaque départ « mieux » réserve un candidat libre distinct, du meilleur au
// moins bon : le k-ième départ du poste (du plus fort au plus faible) a en face le k-ième meilleur libre, nettement meilleur.
test('Gros staff : un même candidat libre ne justifie qu’un seul départ « le marché offre mieux »', () => {
  const jeu = M.ouvrir({ hebdomadaire: true, testVm: true, seed: 2026 });
  const r = x => jeu.bridge.vm.run(x);
  try {
    M.creer(jeu, 71);
    // Fins de contrat en deux temps (mars puis avril) : les candidats promis en mars restent réservés en avril.
    const moitie = k => r(`S.staffCareer.people.flat().filter(p=>p.clubId===S.club).forEach((p,i)=>{if(i%2===${k})p.contractEnd=S.season;})`);
    r('for(const p of S.staffCareer.people.flat())if(p.clubId===S.club)p.contractEnd=S.season+1;');
    moitie(0);
    // Marché vu par le directeur sportif ce jour-là (mêmes estimations que sa décision) : candidats libres à sa portée.
    const est = 'dsStaffEstime(p,dsContratsDirecteur().evaluation)';
    const marche = JSON.parse(r(`{const pl=nativeStaffRenouvellement.plafondNiveau(club().base,dsContratsConsigne()),m={};
      for(const p of S.staffCareer.people.flat())if(p.clubId===null&&p.age<p.retireAge&&p.level<=pl)(m[p.role]||(m[p.role]=[])).push(${est});
      for(const k in m)m[k].sort((a,b)=>b-a);JSON.stringify(m)}`));
    assert.equal(r('dsStaffObserver("2027-03-10")'), true);
    moitie(1);
    assert.equal(r('dsStaffObserver("2027-04-10")'), true);
    const mieux = JSON.parse(r(`JSON.stringify(S.manager.staffDesk.decisions.filter(d=>d.raison==='mieux').map(d=>{const p=S.staffCareer.people.flat().find(q=>q.id===d.id);return {role:d.role,e:${est}};}))`));
    const parRole = {};
    for (const d of mieux) (parRole[d.role] ??= []).push(d.e);
    for (const [role, es] of Object.entries(parRole)) {
      es.sort((a, b) => b - a);
      const libres = marche[role] || [];
      assert.ok(es.length <= libres.length, `${role} : ${es.length} départs « mieux » pour ${libres.length} candidats libres à portée`);
      es.forEach((e, k) => assert.ok(libres[k] >= e + 8, `${role} : départ n°${k + 1} (${e}) face au candidat n°${k + 1} (${libres[k]})`));
    }
    assert.ok(mieux.length >= 1, 'le marché justifie encore des départs');
  } finally { jeu.fermer(); }
});
