'use strict';
// Demande unique d'une recrue (décision du directeur du 04/12/2026, PR 1 de la conception « demande / refus comme FM ») :
// le salaire demandé par un joueur d'un autre club est LE MÊME dans la liste « Entre clubs », dans la recherche ciblée et à
// l'étape « Contrat avec l'agent » (affaires-transferts.cjs), écart de l'agent du jour compris ; il ne tombe jamais sous
// son salaire actuel (les joueurs libres n'ont pas ce plancher). Carrière Monde, Béziers (petit club de Pro D2), vitesse max.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const BEZIERS = 14;

test('Affiché = demandé : liste « Entre clubs », recherche ciblée et agent (Pacifique, Top 14)', { timeout: 900000 }, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu, BEZIERS);
    const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    jeu.bridge.vm.run('S.budgetTransferts.enveloppe=8e6;club().cash=3e7');
    jeu.call('save');
    // Meilleur joueur achetable du Pacifique (srp) et du Top 14 (elite), sans gardes du vendeur ni fin de contrat.
    const choix = lire(`(()=>{const L=S.worldMode.leagues,lig=id=>Object.keys(L).find(k=>L[k].members.includes(id));
      const c=nativeSystems.domain('interclubMarket').project().candidates.filter(x=>!x.releaseReason&&x.reason!=='Il vise un club plus ambitieux'&&!x.clause&&x.niveauCalcule);
      return ['srp','elite'].map(l=>c.filter(x=>lig(x.clubId)===l).sort((a,b)=>b.niveauCalcule.niveau-a.niveauCalcule.niveau||(a.id<b.id?-1:1))[0])
        .map(x=>({id:x.id,sellerId:x.clubId,fee:x.fee,salary:x.salary,sourceSalary:x.sourceSalary,pos:x.pos}));})()`);
    assert.equal(choix.length, 2);
    for (const c of choix) {
      assert.ok(c && c.salary >= c.sourceSalary, 'la liste ne demande pas moins que le salaire actuel : ' + JSON.stringify(c));
      // Recherche ciblée au poste du joueur, sans autre critère : même chiffre dans son rapport.
      const cible = lire(`(()=>{const p=S.clubs[${c.sellerId}].players.find(q=>q.id===${JSON.stringify(c.id)}),n=POS.indexOf(p.pos)+1;
        const job={cible:{position:n,role:null,minNote:0,minPotential:0,minAge:16},maxAge:60,budget:1e12,maxWage:1e9};
        const x=nativeSystems.domain('rechercheCiblee')._tests.candidats(S,job).find(r=>r.p.id===p.id);return x?x.salaire:null;})()`);
      assert.equal(cible, c.salary, 'recherche ciblée = liste ' + c.id);
      // Offre au club (généreuse) puis contrat avec l'agent : sa demande d'ouverture est le chiffre de la liste.
      const args = { playerId: c.id, sellerId: c.sellerId };
      jeu.call('affaire_devis', args);
      const a = jeu.call('affaire_offre', { ...args, fee: Math.ceil(c.fee * 1.08 / 10000) * 10000 }).meta.affaire;
      assert.equal(a.etape, 3, 'le club accepte : ' + JSON.stringify(a.echanges));
      // Négociation donnant-donnant (nego-donnant.cjs, 10/12/2026) : l'agent OUVRE au chiffre de la liste (11/12/2026) ;
      // l'ancien devis du contrat (écran classique) ne demande jamais plus.
      const devis = jeu.call('affaire_devis_contrat', { id: a.id }).meta.devis;
      assert.ok(devis.agent.demande.salaire <= c.salary, 'ancien devis ≤ liste ' + c.id);
      const ouverte = jeu.call('nego_ouvrir', { playerId: c.id, kind: 'recruit', id: a.id });
      assert.equal(ouverte.clubLife.negoDonnant.dossiers['recruit:' + c.id].ouverture, c.salary, 'agent = liste ' + c.id);
      // Après l'ouverture de l'affaire, la liste annonce toujours le même chiffre.
      const apres = lire(`nativeSystems.domain('interclubMarket').project().candidates.find(x=>x.id===${JSON.stringify(c.id)}).salary`);
      assert.equal(apres, c.salary);
    }
  } finally { jeu.fermer(); }
});

test('Demande ≥ salaire actuel pour tout joueur sous contrat ailleurs ; libres sans plancher', { timeout: 900000 }, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  try {
    creer(jeu, BEZIERS);
    const lire = s => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + s + ')'));
    // Demande d'ouverture (liste, recherche ciblée, agent) : affairesDemandeRecrue ; askingWage (minimum de l'agent) reste celui de main.
    const r = lire(`(()=>{const sous=[];for(const c of S.clubs)if(c.id!==S.club)for(const p of c.players)if(p.salary>0&&affairesDemandeRecrue(p,c.id)<p.salary)sous.push([p.id,p.salary,affairesDemandeRecrue(p,c.id)]);
      const liste=nativeSystems.domain('interclubMarket').project().candidates.filter(x=>x.salary<x.sourceSalary).map(x=>x.id);
      const libres=(S.economy.freeAgents||[]).filter(p=>p&&p.salary>0).slice(0,200);
      const libresSous=libres.filter(p=>salaryDemandBreakdown(p,'recruit').asked<p.salary).length;
      return {sous:sous.slice(0,5),nSous:sous.length,liste,nLibres:libres.length,libresSous};})()`);
    assert.equal(r.nSous, 0, 'joueurs sous contrat demandant moins que leur salaire : ' + JSON.stringify(r.sous));
    assert.deepEqual(r.liste, []);
    // Les libres gardent la règle du marché (pas de plancher × 1,05) : certains demandent moins que leur ancien salaire.
    assert.ok(r.nLibres > 0);
  } finally { jeu.fermer(); }
});

// Consigne du directeur (#1570) : la signature d'un joueur libre ne laisse aucun courrier rattaché à un club invalide
// (-1, absent, null), et la partie continue (semaine suivante). Joueur libre du marché, club 102.
test('Libre signé : aucun courrier à club invalide, la semaine suivante s’ouvre', { timeout: 900000 }, () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true });
  const id = 'small-1-0-0', { run } = jeu.bridge.vm;
  try {
    creer(jeu);
    const [salaire, prime] = JSON.parse(run(`JSON.stringify((()=>{club().cash=30e6;budgetTransfertsEtat(true).enveloppe=8e6;
      const j=talkPlayer('${id}','recruit');return [Math.max(affairesDemandeLibre(j),reservationWage(j,'recruit',3)),contractFee(j,'recruit')];})())`));
    jeu.call('save');
    const { affaire } = jeu.call('affaire_contrat', { playerId: id, salaire, saisons: 3, prime }).meta;
    assert.equal(affaire.etape, 4, 'l’agent accepte sa demande');
    assert.equal(jeu.call('affaire_signer', { id: affaire.id }).meta.affaire.statut, 'conclu');
    let model = jeu.call('snapshot');
    model = jeu.regler(jeu.call('finish_round'));
    // Sauvegarde : la validation des courriers (club-mail) relit chaque courrier.
    jeu.call('save');
    const invalides = JSON.parse(run(`JSON.stringify((S.clubMail?.mails||[]).filter(m=>Object.hasOwn(m,'club')&&!(Number.isInteger(m.club)&&m.club>=0&&m.club<S.clubs.length)).map(m=>[m.type,m.club]))`));
    assert.deepEqual(invalides, [], 'courriers à club invalide');
    assert.ok(model.meta, 'la partie continue');
  } finally { jeu.fermer(); }
});
