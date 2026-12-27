'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const options = { hebdomadaire: true, testVm: true, leanModel: true };
const lire = (jeu, source) => JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{${source}})())`));

// Vente de 100 000 € pour un prêt de 300 000 € : la réponse du courrier annonce ce que le club doit encore.
test('Monde : la confirmation de vente pour le prêt annonce le solde réellement dû', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 19);
    const id = lire(jeu, `
      const c = club(), joueur = c.players[c.players.length - 1];
      // Joueur encore sous contrat, dont l'indemnité peut atteindre 100 000 € (plafond : 4 000 € × 52).
      joueur.salary = 4000; joueur.contractEnd = S.season + 1;
      pretsEtat()[c.id] = { restant: 300000, annuite: 100000, saison: S.season - 1, dernier: 300000,
        vente: { joueur: joueur.id, prix: 100000 } };
      worldClub(c.id).debt = 300000;
      // Une première réception ne fait que mémoriser la boîte : la veille, puis le jour du courrier.
      const jour = CDWorldCareer.calendarToday(S), veille = new Date(Date.parse(jour) - 86400000).toISOString().slice(0, 10);
      nativeSystems.domain('clubMail').recevoir(S, veille);
      nativeSystems.domain('clubMail').recevoir(S, jour);
      return S.clubMail.mails.find(m => m.type === 'pret_actionnaire')?.id ?? null;`);
    assert.ok(id, 'le courrier du président sur le prêt est reçu');
    const r = jeu.call('club_mail_reply', { id, choice: 'vendre' }).meta.clubMailReply;
    assert.doesNotMatch(r.resultat, /prêt est remboursé/);
    assert.match(r.resultat, /Le club doit aujourd’hui 200 000 € à l’actionnaire\./);
  } finally { jeu.fermer(); }
});

// Apport exceptionnel A2R (900 000 €) puis soutien ordinaire (542 900 €) : le président nomme les deux versements.
test('Monde : la clôture nomme l’apport A2R et le soutien du propriétaire quand les deux sont versés', () => {
  const jeu = ouvrir(options);
  try {
    creer(jeu, 15);
    const r = lire(jeu, `
      const compte = { ...S.clubBudget.clubs[S.club], type: 'mecene', reserve: 1000000, enveloppe: 1000000,
        depart: 1000000, recettes: 10000000, masse: 3000000, apportExceptionnel: 900000, rembourse: 0 };
      return nativeClubBudget.cloture({ division: 'accession', compte, tresorerie: -100000, rang: 9, taille: 16, joue: true });`);
    assert.equal(r.apport, 542900);
    assert.ok(r.messages.some(m => /542 900 €/.test(m)), 'le soutien ordinaire est annoncé : ' + r.messages.join(' | '));
    assert.ok(r.messages.some(m => /A2R/.test(m) && /900 000 €/.test(m)), 'l’apport A2R est annoncé : ' + r.messages.join(' | '));
  } finally { jeu.fermer(); }
});

// Audition sous l'ancien calcul (principal compté comme une perte) : apport exigé ; à la reprise, la mesure est ramenée
// à la non-homologation. L'ancienne demande d'apport ne propose plus de réponse, la décision révisée arrive par courrier.
test('Monde : après révision d’une sanction A2R, l’ancienne demande d’apport ne propose plus de réponse', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-a2r-revision-'));
  let jeu = ouvrir({ ...options, dataDir });
  try {
    creer(jeu, 88);
    const run = script => jeu.bridge.vm.run(script);
    run(`{
      const compte = S.clubBudget.clubs[S.club];
      Object.assign(compte, { type: 'association', enveloppe: 0, depart: 1350000, reserve: 1600000, recettes: 4600000,
        charges: 4900000, rembourse: 0 });
      club().cash = compte.depart - 600000;
      pretsEtat()[S.club] = { restant: 600000, annuite: 300000, saison: S.season - 1, dernier: 900000, repondu: true };
      worldClub(S.club).debt = 600000;
      nativeSystems.domain('clubMail').recevoir(S, '2027-06-13');
      a2rAudition('2027-06-14');
      compte.rembourse = 300000;
      delete S.a2r.decisions[S.club].calculPrincipal;
      nativeSystems.domain('clubMail').recevoir(S, '2027-06-14');
    }`);
    assert.equal(run('a2rDecision(S.club).niveau'), 3);
    assert.equal(run(`S.clubMail.mails.find(m => m.type === 'a2r_apport')?.status`), 'nouveau');
    jeu.call('save');
    jeu.fermer();
    jeu = ouvrir({ ...options, dataDir });
    jeu.call('snapshot');
    assert.equal(run('a2rDecision(S.club).niveau'), 2);
    run(`nativeSystems.domain('clubMail').recevoir(S, '2027-06-15')`);
    const boite = lire(jeu, `return S.clubMail.mails.filter(m => /^a2r_/.test(m.type)).map(m => [m.type, m.status]);`);
    assert.deepEqual(boite, [['a2r_apport', 'classe'], ['a2r_homologation', 'nouveau']]);
  } finally {
    jeu.fermer();
    fs.rmSync(dataDir, { recursive: true, force: true });
  }
});
