'use strict';
// Fenêtre Traitement (lot L3 « le temps qui défile », 04/12/2026) : pendant les tranches partielles de « Continuer »,
// le moteur joint à `progress` la liste légère des courriers du club arrivés depuis le début de l'avance (id, date,
// heure, catégorie, expéditeur, titre). Lecture seule : à graine égale, une carrière jouée par tranches d'un jour (avec
// ces listes) et la même jouée d'une traite (sans tranche) ont le même état et la même graine à chaque arrêt.

const assert = require('node:assert/strict');
const { test } = require('node:test');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const M = require('./helpers/carriere-monde.cjs');
const installerHorloge = require('./helpers/horloge-continuer.cjs');
const horloge = require('../native/engine/horloge.cjs');

const sha = text => crypto.createHash('sha256').update(text, 'utf8').digest('hex');
const ouvrir = dir => M.ouvrir({ dataDir: dir, deferredCommits: true, testVm: true, mandatoryPress: false });
// Sept appuis : une blessure d’amical ajoute un arrêt en préparation ; il en faut un après l’ouverture, où arrivent les courriers.
const APPUIS = Number(process.env.TRAITEMENT_APPUIS || 7);

function creer() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-traitement-'));
  const jeu = ouvrir(dir);
  try { jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' })); jeu.call('save'); } finally { jeu.bridge.close(); }
  return dir;
}

// Joue APPUIS fois « Continuer » ; `tranches` : une journée par réponse partielle (budget 1 ms, horloge factice).
function parcours(origine, tranches) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-traitement-'));
  fs.cpSync(origine, dir, { recursive: true });
  fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
  const jeu = ouvrir(dir);
  const etapes = [], listes = [];
  try {
    let m = jeu.regler(jeu.call('snapshot'));
    for (let i = 0; i < APPUIS; i++) {
      m = jeu.regler(m);
      for (const decision of m.clubLife?.reprise?.due || []) m = jeu.regler(jeu.call('reprise_decide', { decision, option: 'equilibre' }));
      // Jour d'amical (lot 4) : « Jour suivant » le laisse au staff.
      if (m.next?.competitionId === 'amical' && m.meta.calendarCadence?.matchReady) { m = jeu.regler(jeu.call('advance_day', { fromDate: m.meta.calendarToday })); i--; continue; }
      if (m.meta.calendarCadence?.matchReady && m.next) { m = M.jouerLeMatch(jeu, m); continue; }
      const depart = m.meta.calendarToday;
      let r;
      if (tranches) {
        const retablir = installerHorloge(1);
        try {
          r = jeu.brut('advance_until_event', { fromDate: depart, budgetMs: 1, partial: true });
          for (let k = 0; k < 200 && r.ok && r.model === null; k++) {
            listes.push({ depart, progress: r.progress });
            r = jeu.brut('advance_until_event', { fromDate: r.progress.today, budgetMs: 1, partial: true });
          }
        } finally { retablir(); }
      } else r = jeu.brut('advance_until_event', { fromDate: depart });
      assert.equal(r.ok, true, r.error);
      m = r.model;
      etapes.push({ date: m.meta.calendarToday, arret: m.meta.advanceUntilEvent?.stop?.kind, etat: sha(jeu.bridge.vm.run('JSON.stringify(S)')), graine: jeu.bridge.vm.seed(), courriers: m.meta.horloge?.courriers || {} });
      const scene = jeu.bridge.vm.run('S.sceneInvitations?.activeId||null');
      if (scene) m = jeu.call('scene_invitation_close', { id: scene, dismiss: true });
    }
    return { etapes, listes };
  } finally { jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true }); }
}

test('Traitement : courriers des tranches partielles, état de carrière identique', () => {
  const origine = creer();
  try {
    const avec = parcours(origine, true);
    const sans = parcours(origine, false);
    assert.equal(avec.etapes.length, sans.etapes.length);
    avec.etapes.forEach((a, i) => {
      const b = sans.etapes[i];
      assert.equal(a.date, b.date, `arrêt ${i + 1} : même date`);
      assert.equal(a.arret, b.arret, `arrêt ${i + 1} : même motif`);
      assert.equal(a.etat, b.etat, `arrêt ${i + 1} (${a.date}) : état de carrière identique`);
      assert.equal(a.graine, b.graine, `arrêt ${i + 1} : graine identique`);
    });
    assert.ok(avec.listes.length > 3, 'plusieurs tranches partielles : ' + avec.listes.length);
    let vus = 0;
    const toutes = Object.assign({}, ...avec.etapes.map(e => e.courriers));
    for (const { depart, progress } of avec.listes) {
      assert.ok(Array.isArray(progress.messages), 'progress.messages présent');
      for (const c of progress.messages) {
        vus++;
        assert.ok(c.date > depart && c.date <= progress.today, `courrier ${c.id} arrivé pendant l'avance (${c.date})`);
        assert.ok(horloge.valide(c.heure), `courrier ${c.id} : heure ${c.heure}`);
        assert.ok(c.expediteur && c.sujet && c.categorie && c.categorieLabel, `courrier ${c.id} complet : ` + JSON.stringify(c));
        // Même heure que celle du modèle rendu à l'arrêt (meta.horloge.courriers).
        if (toutes[c.id]) assert.equal(c.heure, toutes[c.id], `courrier ${c.id} : même heure qu'à l'arrêt`);
      }
    }
    assert.ok(vus > 0, 'au moins un courrier arrivé pendant les tranches');
  } finally { fs.rmSync(origine, { recursive: true, force: true }); }
});
