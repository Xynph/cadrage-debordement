'use strict';
// Championnat japonais : trois piliers droits blessés, il en reste un pour deux places de la feuille. Les quotas laissaient vide
// une aile : 44 ailiers signés d'un coup, plafond de 100 joueurs, semaine refusée à chaque essai (carrière figée, 30/12/2026).
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');
const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true, projectionMinimale: true });
try {
  creer(jeu, 29);
  const r = JSON.parse(jeu.bridge.vm.run(`JSON.stringify((()=>{const out=[];
    for(const id of S.worldMode.leagues['jlo-d1'].members){
     const c=S.clubs[id],droits=c.players.filter(p=>benchEligible(p,2)||slotEligible(p,2)).sort((a,b)=>b.rating-a.rating);
     // Il reste un pilier droit formé à l'étranger, qui prend une des places comptées par les quotas.
     for(const p of droits)p.injury=4;
     let n=600,p;do p=academyPlayer(id,2,S.season,n++,true);while(youthHeritage(p.id,'JPN')==='JPN'||c.players.some(q=>q.id===p.id));
     p.rating=58;delete p.skills;ensureSkills(p);ensureContract(p);ensureDevelopment(p);c.players.push(p);
     // Ses autres joueurs venus d'ailleurs sont ses meilleurs : la feuille dépasse le quota de titulaires et libère des places derrière.
     const cat=CDWorldCareer.edition(S).registry.japanCategories;
     for(const q of c.players)if(cat[q.id]&&cat[q.id].category!=='A-1'&&POS.indexOf(q.pos)>2)q.rating=92;
     // Centre de formation vide : aucun pilier à promouvoir, le club doit signer des renforts.
     S.aiRoster.academies.find(a=>a.clubId===id)?.players.splice(0);
     const avant=c.players.length;let erreur=null;
     try{CDFranceCareer.ensureAISheet(c);}catch(e){erreur=e.message;}
     const s=buildSheet(c);out.push({id,avant,apres:c.players.length,erreur,places:[...s.lineup,...s.bench].filter(Boolean).length,
      ajoutes:c.players.slice(avant).map(p=>p.pos),masse:aiRosterPayroll(c),limite:aiRosterWageLimit(c)});
    }return out;})())`));
  if (process.env.CD_DETAIL) console.log(r.map(c => c.id + ' ' + c.avant + ' → ' + c.apres + ' ' + (c.erreur || '')).join('\n'));
  for (const c of r) {
    assert.equal(c.erreur, null, 'club ' + c.id + ' : ' + c.erreur);
    assert.equal(c.places, 23, 'club ' + c.id + ' : feuille complète');
    assert.ok(c.apres < 100, 'club ' + c.id + ' : ' + c.apres + ' joueurs');
  }
  // Clubs qui restaient bloqués à 100 joueurs : seuls les renforts de la feuille sont gardés.
  assert.ok(r.filter(c => c.apres - c.avant <= 4).length >= 3, 'renforts inutiles repartis');
  console.log('ok renfort-premiere-ligne-japon : ' + r.map(c => c.id + ' +' + (c.apres - c.avant)).join(', '));
} finally { jeu.fermer(); }
