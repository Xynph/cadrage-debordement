'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const { gardeAffaires } = require('../native/engine/affaires-transferts.json');

const jeu = ouvrir({ testVm: true, rapide: true });
try {
  creer(jeu);
  const { run } = jeu.bridge.vm;
  const lire = source => JSON.parse(run('JSON.stringify(' + source + ')'));
  run(`(() => {
    const vendeur = S.clubs.find(c => c.id !== S.club && professionalPlaces(c) > 0);
    const rival = S.clubs.find(c => c.id !== vendeur.id && c.id !== S.club);
    const date = venteJour(), etat = S.affairesTransferts = { version: 1, suivant: 4, affaires: {} };
    // Historique d'une ancienne sauvegarde : deux recrues arrivées et un départ définitif chez le rival.
    const dossier = (id, p) => ({
      id, sens: 'achat', playerId: p.id, nom: p.name, clubId: vendeur.id, acheteurId: S.club,
      etape: 4, statut: 'conclu', ouverteJour: date, conclu: date, echeanceJour: null, reponseJour: null,
      echanges: [{ jour: date, de: 'nous', kind: 'signature', montant: 25000, unite: 'eur', verdict: 'ok' }],
      propositions: { n: 1, max: 3 }, reaction: null, club: { demandeMin: null }, agent: { demande: null },
      indemnite: 25000, accord: { indemnite: 25000, salaire: p.salary, saisons: 2, arrivee: 'immediate' },
    });
    etat.affaires.a1 = dossier('a1', club().players[0]);
    etat.affaires.a2 = { ...dossier('a2', club().players[1]), libre: true, clubId: -1, journee: S.season + ':' + S.economy.week };
    etat.affaires.a3 = { ...dossier('a3', rival.players[0]), statut: 'perdu', etape: 2, accord: null,
      rival: { clubId: rival.id, nom: rival.name, statut: 'gagne', etape: 'club' },
      echanges: [{ jour: date, de: 'club', kind: 'refus', montant: 25000, unite: 'eur', verdict: 'non' }] };
    vendeur.cash = 3e6;
    const joueurs = club().players.slice(2).filter(p => p.dev && calIndemnite(p, 100000) >= 21000);
    S.economy.offers = ['relance', 'identite'].map((id, i) => ({
      id, playerId: joueurs[i].id, buyer: vendeur.id, fee: 20000, expires: S.economy.week + 1,
    }));
    const sujets = ['a1', 'a2', 'a3', 'v:relance', 'v:identite'];
    const courrier = nativeSystems.domain('clubMail');
    for (let j = 1; j <= 45 && !sujets.every(id => S.clubMail?.mails.some(m => m.affaire === id)); j++) {
      courrier.recevoir(S, new Date(Date.parse(date + 'T00:00:00Z') + j * 86400000).toISOString().slice(0, 10));
    }
  })()`);
  const ids = ['a1', 'a2', 'a3', 'v:relance', 'v:identite'];
  assert.deepEqual(lire('S.clubMail.mails.filter(m => m.affaire).map(m => m.affaire).sort()'), [...ids].sort());
  assert.equal(jeu.call('sale_answer', { offerId: 'relance', action: 'counter', percent: 5 }).meta.saleAnswer.raised, true);
  jeu.call('sale_answer', { offerId: 'identite', action: 'decline' });
  run(`(() => {
    S.economy.week += 2;
    const st = S.clubMail, m = st.mails.find(x => x.affaire === 'v:identite');
    // Anciens formats valides : club numérique en texte et référence homonyme d'une autre offre.
    m.club = String(m.club);
    st.mails.unshift({ ...m, id: 'mail-' + (++st.seq), player: club().players.find(p => p.id !== m.player).id, club: S.club });
    const dossiers = S.affairesTransferts.affaires;
    for (let i = 0; i < ${gardeAffaires}; i++) {
      const offerId = 'clos-' + i, id = 'v:' + offerId;
      dossiers[id] = { ...dossiers['v:identite'], id, offerId };
    }
    const o = { ...venteOffre('relance'), id: 'declencheur', expires: S.economy.week };
    S.economy.offers = [o];
    nativeSystems.domain('clubMail').validate(S);
  })()`);
  const vue = () => {
    const dossiers = lire("nativeSystems.domain('affairesTransferts').project().affaires");
    return ids.map(id => dossiers.find(d => d.id === id));
  };
  const avant = vue();
  assert.deepEqual(avant.map(a => a.statut), ['conclu', 'conclu', 'perdu', 'abandonne', 'refuse']);
  run("affairesVenteReponse({ offerId: 'declencheur', action: 'decline' }, () => venteRepondre({ offerId: 'declencheur', action: 'decline' }))");
  let erreur = null;
  try { run("nativeSystems.domain('affairesTransferts').validate(S)"); } catch (e) { erreur = e.message; }
  assert.deepEqual({
    etats: vue().map(a => a?.statut),
    archivesLiberees: lire(`${JSON.stringify(ids)}.filter(id => Object.hasOwn(S.affairesTransferts.affaires, id))`),
    erreur,
  }, { etats: avant.map(a => a.statut), archivesLiberees: [], erreur: null });
  assert.deepEqual(vue(), avant, 'même club, échanges, montants et rival en rouvrant les lettres après purge');
  console.log('Purge : les lettres retrouvent la signature, le rival ou la dernière offre relancée et expirée.');
} finally {
  jeu.fermer();
}
