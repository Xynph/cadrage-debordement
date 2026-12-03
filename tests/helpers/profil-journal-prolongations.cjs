'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { gunzipSync } = require('node:zlib');
const J = require('../../native/engine/action-journal.cjs');
const M = require('./carriere-monde.cjs');
const monde = require('../../native/engine/world-career.cjs');

const options = { testVm: true, leanModel: true, journal: true, deferredCommits: true, savePolicy: 'mois',
  mandatoryPress: false, internationalCareer: false };

// Même graine, même horloge et même profil de départ que le producteur du journal.
// L’empreinte de l’en-tête historique garantit que chaque octet est identique.
function preparer(run, cas) {
  if (cas === 'contre') {
    return run(`(() => {
      const c = club();
      c.cash = 10000000;
      for (const p of c.players) {
        const copie = { age: p.age, salary: p.salary, contractEnd: p.contractEnd };
        const retraite = p.dev.retireAge;
        Object.assign(p, { age: 31, contractEnd: S.season });
        p.dev.retireAge = 35;
        for (let salaire = 100000; salaire >= 90000; salaire -= 100) {
          p.salary = salaire;
          if (roleContratAvec(p, 'titulaire', () => reservationWage(p, 'renew', 3)) === 112000) return p.id;
        }
        Object.assign(p, copie);
        p.dev.retireAge = retraite;
      }
      throw Error('Seuil d’origine à 112 000 € introuvable');
    })()`);
  }
  if (cas === 'joker') return run(`(() => {
    const equipe = club(), division = budgetLigue(equipe.id);
    const masse = Math.floor(budgetLimites(false).get(equipe.id).limite / 52) - 105000;
    equipe.players.forEach((p, i) => {
      p.salary = Math.floor(masse / equipe.players.length) + Number(i < masse % equipe.players.length);
    });
    const candidats = [...new Map([...S.economy.freeAgents, ...S.market].map(p => [p.id, p])).values()]
      .filter(p => p.pos === POS[0]);
    const calage = S.startingSalaries.calage;
    calage[division] = 10;
    for (const p of candidats) {
      Object.assign(p, { rating: 99, age: 31, injury: 0 });
      Object.assign(p.dev, { potential: 99, retireAge: 38 });
    }
    const joker = candidats.sort((a,b) => salaryDemandBreakdown(b,'recruit').asked - salaryDemandBreakdown(a,'recruit').asked)[0];
    const demande = () => salaryDemandBreakdown(joker,'recruit').asked;
    let bas = 0, haut = 10;
    for (let i=0; i<30 && demande()!==110000; i++) {
      if (demande()>110000) haut = calage[division]; else bas = calage[division];
      calage[division] = (bas + haut) / 2;
    }
    if (demande()!==110000) throw Error('Demande du joker : '+demande());
    S.economy.freeAgents = [joker];
    S.market = [joker];
    const piliers = equipe.players.filter(p => p.pos === POS[0] && !p.injury);
    for (const p of piliers.slice(1)) p.injury = 1;
    repairSheet();
    if (vacantMatchSlots(S.lineup,S.reserves).length !== 1) throw Error('Une place vacante attendue');
    return joker.id;
  })()`);
  return run(`(() => {
      CDPreseason.open(S);
      const calendrier = (${monde})(CDWorldCareer.edition(S), CDWorldCareer.active,
        CDWorldInitialContracts, CDWorldLnrCalendar, CDWorldSeniorCalibration, CDWorldPlayerCorrections);
      const { entry } = calendrier.multiplex(S);
      while (CDWorldCareer.calendarToday(S) < '2027-03-01') {
        for (const f of CDWorldCareer.fixtures(S)) {
          const resultat = { pair: [f.homeId, f.awayId], score: [3, 0], tries: [0, 0],
            stats: [{ ...makeStats(), goals: 1, goalAttempts: 1 }, makeStats()], weather: 'Sec', duration: 80 };
          if (!['league', 'pool', 'promotion'].includes(f.phase)) {
            resultat.winner = f.homeId;
            resultat.decision = { method: 'score', extraTime: false, redCards: [0, 0] };
          }
          S.history.push(entry(f, resultat));
        }
        S.worldMode.week++;
        calendrier.planStages(S);
        calendrier.sync(S);
      }
      const c = club(), p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
      Object.assign(p, { age: 27, salary: 100000, contractEnd: S.season });
      Object.assign(p.dev, { retireAge: 38, minutes: 700, appearances: 10, seasonStart: p.rating - 1 });
      c.cash = 7000000;
      S.salaryDemandVersion = 1;
      if (askingWage(p, 'renew') !== 101000) throw Error('Demande du cadre : ' + askingWage(p, 'renew'));
      const restants = c.players.filter(q => q !== p);
      const { limite, plafond } = dsContratsLimites();
      if (plafond < limite + 500) throw Error('Il faut de la marge sous le plafond de la ligue');
      const masse = Math.floor(limite) - 100500;
      restants.forEach((q, i) => {
        q.contractEnd = S.season + 1;
        q.dev.retireAge = Math.max(q.dev.retireAge, q.age + 2);
        q.salary = Math.floor(masse / restants.length) + Number(i < masse % restants.length);
      });
      return p.id;
    })()`);
}

// La fixture conserve le journal du moteur d’époque (en-tête inclus), sans le profil Monde de plusieurs Mo.
function installer(dataDir, cas, fixture) {
  const hebdomadaire = ['contre', 'joker'].includes(cas);
  const jeu = M.ouvrir({ ...options, dataDir, hebdomadaire });
  try {
    M.creer(jeu, 0);
    jeu.call('set_delegation', { key: 'contracts', enabled: false });
    assert.equal(preparer(jeu.bridge.vm.run, cas), fixture.id);
    jeu.call('save');
  } finally { jeu.fermer(); }
  const dossier = path.join(dataDir, 'PrototypeGodot');
  assert.equal(J.sha256(fs.readFileSync(path.join(dossier, 'donnees.json'))), fixture.journal[0].base,
    'profil de départ identique à la sauvegarde historique');
  fs.writeFileSync(path.join(dossier, J.FILE), fixture.journal.map(ligne => JSON.stringify(ligne) + '\n').join(''));
}

// Lignes et observations recueillies avant fermeture avec les moteurs dd91b1d76 et 0e3c3a408.
const fixture = JSON.parse(gunzipSync(fs.readFileSync(path.join(__dirname, '../fixtures/journal-prolongations.json.gz'))));
module.exports = { options, preparer, installer, fixture };
