'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { preparerFin, reprendre } = require('./helpers/fin-de-saison-monde.cjs');

const jeu = ouvrir({ hebdomadaire: true, rapide: true, testVm: true });
const lire = source => JSON.parse(jeu.bridge.vm.run(`JSON.stringify(${source})`));
try {
  creer(jeu, 40);
  preparerFin(jeu);
  const fixture = lire(`(()=>{
    const c = club(), ds = dsContratsDirecteur(), autre = S.clubs[41];
    S.manager.delegation.contracts = true;
    c.cash = 3000000;
    for (const p of c.players) {
      p.contractEnd = S.season + 1;
      p.salary = 1000;
      p.dev.retireAge = Math.max(p.dev.retireAge, p.age + 3);
    }
    const options = c.players.filter(p => p.fam !== 0 && p.age >= 24 && p.age <= 31 &&
      c.players.filter(q => q.fam === p.fam).length >= 3).map(p => ({
      p, estime: dsContratsVue(p, ds.evaluation).estime,
    }));
    let posteVente, posteArrivee;
    for (let base = 62; base <= 96; base++) {
      const proches = options.filter(x => x.estime >= base - 12 && x.estime < base - 10);
      posteVente = proches[0]?.p;
      posteArrivee = proches.find(x => x.p.fam !== posteVente?.fam &&
        autre.players.some(q => q.fam === x.p.fam && q.dev.retireAge > q.age + 2))?.p;
      if (posteVente && posteArrivee) { c.base = base; break; }
    }
    if (!posteVente || !posteArrivee) throw Error('Deux postes avec des fins de contrat comparables sont requis.');
    const recrue = autre.players.find(q => q.fam === posteArrivee.fam && q.dev.retireAge > q.age + 2);
    const posteRestant = c.players.filter(p => p.fam === posteVente.fam && p !== posteVente);
    const vendu = posteRestant[1];
    const posteRenforce = c.players.find(p => p.fam === posteArrivee.fam && p !== posteArrivee);
    for (const p of c.players) {
      if (p === posteVente || p === posteArrivee) p.contractEnd = S.season;
      else if (p.fam === posteVente.fam && !posteRestant.slice(0, 2).includes(p) ||
        p.fam === posteArrivee.fam && p !== posteRenforce) p.dev.retireAge = p.age + 1;
    }
    venteNouvelAccord({ playerId: vendu.id, joueur: vendu.name, buyer: autre.id, acheteur: autre.name,
      fee: 10000, date: calArrivee(), bascule: true, spontaneous: false });
    recrue.contractEnd = S.season;
    const st = calEtat(true), jour = CDWorldCareer.calendarToday(S);
    st.preContrats.push({ id: 'pre-' + ++st.seq, sens: 'arrivee', etat: 'signe', clubId: c.id,
      playerId: recrue.id, nom: recrue.name, pos: recrue.pos, autreId: autre.id, autre: autre.name,
      salaire: 1000, annees: 2, prime: 0, date: jour, echeance: jour, arrivee: calArrivee(), saison: S.season });
    return { garde: posteVente.id, libre: posteArrivee.id, vendu: vendu.id, recrue: recrue.id };
  })()`);
  assert.equal(reprendre(jeu).meta.phase, 'ended');
  const decisions = lire(`(()=>{
    dsContratsTrancher(false);
    return Object.fromEntries(S.manager.contractDesk.decisions.map(e => [e.id, [e.d, e.raison]]));
  })()`);
  assert.equal(jeu.call('next_season', { confirmed: true }).meta.season, 2);
  const apres = lire('club().players.map(p => p.id)');
  assert.deepEqual(decisions[fixture.garde], ['prolonge', 'profondeur'], 'le départ conclu ne couvre plus le poste');
  assert.deepEqual(decisions[fixture.libre], ['libere', 'niveau'], 'le pré-contrat signé couvre déjà le poste');
  assert.ok(apres.includes(fixture.garde));
  assert.ok(!apres.includes(fixture.libre));
  assert.ok(!apres.includes(fixture.vendu));
  assert.ok(apres.includes(fixture.recrue));
  console.log('Monde : la vente et le pré-contrat signés comptent dans la profondeur, puis se matérialisent à la bascule.');
} finally {
  jeu.fermer();
}
