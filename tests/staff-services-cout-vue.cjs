'use strict';

// Coût de la vue : le recrutement lit coutObservation à chaque instantané. Sans contrat au forfait, le bonus du staff
// parcourt le staff une seule fois, comme sur main (lenteur de x3,7 par match mesurée sur la PR #1519 avant correctif).
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { test } = require('node:test');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

test('Monde : coût d’observation sans contrat au forfait, staff parcouru une seule fois comme sur main', () => {
  const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-cout-vue-'));
  const jeu = ouvrir({ dataDir, hebdomadaire: true, testVm: true, leanModel: true });
  try {
    creer(jeu, 0);
    const run = code => jeu.bridge.vm.run(code);
    assert.equal(run('CDWorldEditions.forState(S).mode'), 'world-champ');
    const mesure = () => JSON.parse(run(`(()=>{
      const vrai=S.staffCareer;let n=0;
      const espion=new Proxy(vrai,{get(t,k,r){if(k==='people')n++;return Reflect.get(t,k,r);}});
      const s=new Proxy(S,{get(t,k,r){return k==='staffCareer'?espion:Reflect.get(t,k,r);}});
      const cout=CDStaffServices.coutObservation(s);
      return JSON.stringify({cout,lectures:n});
    })()`));
    const sans = mesure();
    console.log(JSON.stringify(sans));
    assert.equal(sans.lectures, 1, 'une seule lecture du staff sans contrat au forfait (main : une)');
    assert.ok(sans.cout > 0);
  } finally { jeu.fermer(); fs.rmSync(dataDir, { recursive: true, force: true }); }
});
