'use strict';
// Mise en place commune des suites tests/finisseurs-2.cjs et tests/finisseurs-3.cjs (tests/finisseurs.cjs la garde dans son fichier) :
// carrière Monde jusqu'au match, proposition du staff lue (`prepa`), état avant le match gardé dans globalThis.__avant du moteur.
const assert = require('node:assert/strict');
const { ouvrir, creer, jusquAuMatch } = require('./carriere-monde.cjs');

function banc() {
  const jeu = ouvrir({ hebdomadaire: true, testVm: true });
  const vm = jeu.bridge.vm;
  const J = code => JSON.parse(vm.run(`JSON.stringify((()=>{${code}})())`, 600000));
  const passerCauserie = m => { const s = m.clubLife?.matchTalks?.scene; return s && s.phase !== 'post' ? jeu.call('match_talk_continue', { key: s.key, phase: s.phase, skip: true }) : m; };
  // Joue jusqu'à la minute visée (ou la fin), en reprenant les pauses et la mi-temps.
  function jusqua(m, minute) {
    for (let n = 0; n < 200 && !m.live.finished; n++) {
      if (J('return matchMinute(S.live)') >= minute) break;
      m = passerCauserie(m);
      if (m.live.paused) m = jeu.call('pause', { paused: false });
      m = jeu.call('tick', { steps: 2 });
    }
    return passerCauserie(m);
  }
  const entres = () => J('const l=S.live,u=l.userSide;return l.subs.filter(s=>s.side===u).map(s=>({minute:s.minute,in:s.in,reason:s.reason}))');

  let m = jusquAuMatch(jeu, creer(jeu));
  if (m.selection?.errors?.length) m = jeu.call('auto_lineup');
  const prepa = m.clubLife.finisseurs;
  assert.throws(() => jeu.call('finisseurs_plan', { plan: 'base', vagues: [{ minute: 50, quand: 'toujours', lignes: [{ slot: 0, banc: 1 }, { slot: 0, banc: 2 }] }] }), /Vagues invalides/);
  vm.run('globalThis.__avant=JSON.stringify(S);');
  return { assert, jeu, vm, J, passerCauserie, jusqua, entres, m, prepa };
}

module.exports = { banc };
