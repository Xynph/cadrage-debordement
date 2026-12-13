'use strict';
// Date écrite à la signature pendant l'avant-saison (carrière Monde) : le fil des échanges, la conclusion et l'arrivée portent le
// jour de la barre (13 juillet), plus l'ouverture du calendrier (17 août). Marque de rejeu `vDate` : une ligne de journal sans marque
// (écrite par l'ancien moteur) se rejoue avec l'ancienne date, au bit près.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const lire = (jeu, expr) => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + expr + ')'));
const dates = jeu => {
  const A = Object.values(lire(jeu, 'S.affairesTransferts.affaires'))[0];
  return { ouverteJour: A.ouverteJour, conclu: A.conclu, echanges: A.echanges.map(e => e.jour), arrivee: A.suiviRecrue?.arrivee, graine: jeu.bridge.vm.seed(), cash: lire(jeu, 'club().cash') };
};

function signerUnLibre(dossier) {
  const jeu = ouvrir({ dataDir: dossier, seed: 4242, testVm: true, journal: true, savePolicy: 'mois' });
  creer(jeu, 102);
  jeu.bridge.vm.run('S.budgetTransferts&&(S.budgetTransferts.enveloppe=8e6);club().cash=3e7');
  jeu.call('save');
  const plancher = lire(jeu, "typeof budgetActif==='function'&&budgetActif()?budgetPlancherHebdo():1000");
  const ids = jeu.call('snapshot').market.filter(p => p.available && p.agent && p.salary >= plancher * 3).map(p => p.id);
  const id = lire(jeu, `${JSON.stringify(ids)}.find(id=>{const p=S.market.find(x=>x.id===id);return p&&careerContractYears(p)>=2&&club().cash>=contractFee(p,'recruit');})`);
  let a = null, salaire = jeu.call('affaire_devis_contrat', { playerId: id }).meta.devis.agent.demande.salaire;
  for (let i = 0; i < 4 && (!a || a.etape < 4); i++) { a = jeu.call('affaire_contrat', { playerId: id, salaire, saisons: 2 }).meta.affaire; salaire = a.agent?.demande?.salaire ?? salaire; }
  const signee = jeu.call('affaire_signer', { id: a.id }).meta.affaire;
  const barre = jeu.call('snapshot').meta.calendarToday; // vide le tampon d'écriture du journal
  return { jeu, barre, bilanArrivee: signee.bilan?.arrivee };
}

const copier = (de, vers) => { fs.cpSync(de, vers, { recursive: true }); fs.rmSync(path.join(vers, 'PrototypeGodot', 'profil.lock'), { force: true }); };

test('Signature d’un libre pendant l’avant-saison : toutes les dates écrites sont celles de la barre, et le rejeu les garde', { timeout: 900000 }, () => {
  const racine = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-date-'));
  try {
    const { jeu, barre, bilanArrivee } = signerUnLibre(path.join(racine, 'jeu'));
    let neuf;
    try {
      assert.match(barre, /^\d{4}-\d{2}-\d{2}$/, 'la barre donne un jour');
      assert.notEqual(lire(jeu, 'CDWorldCareer.calendarToday(S)'), barre, 'avant-saison : le calendrier d’ouverture n’est pas le jour de la barre');
      neuf = dates(jeu);
      for (const [nom, valeur] of [['ouverture de l’affaire', neuf.ouverteJour], ['conclusion', neuf.conclu], ['arrivée', neuf.arrivee], ['arrivée vue par l’écran', bilanArrivee]]) assert.equal(valeur, barre, nom + ' = jour de la barre');
      assert.ok(neuf.echanges.length >= 2 && neuf.echanges.every(j => j === barre), 'le fil des échanges est daté du jour de la barre');
      const lignes = fs.readFileSync(path.join(racine, 'jeu', 'PrototypeGodot', 'journal-actions.jsonl'), 'utf8').split('\n').filter(Boolean);
      assert.ok(lignes.some(l => l.includes('"vDate":1')), 'les nouvelles lignes portent la marque vDate');
      copier(path.join(racine, 'jeu'), path.join(racine, 'neuf'));
      copier(path.join(racine, 'jeu'), path.join(racine, 'ancien'));
    } finally { jeu.fermer(); }
    // Marque présente : rejeu identique (dates du jour de la barre).
    const rejoue = ouvrir({ dataDir: path.join(racine, 'neuf'), seed: 4242, testVm: true, journal: true, savePolicy: 'mois' });
    try { assert.deepEqual(dates(rejoue), neuf, 'le journal rejoué redonne les mêmes dates'); } finally { rejoue.fermer(); }
    // Marque retirée (ligne écrite par l’ancien moteur) : ancienne date, celle de l’ouverture du calendrier.
    const fichier = path.join(racine, 'ancien', 'PrototypeGodot', 'journal-actions.jsonl');
    fs.writeFileSync(fichier, fs.readFileSync(fichier, 'utf8').replaceAll('"vDate":1,', '').replaceAll(',"vDate":1', ''));
    assert.ok(!fs.readFileSync(fichier, 'utf8').includes('vDate'), 'marque retirée');
    const ancien = ouvrir({ dataDir: path.join(racine, 'ancien'), seed: 4242, testVm: true, journal: true, savePolicy: 'mois' });
    try {
      const d = dates(ancien);
      const ouverture = lire(ancien, 'CDWorldCareer.calendarToday(S)');
      assert.equal(d.conclu, ouverture, 'sans marque : conclusion datée de l’ouverture du calendrier');
      assert.equal(d.arrivee, ouverture, 'sans marque : arrivée datée de l’ouverture du calendrier');
      assert.ok(d.echanges.every(j => j === ouverture), 'sans marque : échanges datés de l’ouverture du calendrier');
      assert.equal(d.cash, neuf.cash, 'la caisse ne dépend pas de la date écrite');
    } finally { ancien.fermer(); }
  } finally { fs.rmSync(racine, { recursive: true, force: true }); }
});
