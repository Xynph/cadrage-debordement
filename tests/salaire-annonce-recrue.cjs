'use strict';
// Salaire annoncé d'un joueur qu'on voudrait recruter = salaire auquel son agent OUVRE la négociation (nego-donnant.cjs),
// pour un joueur libre (déjà le cas) comme pour un joueur sous contrat dans un autre club (défaut du 11/12/2026 : la liste
// « Entre clubs » et les rapports du recruteur annonçaient la demande de l'affaire, un cran sous l'ouverture réelle).
// Vérifié : liste « Entre clubs » = ouverture de la négociation ; recherche ciblée (joueurs observés) = même chiffre ;
// rapports déjà enregistrés (ancien montant gardé dans la carrière) relus avec le chiffre d'aujourd'hui SANS rien écrire ;
// carrière enregistrée puis rechargée ; lecture seule ; signature au salaire convenu. Carrière Monde, club 102.
const assert = require('node:assert/strict');
const { createHash } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');

const outils = jeu => ({
 lire: s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')')),
 run: s => { const r = jeu.bridge.vm.run(s); jeu.call('save'); return r; },
 empreinte: () => createHash('sha256').update(jeu.bridge.vm.run('JSON.stringify(S)')).digest('hex'),
});

test('Sous contrat : liste, recherche ciblée, rapports enregistrés et négociation annoncent le même salaire', { timeout: 1200000 }, () => {
 const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-salaire-annonce-'));
 let ancien = null;
 // ---- 1. Carrière jouée « avant » : rapports du recruteur enregistrés avec la demande de l'affaire (ancien montant).
 {
  const jeu = ouvrir({ dataDir: dossier, testVm: true, hebdomadaire: true });
  try {
   let m = creer(jeu, 102);
   const { lire, run } = outils(jeu);
   run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
   // Vrai rapport de mission (libres et joueurs sous contrat), puis les mêmes lignes écrites comme avant la correction.
   const scouts = m.clubLife.rechercheCiblee.recruteurs.map(x => x.id).slice(0, 2);
   m = jeu.call('scout_mission', { family: 7, maxAge: 35, budget: 10000000, maxWage: 100000, confirmed: true, position: 12, minNote: 0, minPotential: 0, minAge: 18, scouts, role: 'centre-perceur', priority: 'prioritaire' });
   m = jouer(jeu, m, 2);
   // Recherche « comme FM » (marque rechercheFM) : joueurs trouvés dans S.rechercheFM, en note estimée, pas observés ;
   // l'un d'eux, sous contrat ailleurs, est ensuite observé (il rejoint la liste des joueurs observés lue plus bas).
   const trouves = lire('S.rechercheFM.recherches.flatMap(r=>r.fm.resultats)');
   assert.ok(trouves.length >= 1, 'une vraie recherche aboutie');
   // Contrat qui continue : pour un contrat qui s'achève, l'agent n'ouvre pas de négociation (pré-contrat, autre chiffre).
   const aObserver = trouves.find(r => r.clubId !== null && lire(`S.clubs[${r.clubId}].players.find(p=>p.id===${JSON.stringify(r.playerId)})?.contractEnd>S.season`));
   assert.ok(aObserver, 'un joueur trouvé sous contrat ailleurs');
   m = jeu.call('observe_player', { playerId: aObserver.playerId, confirmed: true, context: { season: m.meta.season, week: m.meta.week, club: 102 } });
   m = jouer(jeu, m, 2);
   assert.ok(m.clubLife.rechercheCiblee.connus.some(x => x.id === aObserver.playerId), 'joueur trouvé puis observé');
   // Joueur sous contrat et joueur libre dont la demande de l'affaire n'est pas l'ouverture, plus un joueur disparu.
   ancien = lire(`(()=>{
    const un=(p,club)=>({id:p.id,club,age:p.age,name:p.name,pos:p.pos,fam:p.fam,vieux:club===null?affairesDemandeLibre(p):affairesDemandeRecrue(p,club),neuf:club===null?negoDemandeLibre(p):negoDemandeRecrue(p,club)});
    let sous=null;
    for(const c of S.clubs){if(c.id===S.club||sous)continue;for(const p of c.players){const x=un(p,c.id);if(!sous&&Number.isFinite(x.neuf)&&x.neuf>x.vieux&&x.neuf>1500&&!p.loan){sous=x;break;}}}
    const libre=S.market.map(p=>un(p,null)).find(x=>Number.isFinite(x.neuf)&&x.neuf>x.vieux&&x.neuf>1000)||null;
    return {sous,libre};
   })()`);
   assert.ok(ancien.sous, 'un joueur sous contrat dont l’ancien chiffre diffère');
   assert.ok(ancien.libre, 'un joueur libre dont l’ancien chiffre diffère');
   assert.ok(ancien.sous.neuf > ancien.sous.vieux, 'sous contrat : ' + ancien.sous.vieux + ' → ' + ancien.sous.neuf);
   run(`(()=>{const rows=${JSON.stringify([ancien.sous, ancien.libre])};
    rows.forEach((x,i)=>S.manager.reports.unshift({id:'report-vieux-'+i,mission:'mission-vieille',playerId:x.id,name:x.name,pos:x.pos,family:x.fam,age:x.age,note:70,potential:75,salary:x.vieux,price:150000,grade:'B',week:1,season:S.season,cible:{connu:false,club:x.club,maillot:12}}));
    // Contrat qui s'achève (pré-contrat) : son chiffre est celui du devis du pré-contrat, le même que la liste.
    const fin=(()=>{for(const c of S.clubs){if(c.id===S.club)continue;const p=c.players.find(q=>q.contractEnd===S.season&&q.salary>500);if(p)return {p,club:c.id};}return null;})();
    if(fin)S.manager.reports.unshift({id:'report-vieux-2',mission:'mission-vieille',playerId:fin.p.id,name:fin.p.name,pos:fin.p.pos,family:fin.p.fam,age:fin.p.age,note:70,potential:75,salary:777,price:150000,grade:'B',week:1,season:S.season,cible:{connu:false,club:fin.club,maillot:12}});
    S.manager.reports.unshift({id:'report-vieux-9',mission:'mission-vieille',playerId:'disparu:1',name:'Joueur disparu',pos:'Centre',family:7,age:25,note:60,potential:60,salary:4321,price:0,grade:'C',week:1,season:S.season,cible:{connu:false,club:null,maillot:12}});})()`);
   jeu.call('save');
  } finally { jeu.fermer(); }
 }
 // ---- 2. Rechargement : la carrière enregistrée se rouvre et se rejoue.
 const jeu = ouvrir({ dataDir: dossier, testVm: true, hebdomadaire: true });
 try {
  const { lire, empreinte } = outils(jeu);
  let m = jeu.call('snapshot');
  const vieux = lire('S.manager.reports.filter(r=>r.id.startsWith("report-vieux")).map(r=>[r.id,r.salary])');
  assert.equal(vieux.length, 4, 'les rapports d’avant sont revenus du disque');
  const avant = empreinte();
  // Lecture seule : annoncer ne modifie jamais la carrière.
  const calcule = lire(`(()=>{const out=[];for(const c of S.clubs){if(c.id===S.club)continue;for(const p of c.players.slice(0,25))out.push(negoDemandeRecrue(p,c.id));}
   for(const p of S.market.slice(0,25))out.push(negoDemandeLibre(p));out.push(negoDemandeJoueur(${JSON.stringify(ancien.sous.id)}),negoDemandeJoueur('disparu:1'));return out.length;})()`);
  assert.ok(calcule > 50);
  assert.equal(empreinte(), avant, 'annoncer un salaire n’écrit rien dans la carrière');
  // Rapports relus avec le chiffre d'aujourd'hui (migration à la lecture), le disque garde l'ancien montant.
  m = jeu.call('snapshot');
  const rapports = m.decisions.recruitment.reports;
  const sous = rapports.find(r => r.id === 'report-vieux-0'), libre = rapports.find(r => r.id === 'report-vieux-1'), disparu = rapports.find(r => r.id === 'report-vieux-9');
  const annonceSous = lire(`negoDemandeJoueur(${JSON.stringify(ancien.sous.id)})`), annonceLibre = lire(`negoDemandeJoueur(${JSON.stringify(ancien.libre.id)})`);
  assert.ok(annonceSous > ancien.sous.vieux, 'l’ouverture est au-dessus de l’ancienne demande');
  assert.equal(sous.salary, annonceSous, 'rapport sous contrat : chiffre d’aujourd’hui');
  assert.equal(libre.salary, annonceLibre, 'rapport joueur libre : chiffre d’aujourd’hui');
  assert.equal(disparu.salary, 4321, 'joueur disparu : le chiffre relevé reste');
  // Contrat qui s'achève : le chiffre du pré-contrat, celui de la liste « Entre clubs ».
  const fin = rapports.find(r => r.id === 'report-vieux-2');
  const listeFin = lire(`nativeSystems.domain('interclubMarket').project().candidates.find(c=>c.id===${JSON.stringify(fin.playerId)}).salary`);
  assert.equal(fin.salary, listeFin, 'pré-contrat : chiffre de la liste');
  assert.notEqual(fin.salary, 777);
  assert.match(sous.assessment.observed.join(' '), new RegExp('Salaire demandé : ' + annonceSous.toLocaleString('fr-FR').replace(/\s/g, '\\s') + ' € / semaine\\.'));
  assert.match(disparu.assessment.observed.join(' '), /Salaire relevé : 4\s?321 € \/ semaine à cette date\./);
  assert.deepEqual(lire('S.manager.reports.filter(r=>r.id.startsWith("report-vieux")).map(r=>[r.id,r.salary])'), vieux, 'l’ancien montant reste écrit : rien n’est migré sur le disque');
  // Liste « Entre clubs » = ouverture de la négociation, pour plusieurs joueurs.
  const choisis = lire(`(()=>{const mk=nativeSystems.domain('interclubMarket'),v=budgetTransfertsVue();
   return mk.project().candidates.filter(c=>!c.releaseReason&&c.reason!=='Il vise un club plus ambitieux'&&!c.clause&&c.fee<=v.disponible*0.8&&c.fee>=100000&&c.fee<=2e6).slice(0,40)
    .map(c=>({id:c.id,sellerId:c.clubId,fee:c.fee,affiche:c.salary,vieux:affairesDemandeRecrue(S.clubs[c.clubId].players.find(p=>p.id===c.id),c.clubId)}));})()`);
  assert.ok(choisis.length >= 3, 'des joueurs achetables');
  assert.ok(choisis.every(c => c.affiche >= 1000), 'jamais sous le plancher de l’agent');
  assert.ok(choisis.some(c => c.affiche > c.vieux), 'au moins un joueur dont la liste annonçait un cran trop bas');
  const faits = [];
  for (const c of choisis) {
   if (faits.length >= 3) break;
   let a = jeu.call('affaire_offre', { playerId: c.id, sellerId: c.sellerId, fee: Math.ceil(c.fee * 1.3 / 10000) * 10000 }).meta.affaire;
   if (a.etape === 2) a = jeu.call('affaire_accepter_demande', { id: a.id }).meta.affaire;
   if (a.etape !== 3) continue;
   m = jeu.call('nego_ouvrir', { playerId: c.id, kind: 'recruit', id: a.id });
   const d = m.clubLife.negoDonnant.dossiers['recruit:' + c.id];
   assert.equal(d.ouverture, c.affiche, c.id + ' : la liste annonçait ' + c.affiche + ', l’agent ouvre à ' + d.ouverture);
   assert.equal(d.accord.salaire, d.ouverture);
   faits.push({ c, d, a });
  }
  assert.ok(faits.length >= 2, 'des négociations ouvertes');
  // La liste annonce toujours ce chiffre une fois la négociation ouverte, la fiche (rapport) aussi.
  const cand = lire(`nativeSystems.domain('interclubMarket').project().candidates.filter(c=>${JSON.stringify(faits.map(f => f.c.id))}.includes(c.id)).map(c=>[c.id,c.salary])`);
  for (const [id, salaire] of cand) assert.equal(salaire, faits.find(f => f.c.id === id).d.ouverture, 'liste après ouverture');
  // Recherche ciblée : joueurs sous contrat observés, même chiffre que la négociation.
  const connus = m.clubLife.rechercheCiblee.connus.filter(x => x.club);
  assert.ok(connus.length >= 1, 'joueurs sous contrat observés');
  for (const x of connus) {
   // Contrat qui s'achève cette saison : l'agent n'ouvre pas de négociation (negoDemandeRecrue nul), la demande de l'affaire
   // s'applique (recherche-ciblee.cjs, conditions) ; joueurs observés en match plus nombreux avec les semaines de l'observation.
   const attendu = lire(`(()=>{const p=S.clubs[${x.club.id}].players.find(q=>q.id===${JSON.stringify(x.id)});if(!p)return null;const o=negoDemandeRecrue(p,${x.club.id});return Math.max(1000,Number.isFinite(o)?o:affairesDemandeRecrue(p,${x.club.id}));})()`);
   if (attendu !== null) assert.equal(x.salaire, attendu, 'recherche ciblée : ' + x.nom);
  }
  // Signature au salaire convenu : la carrière rechargée se rejoue jusqu'au bout d'une recrue.
  const premier = faits[0];
  m = jeu.call('nego_signer', { cle: 'recruit:' + premier.c.id });
  const af = m.clubLife.affairesTransferts.affaires.find(x => x.id === premier.a.id);
  assert.equal(af.statut, 'conclu');
  assert.equal(lire(`S.affairesTransferts.affaires[${JSON.stringify(premier.a.id)}].contrat.salaire`), premier.d.accord.salaire);
  assert.equal(lire('nativeSystems.domain("negoDonnant").validate(S)'), true);
  jeu.call('save');
 } finally { jeu.fermer(); fs.rmSync(dossier, { recursive: true, force: true }); }
});
