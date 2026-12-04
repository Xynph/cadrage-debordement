'use strict';
// Premiership Monde : la projection de juillet du directeur sportif et du courrier compte le retour des prêtés.
// « Prolonger quand même » un formé au club ouvre un crédit de 115 000 € (plafond 7,615 M€) ; avec 7,54 M€ de salaires
// projetés, le retour d'un prêté de 23 ans à 2 000 €/semaine porte la masse à 7,644 M€ : refusé.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
const lire = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
try {
  let model = creer(jeu, 30);
  const centre = (command, payload = {}) => {
    model = jeu.call(command, { ...model.clubLife.academyPathways.context, ...payload, confirmed: true });
  };
  centre('academy_activate');
  const ids = lire(`(()=>{
    const c = club(), sortir = age => {
      const p = S.development.academy.find(q => q.age >= 18 && q.id.startsWith('youth-' + c.id + '-'));
      if (!p) throw Error('Joueur formé au club attendu.');
      S.development.academy = S.development.academy.filter(q => q !== p);
      Object.assign(p, { academy: false, age });
      ensureDevelopment(p);
      p.dev.retireAge = Math.max(p.dev.retireAge, age + 6);
      c.players.push(p);
      return p;
    };
    const cadre = sortir(22), prete = sortir(23);
    Object.assign(cadre, { salary: 1500, contractEnd: S.season + 1 });
    Object.assign(prete, { salary: 2000, contractEnd: S.season + 2 });
    return { cadre: cadre.id, prete: prete.id };
  })()`);
  const hote = model.clubLife.academyPathways.loanClubs.find(c => c.id === 31);
  assert.ok(hote, 'club d’accueil disponible');
  centre('academy_loan', { playerId: ids.prete, to: hote.id });
  preparerFin(jeu);
  assert.equal(reprendre(jeu).meta.phase, 'ended');
  const cas = lire(`(()=>{
    const c = club(), cadre = player(${JSON.stringify(ids.cadre)});
    S.manager.delegation.contracts = true;
    c.cash = 20000000;
    cadre.contractEnd = S.season;
    const engages = c.players.filter(p => p !== cadre);
    for (const p of engages) {
      ensureDevelopment(p);
      p.age = Math.max(p.age, 25);
      p.contractEnd = S.season + 1;
      p.dev.retireAge = Math.max(p.dev.retireAge, p.age + 3);
    }
    const demande = dsContratsSalaireDemande(cadre), masse = 145000 - demande;
    const salaire = Math.floor(masse / engages.length);
    for (const p of engages) p.salary = salaire;
    engages[0].salary += masse - salaire * engages.length;
    const bureau = dsContratsBureau();
    bureau.decisions.push({ id: cadre.id, d: 'libere', etat: 'actif' });
    const refus = dsContratsRefus('forcer', cadre.id);
    const projet = dsContratsProjection().concat(dsContratsJoueurProjete(cadre, demande));
    bureau.decisions.pop();
    return { ligue: budgetLigue(S.club), demande, refus,
      pret: S.clubs[${hote.id}].players.some(p => p.id === ${JSON.stringify(ids.prete)}),
      masse: dsContratsMasseProjetee(projet) * 52, plafond: budgetPlafondAnnuel(c, projet) };
  })()`);
  assert.equal(cas.ligue, 'prem');
  assert.equal(cas.pret, true, 'le prêté est encore chez son hôte');
  assert.equal(cas.plafond, 7615000, 'crédit de formation du cadre prolongé');
  assert.match(cas.refus, /plafond salarial de la ligue/u, '« Prolonger quand même » compte le retour du prêté');
  assert.equal(cas.masse, 7644000, 'masse de juillet avec le retour du prêté');
  console.log('Premiership Monde : le retour d’un prêté compte dans le plafond de juillet du courrier (projection commune au directeur sportif).');
} finally {
  jeu.fermer();
}
