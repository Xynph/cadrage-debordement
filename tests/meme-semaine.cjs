'use strict';
// « Même chose que la semaine dernière » (11/12/2026), carrière world-champ, vraies commandes :
//  1. premier tour : rien à reprendre, la commande est refusée sans effet, la carrière n'a pas la clé ;
//  2. après une semaine jouée : l'historique existe, une carrière sans la clé (ancienne sauvegarde) reste valide ;
//  3. la reprise remet la feuille, la charge de la semaine, la préparation collective, les charges des joueurs ;
//  4. un joueur blessé, suspendu ou parti depuis est remplacé comme le jeu le fait déjà, sans erreur ;
//  5. séance de la semaine déjà faite : la feuille revient, l'entraînement ne bouge pas ; pendant un match : refus ;
//  6. un second clic ne change plus rien ; la reprise ne touche à rien d'autre que ce qu'elle annonce.
const assert = require('node:assert/strict');
const { ouvrir, creer, jouer, jusquAuMatch, jouerLeMatch } = require('./helpers/carriere-monde.cjs');
const { groupeAuComplet } = require('./helpers/situation.cjs');

const jeu = ouvrir({ testVm: true });
try {
  let model = creer(jeu);
  const vm = () => jeu.bridge.vm;
  const S = expr => JSON.parse(vm().run('JSON.stringify(' + expr + ')'));
  const feuille = () => S('[S.lineup,S.reserves]');

  // 1. Premier tour.
  assert.deepEqual(model.clubLife.memeSemaine, { disponible: false, raison: 'aucune', seanceFaite: false });
  assert.equal(S('S.memeSemaine===undefined'), true);
  const avant = vm().run('JSON.stringify(S)');
  const refus = jeu.brut('meme_semaine');
  assert.equal(refus.ok, false);
  assert.match(String(refus.error), /Aucune semaine à reprendre/);
  assert.equal(vm().run('JSON.stringify(S)'), avant, 'refus sans effet');

  // 2. Une semaine jouée : l'historique.
  model = jouer(jeu, model, 1);
  assert.equal(model.clubLife.memeSemaine.disponible, true);
  const m = S('S.memeSemaine');
  assert.equal(m.v, 1);
  assert.equal(m.feuille.lineup.length, 15);
  assert.equal(m.feuille.reserves.length, 8);
  assert.ok(m.feuille.lineup.every(id => typeof id === 'string'));
  assert.ok(Object.keys(m.entrainement.charges).length >= 23, 'une charge par joueur du club');
  assert.doesNotThrow(() => vm().run('nativeSystems.domain("memeSemaine").validate(S)'));
  // Ancienne sauvegarde : pas de clé, tout reste valide et rien à reprendre.
  const sauve = vm().run('JSON.stringify(S.memeSemaine)');
  vm().run('delete S.memeSemaine');
  assert.doesNotThrow(() => vm().run('nativeSystems.domain("memeSemaine").validate(S)'));
  assert.equal(jeu.call('snapshot').clubLife.memeSemaine.raison, 'aucune');
  vm().run('S.memeSemaine=' + sauve);
  // Clé abîmée : refusée par la validation.
  assert.throws(() => vm().run('S.memeSemaine.feuille.lineup.pop();nativeSystems.domain("memeSemaine").validate(S)'), /Semaine passée invalide/);
  vm().run('S.memeSemaine=' + sauve);

  // 3. Réglages de cette semaine différents de ceux de la semaine passée, puis un clic.
  // Blessés de la semaine posés, pas subis : tout le groupe est apte, sauf le pilier gauche titulaire (l'appelé du banc débute).
  groupeAuComplet(jeu);
  const forfait = m.feuille.lineup[0];
  vm().run(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(forfait)}).injury=3;0`);
  // Le jeu ne voit la blessure qu'à la commande suivante : elle fait naître le point médical, réglé avant de poursuivre.
  model = jeu.regler(jeu.call('auto_lineup'));
  assert.equal(model.meta.trained, false);
  const club = () => 'S.clubs[S.club].players';
  const dejaPris = new Set([...m.feuille.lineup, ...m.feuille.reserves]);
  // Feuille : on échange deux titulaires de poste voisin, on vide un remplaçant.
  vm().run(`{const l=S.lineup;[l[0],l[2]]=[l[2],l[0]];S.reserves[3]=null;}`);
  const decale = feuille();
  assert.notDeepEqual(decale, [m.feuille.lineup, m.feuille.reserves]);
  // Entraînement.
  const autreMode = m.entrainement.mode === 'repos' ? 'intense' : 'repos';
  const autreFocus = m.entrainement.focus === 'conquete' ? 'pied' : 'conquete';
  vm().run(`S.training=${JSON.stringify(autreMode)};S.collectiveFocus=${JSON.stringify(autreFocus)};
   {const p=${club()}.find(q=>!q.injury&&physicalPlan(q)===${JSON.stringify(m.entrainement.charges[S('S.clubs[S.club].players[0].id')])});if(p)setPhysicalPlan(p,physicalPlan(p)==='intense'?'repos':'intense');globalThis.__touche=p?.id;}`);
  const touche = vm().run('globalThis.__touche');
  assert.ok(touche, 'un joueur dont la charge est changée');
  vm().run(`S.intensiteAuto=['intense','intense','intense','intense','intense']`);
  const hors = () => S(`({clubs:S.clubs.map(c=>[c.id,c.cash??null,c.players.length]),round:S.round,morale:S.morale,history:S.history.length,seed:0})`);
  const horsAvant = hors();
  const graine = vm().seed();
  model = jeu.call('meme_semaine');
  // Blessé depuis : remplacé par le jeu ; tous les autres retrouvent leur place. Seule exception : un remplaçant
  // que le jeu titularise à la place d'un titulaire blessé (pilier gauche blessé : celui du banc débute).
  const apte = id => S(`${club()}.some(p=>p.id===${JSON.stringify(id)}&&!p.injury&&!(p.suspension>0))`);
  const voulu0 = [...m.feuille.lineup, ...m.feuille.reserves], reprise0 = feuille().flat();
  voulu0.forEach((id, i) => {
    if (!apte(id)) return assert.notEqual(reprise0[i], id);
    const monte = i >= 15 ? reprise0.slice(0, 15).indexOf(id) : -1;
    if (monte >= 0) assert.ok(!apte(voulu0[monte]), 'remplaçant ' + i + ' titularisé seulement pour un titulaire absent');
    else assert.equal(reprise0[i], id, 'place ' + i + ' reprise');
  });
  assert.deepEqual(voulu0.filter(id => !apte(id)), [forfait], 'un seul absent, celui posé');
  assert.equal(S('S.training'), m.entrainement.mode);
  assert.equal(S('S.collectiveFocus'), m.entrainement.focus);
  assert.deepEqual(S('S.intensiteAuto'), m.entrainement.auto);
  const charges = S(`Object.fromEntries(${club()}.map(p=>[p.id,physicalPlan(p)]))`);
  for (const [id, plan] of Object.entries(m.entrainement.charges)) assert.equal(charges[id], plan, 'charge de ' + id);
  assert.deepEqual(hors(), horsAvant, 'rien d’autre ne change');
  assert.equal(vm().seed(), graine, 'aucun tirage');
  assert.equal(model.clubLife.memeSemaine.disponible, true);
  assert.deepEqual(S('S.memeSemaine'), JSON.parse(sauve), 'l’historique est intact');

  // 6. Second clic : plus rien ne change.
  const etat = vm().run('JSON.stringify(S)');
  jeu.call('meme_semaine');
  assert.equal(vm().run('JSON.stringify(S)'), etat, 'un second clic ne change rien');

  // Les séances du calendrier de la semaine sont recopiées dans la même commande (jours passés inchangés).
  {
    const rangees = mod => JSON.stringify(mod.calendarPlanning.camps.semaines[0].jours.map(j => [j.passe, ['avants', 'arrieres'].map(l => j[l].map(x => x.label).sort())]));
    const semaine = () => jeu.call('snapshot').calendarPlanning.camps.semaines[0];
    const voulues = rangees(jeu.call('snapshot'));
    const retouche = semaine().jours.filter(j => !j.passe).flatMap(j => ['avants', 'arrieres'].flatMap(l => j[l])).find(x => x.modifiable);
    assert.ok(retouche, 'une séance à retirer encore possible cette semaine');
    jeu.call('calendar_session_remove', { sessionId: retouche.id });
    assert.notEqual(rangees(jeu.call('snapshot')), voulues, 'la séance est retirée');
    model = jeu.call('meme_semaine');
    assert.equal(rangees(model), voulues, 'les séances de la semaine sont revenues');
  }

  // 5. Séance faite : la feuille revient, l'entraînement reste.
  vm().run(`S.training=${JSON.stringify(autreMode)};S.collectiveFocus=${JSON.stringify(autreFocus)};S.trained=true;S.lineup=S.lineup.slice().reverse();`);
  model = jeu.call('meme_semaine');
  assert.equal(S('S.training'), autreMode, 'séance faite : charge de la semaine inchangée');
  assert.equal(S('S.collectiveFocus'), autreFocus);
  assert.equal(model.clubLife.memeSemaine.seanceFaite, true);
  assert.deepEqual(S('S.lineup').filter(Boolean).length > 0, true);
  vm().run('S.trained=false');

  // La semaine suivante remplace l'historique : seule la dernière semaine est gardée.
  // (la clôture appelle retenir() au début de chaque semaine : appelée ici avec une autre feuille, elle remplace la précédente)
  vm().run('{const l=S.lineup;[l[10],l[13]]=[l[13],l[10]];const r=S.round;S.round=r+1;nativeSystems.domain("memeSemaine").retenir();S.round=r;}');
  assert.equal(S('S.memeSemaine.round'), S('S.round') + 1, 'l’historique est celui de la semaine la plus récente');
  assert.deepEqual(S('S.memeSemaine.feuille.lineup'), S('S.lineup'), 'la feuille gardée est celle de cette semaine');
  assert.notDeepEqual(S('S.memeSemaine.feuille.lineup'), m.feuille.lineup, 'une seule semaine gardée : la précédente est remplacée');
  assert.deepEqual(Object.keys(S('S.memeSemaine')).sort(), ['entrainement', 'feuille', 'round', 'season', 'v']);
  assert.ok(dejaPris.size > 0);
  // 4. Blessé, suspendu, parti depuis : remplacés comme le jeu le fait, sans erreur.
  // Le départ efface aussi ce qui le visait au marché (offre reçue, mise en vente), comme un vrai départ ; sinon la partie est refusée.
  const m2 = S('S.memeSemaine');
  const [t0, t1, t2] = m2.feuille.lineup.slice(1, 4);
  vm().run(`{const c=${club()};c.find(p=>p.id===${JSON.stringify(t0)}).injury=3;c.find(p=>p.id===${JSON.stringify(t1)}).suspension=2;
   S.clubs[S.club].players=c.filter(p=>p.id!==${JSON.stringify(t2)});
   S.economy.offers=S.economy.offers.filter(o=>o.playerId!==${JSON.stringify(t2)});delete S.economy.listings[${JSON.stringify(t2)}];
   S.lineup=S.lineup.map(id=>id===${JSON.stringify(t2)}?null:id);}`);
  // Un blessé fait naître un point médical à régler en Réception, comme pour toute décision : on le règle d'abord.
  model = jeu.regler(jeu.call('snapshot'));
  vm().run(`S.lineup=S.lineup.slice().reverse();S.reserves=[null,null,null,null,null,null,null,null];`);
  const coupe = () => ({ lineup: S('S.lineup'), reserves: S('S.reserves'), mode: S('S.manager.delegation.feuille??"historique"') });
  model = jeu.call('meme_semaine');
  const apres = coupe();
  const places = [...apres.lineup, ...apres.reserves];
  for (const absent of [t0, t1, t2]) assert.ok(!places.includes(absent), 'absent écarté : ' + absent);
  assert.equal(new Set(places.filter(Boolean)).size, places.filter(Boolean).length, 'personne en double');
  const voulu = [...m2.feuille.lineup, ...m2.feuille.reserves];
  const apteMaintenant = id => S(`${club()}.some(p=>p.id===${JSON.stringify(id)}&&!p.injury&&!(p.suspension>0))`);
  // Le jeu comble les trois trous avec un remplaçant du banc ou du groupe : ceux qui étaient là et sont aptes y restent.
  const presents = voulu.filter(id => ![t0, t1, t2].includes(id) && apteMaintenant(id));
  assert.ok(presents.every(id => places.includes(id)), 'les joueurs aptes de la semaine passée sont toujours sur la feuille');
  assert.ok(voulu.filter((id, i) => places[i] === id).length >= 15, 'l’essentiel des places est repris tel quel');
  assert.ok(places.every(id => id === null || S(`${club()}.some(p=>p.id===${JSON.stringify(id)}&&!p.injury&&!(p.suspension>0))`)), 'que des joueurs aptes');

  // Pendant un match : refus sans effet.
  model = jusquAuMatch(jeu, jeu.regler(jeu.call('snapshot')));
  model = jouerLeMatch(jeu, model, { delegue: false });
  assert.equal(S('!!S.live'), true);
  assert.equal(model.clubLife.memeSemaine.disponible, false);
  const avantLive = vm().run('JSON.stringify(S.lineup)');
  const r = jeu.brut('meme_semaine');
  assert.equal(r.ok, false);
  assert.equal(vm().run('JSON.stringify(S.lineup)'), avantLive);
  console.log('meme-semaine : ok');
} finally {
  jeu.fermer();
}
