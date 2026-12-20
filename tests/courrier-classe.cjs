'use strict';
// Classe des courriers (decision / savoir) : native/engine/courrier-classe.cjs.
//   1. Chaque type du courrier du club est classé, de façon cohérente avec ses réponses et sa nature.
//   2. Chaque sorte de courrier des autres sources (et chaque `kind` international du moteur) est classée.
//   3. Carrière Monde : tout courrier projeté porte une classe, « decision » seulement s'il attend vraiment.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const DATA = require('../native/engine/club-mail.json');
const K = require('../native/engine/courrier-classe.cjs');
const M = require('./helpers/carriere-monde.cjs');
const { skipMatchTalk } = require('./helpers/scene-match-talks.cjs');

test('Courrier du club : aucun type sans classe, classe cohérente avec les réponses', () => {
  for (const [id, t] of Object.entries(DATA.types)) {
    const classe = K.classeType(id);
    assert.ok([K.DECISION, K.SAVOIR].includes(classe), id + ' : non classé');
    if (t.categorie === 'meteo') assert.equal(classe, K.SAVOIR, id + ' : la météo est toujours à savoir');
    else if (t.reponses.length > 0) assert.equal(classe, K.DECISION, id + ' : des réponses sont proposées');
    else if (t.nature === 'action' && t.ecran) assert.equal(classe, K.DECISION, id + ' : une action qui ouvre un écran');
    else if (['offre_transfert', 'precontrat_approche'].includes(id)) assert.equal(classe, K.DECISION, id + ' : geste à échéance');
    else assert.equal(classe, K.SAVOIR, id + ' : rien n\'est attendu');
  }
  assert.equal(K.classeType('type_inconnu'), K.SAVOIR);
  // Repères nommés : décisions attendues et simples informations.
  for (const id of ['agent', 'prolongation', 'temps_de_jeu', 'joker_medical']) assert.equal(K.classeType(id), K.DECISION, id);
  for (const id of ['meteo', 'tests_reprise', 'vente_executee', 'bilan_championnat']) assert.equal(K.classeType(id), K.SAVOIR, id);
});

test('Courrier du club : un courrier à échéance ou à trancher n\'est jamais « à savoir »', () => {
  for (const [id, t] of Object.entries(DATA.types)) {
    if (t.categorie === 'meteo') continue;
    const texte = JSON.stringify(t.formulations || []);
    // Échéance ou délai donné au joueur dans le texte, ou invitation explicite à accepter / refuser.
    const attend = /\{(echeance|delai|limite)\}/.test(texte) || /(accepter|refuser)/i.test(texte) && /tu peux/i.test(texte);
    if (attend) assert.equal(K.classeCourrierClub({ type: id, status: 'nouveau' }), K.DECISION, id + ' : à trancher, caché dans « à savoir »');
  }
  // Repères nommés : toute offre reçue est à décider tant qu'elle attend, puis retombe à savoir.
  assert.equal(K.classeCourrierClub({ type: 'offre_transfert', status: 'nouveau' }), K.DECISION);
  assert.equal(K.classeCourrierClub({ type: 'offre_transfert', status: 'classe' }), K.SAVOIR);
  assert.equal(K.classeCourrierClub({ type: 'precontrat_approche', status: 'nouveau' }), K.DECISION);
});

test('Courrier du club : une décision répondue ou classée retombe à savoir', () => {
  assert.equal(K.classeCourrierClub({ type: 'agent', status: 'nouveau' }), K.DECISION);
  for (const status of ['repondu', 'classe', 'info']) assert.equal(K.classeCourrierClub({ type: 'agent', status }), K.SAVOIR, status);
  assert.equal(K.classeCourrierClub({ type: 'meteo', status: 'nouveau' }), K.SAVOIR);
  assert.equal(K.classeCourrierClub(null), K.SAVOIR);
});

test('Autres sources : chaque sorte est classée, chaque kind international du moteur aussi', () => {
  for (const sorte of Object.keys(K.AUTRES)) {
    assert.ok([K.DECISION, K.SAVOIR].includes(K.classeAutre(sorte)), sorte);
    assert.equal(K.classeAutre(sorte, false), K.SAVOIR, sorte + ' : plus rien en attente');
  }
  assert.throws(() => K.classeAutre('sorte_inventee'), /non classée/);
  for (const sorte of ['actualite', 'changement_de_date', 'invitation_club', 'invitation_presse', 'tirage_ceremonie']) assert.ok(sorte in K.AUTRES, sorte);
  // Tout `kind` international écrit dans le moteur doit avoir sa classe (un nouveau kind casse ce test jusqu'à son classement).
  const dir = path.join(__dirname, '..', 'native', 'engine'), vus = new Set();
  for (const f of fs.readdirSync(dir).filter(x => x.startsWith('international-') && x.endsWith('.cjs')))
    for (const m of fs.readFileSync(path.join(dir, f), 'utf8').matchAll(/['"`](international_[a-z]+)['"`]/g)) vus.add(m[1]);
  assert.ok(vus.size >= 7, [...vus].join());
  for (const kind of vus) assert.ok(kind in K.AUTRES, kind + ' : kind international non classé');
});

test('Carrière Monde : tout courrier du club projeté porte une classe fiable', { timeout: 600000 }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-courrier-classe-'));
  const jeu = M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false, journal: true, savePolicy: 'semaine' });
  try {
    let m = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'veille' }));
    let vus = 0, decisions = 0;
    for (let i = 0; i < 200 && m.meta.calendarToday < '2026-10-14'; i++) {
      m = jeu.regler(m);
      for (const x of m.clubLife.clubMail.mails) {
        vus++;
        assert.ok([K.DECISION, K.SAVOIR].includes(x.classe), x.type + ' : classe ' + x.classe);
        if (x.classe === K.DECISION) {
          decisions++;
          assert.equal(x.status, 'nouveau', x.type);
          assert.equal(K.classeType(x.type), K.DECISION, x.type);
        } else if (x.status === 'nouveau' && x.reponses.length > 0) assert.equal(x.type === 'meteo' || x.categorie === 'meteo', true, x.type + ' : réponses attendues mais classé à savoir');
      }
      if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
      if (m.live) { m = jeu.regler(skipMatchTalk(jeu.call('finish_round'), jeu.call)); continue; }
      const r = jeu.brut('advance_until_event', { fromDate: m.meta.calendarToday, maxDays: Math.max(1, Math.min(7, Math.round((Date.parse('2026-10-14') - Date.parse(m.meta.calendarToday)) / 86400000))), stops: { messages: 'aucun' } });
      assert.equal(r.ok, true, r.error);
      m = r.model;
      const scene = jeu.bridge.vm.run('S.sceneInvitations?.activeId||null');
      if (scene) m = jeu.call('scene_invitation_close', { id: scene, dismiss: true });
    }
    assert.ok(vus > 0 && decisions > 0, vus + ' courriers, ' + decisions + ' décisions');
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
});
