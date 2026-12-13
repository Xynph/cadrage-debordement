'use strict';
// Carrières de tests/horloge-journee.cjs et son scénario « Jour suivant », joué dans un second processus pendant que
// la suite joue les autres carrières : ~70 journées avancées une à une, la moitié de la durée de la suite, qui était
// coupée à 400 s sur un runner lent (07/12/2026). La suite compare ensuite son jour de match et son plafond à ceux
// obtenus par « Continuer ».
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { spawn } = require('node:child_process');
const H = require('../../native/engine/horloge.cjs');
const M = require('./carriere-monde.cjs');

const min = h => Number(h.slice(0, 2)) * 60 + Number(h.slice(3));
// Écritures comme dans le jeu (journal des décisions, sauvegarde différée) : sans le journal, chaque commande
// réécrivait toute la carrière.
const ouvrir = dataDir => M.ouvrir({ dataDir, deferredCommits: true, journal: true, testVm: true, mandatoryPress: false });
const coupDEnvoi = jeu => jeu.bridge.vm.run(`(()=>{const f=CDWorldCareer.matchFixture(S);return f?nativeWorldSchedule(f,CDWorldCareer.edition(S).registry).kickoffLocal:null})()`);

// Chemin « Jour suivant » (hors Continuer), carrière neuve : jour par jour jusqu'au jour de match, puis rechargement.
function jouer(dir) {
  let jeu = ouvrir(dir), jour = null, cap;
  try {
    let model = jeu.regler(jeu.call('new_career', { mode: 'world-champ', club: 102, start: 'premiers-clubs' }));
    for (const decision of ['amicaux', 'stage']) model = jeu.call('reprise_decide', { decision, option: 'equilibre' });
    for (let i = 0; i < 80 && !jour; i++) {
      model = jeu.regler(jeu.call('advance_day', { fromDate: model.meta.calendarToday }));
      if (model.meta.calendarCadence?.matchReady) {
        jour = model.meta.calendarToday;
        const ko = coupDEnvoi(jeu);
        assert.ok(H.valide(ko), 'coup d’envoi connu : ' + ko);
        cap = H.heureArret({ kind: 'match' }, jour, { coupDEnvoi: ko });
        assert.ok(min(model.meta.horloge.heure) <= min(cap), `Jour suivant : ${model.meta.horloge.heure} > avant-match ${cap}`);
        jeu.call('save');
      }
    }
    assert.ok(jour, 'jour de match atteint par « Jour suivant »');
    jeu.bridge.close();
    fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
    jeu = ouvrir(dir);
    const recharge = jeu.call('snapshot');
    assert.equal(recharge.meta.calendarToday, jour);
    assert.ok(min(recharge.meta.horloge.heure) <= min(cap), `Jour suivant rechargé : ${recharge.meta.horloge.heure} > avant-match ${cap}`);
  } finally { try { jeu.bridge.close(); } catch {} }
  return { jour, cap };
}

// Lance `jouer` dans un second processus. Sortie dans un fichier : un tube se remplirait pendant que la suite, occupée
// par ses carrières, ne le lit pas. `attendre` rend { jour, cap } ou échoue avec la fin de la sortie.
function lancer(racine) {
  const dir = path.join(racine, 'jour-suivant'), sortie = dir + '.log', resultat = dir + '.json';
  const fd = fs.openSync(sortie, 'w');
  const env = { ...process.env };
  delete env.NODE_TEST_CONTEXT;
  const enfant = spawn(process.execPath, [__filename, dir, resultat], { stdio: ['ignore', fd, fd], env, windowsHide: true });
  fs.closeSync(fd);
  const fin = new Promise(resolve => {
    enfant.on('error', erreur => resolve({ cause: erreur.message }));
    enfant.on('exit', (code, signal) => resolve({ code, cause: signal || 'code ' + code }));
  });
  return {
    async attendre() {
      const { code, cause } = await fin;
      assert.equal(code, 0, `« Jour suivant » (second processus) : ${cause}\n${fs.readFileSync(sortie, 'utf8').slice(-4000)}`);
      return JSON.parse(fs.readFileSync(resultat, 'utf8'));
    },
    arreter() { if (enfant.exitCode === null) enfant.kill(); },
  };
}

if (require.main === module) {
  const [dir, resultat] = process.argv.slice(2);
  fs.writeFileSync(resultat, JSON.stringify(jouer(dir)));
}
module.exports = { min, ouvrir, coupDEnvoi, lancer };
