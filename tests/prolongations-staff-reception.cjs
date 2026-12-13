'use strict';

const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true, journal: true };
const courrier = (model, type, joueur) => model.clubLife.clubMail.mails.find(m => m.type === type && m.joueur === joueur);

function preparerJoueur(jeu) {
  creer(jeu, 0);
  return jeu.bridge.vm.run(`(() => {
    const c = club();
    const p = c.players.reduce((a, b) => roleNote(a) >= roleNote(b) ? a : b);
    for (const q of c.players) if (q !== p) { q.contractEnd = S.season + 1; q.salary = 1000; }
    Object.assign(p, { age: 27, salary: 99000, contractEnd: S.season });
    Object.assign(p.dev, { retireAge: 38, minutes: 700, appearances: 10, seasonStart: p.rating - 3 });
    Object.assign(c, { cash: 10000000 });
    S.salaryDemandVersion = 1;
    return p.id;
  })()`);
}

function recevoirCourrier(run, date) {
  run(`{
    const jour = ${JSON.stringify(date)}, boite = nativeSystems.domain('clubMail');
    boite.recevoir(S, new Date(Date.parse(jour) - 86400000).toISOString().slice(0, 10));
    boite.recevoir(S, jour);
  }`);
}

test('Monde : la lettre et l’annonce d’une ancienne prolongation conservent leurs montants à la reprise', () => {
  const jeu = ouvrir(options);
  let reprise;
  try {
    const id = preparerJoueur(jeu), { run } = jeu.bridge.vm;
    const { date, annonces } = JSON.parse(run(`JSON.stringify((() => {
      const joueurs = club().players;
      const premier = joueurs.find(x => x.id === ${JSON.stringify(id)});
      const date = dsContratsAujourdhui(), fin = S.season + 2, salaire = 100200;
      const bureau = S.manager.contractDesk = { season: S.season, decisions: [] };
      const annonces = [premier, joueurs.find(p => p !== premier)].map((p, index) => {
        // La deuxième promesse a déjà été corrigée par une ancienne reprise qui conservait l’annonce originale.
        bureau.decisions.push({
          id: p.id, name: p.name, pos: p.pos, age: p.age, d: 'prolonge', raison: 'cadre',
          oldSalary: p.salary, oldEnd: S.season, salary: index === 0 ? salaire : 100000, end: fin, fee: 0, date,
          etat: 'actif', final: false,
        });
        p.contractEnd = fin;
        const texte = p.name + ' prolonge jusqu’à la fin de la saison ' + libelleSaison(fin) +
          ', à ' + money(salaire) + ' par semaine dès la saison prochaine (décision du directeur sportif).';
        transferEvent(texte);
        return { nom: p.name, texte };
      });
      return { date, annonces };
    })())`));
    recevoirCourrier(run, date);
    let model = jeu.call('snapshot');
    assert.match(courrier(model, 'ds_prolongation', id)?.corps || '', /5 210 400/);
    assert.ok(annonces.every(({ texte }) => model.messages.includes(texte)));
    jeu.call('save');
    jeu.bridge.close();

    reprise = ouvrir({ ...options, dataDir: jeu.dataDir });
    model = reprise.call('snapshot');
    assert.ok(model.meta.autosave, 'journal actif');
    assert.match(courrier(model, 'ds_prolongation', id)?.corps || '', /5 210 400/);
    const relire = reprise.bridge.vm.run;
    for (const { nom, texte } of annonces) {
      assert.deepEqual(model.messages.filter(m => m.startsWith(nom + ' prolonge')), [texte]);
      assert.ok(relire(`S.economy.transfers.some(t => t.text === ${JSON.stringify(texte)})`));
      assert.ok(relire(`S.manager.inbox.some(m => m.title === ${JSON.stringify(texte)})`));
    }
  } finally {
    if (reprise) reprise.fermer();
    jeu.fermer();
  }
});

test('Monde : « Le prolonger quand même » annonce le salaire signé dans sa réponse', () => {
  const jeu = ouvrir(options);
  try {
    const id = preparerJoueur(jeu), { run } = jeu.bridge.vm;
    const date = run(`(() => {
      const p = club().players.find(x => x.id === ${JSON.stringify(id)}), date = dsContratsAujourdhui();
      if (askingWage(p, 'renew') <= 100000) throw Error('La demande doit dépasser la borne');
      S.manager.contractDesk = { season: S.season, decisions: [{
        id: p.id, name: p.name, pos: p.pos, age: p.age, d: 'libere', raison: 'budget',
        oldSalary: p.salary, oldEnd: p.contractEnd, salary: p.salary, end: p.contractEnd,
        fee: 0, date, etat: 'actif', final: false,
      }] };
      return date;
    })()`);
    recevoirCourrier(run, date);
    const avant = courrier(jeu.call('snapshot'), 'ds_depart', id);
    assert.ok(avant?.reponses.find(r => r.id === 'garder')?.disponible, 'le manager peut garder le joueur');
    jeu.call('save');
    const model = jeu.call('club_mail_reply', { id: avant.id, choice: 'garder' });
    assert.equal(model.meta.autosave.pending, 1, 'la décision est inscrite dans le journal');
    assert.equal(run('S.manager.contractDesk.decisions[0].salary'), 100000);
    const montant = /100[\u202f\u00a0 ]000[\u202f\u00a0 ]€/u;
    assert.match(model.meta.clubMailReply.resultat, montant, 'montant confirmé dès la réponse');
    assert.match(courrier(model, 'ds_depart', id)?.resultat || '', montant, 'même montant dans la lettre conservée');
  } finally {
    jeu.fermer();
  }
});
