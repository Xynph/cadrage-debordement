'use strict';
// Mise en situation commune des suites du joker médical : club de première division, carrière à la semaine.
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./carriere-monde.cjs');

function monter({ jokerMedical = true } = {}) {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, reglesOfficielles: true, jokerMedical });
  const t0 = Date.now();
  const run = src => jeu.bridge.vm.run(src);
  const lire = src => JSON.parse(run('JSON.stringify(' + src + ')'));
  // Club 0 : première division française.
  let modele = creer(jeu, 0);
  // Une décision ordinaire sur un joueur : le moteur relève les absences, les échéances et les blessés retenus.
  const commande = () => (modele = jeu.regler(jeu.call('set_player_load', { playerId: lire('S.clubs[S.club].players.find(p=>!(p.injury>0)).id'), mode: 'normal' })));
  const poser = src => { run(src); return commande(); };
  const vue = () => modele.clubLife.jokerMedical;
  const absent = id => vue().absents.find(x => x.playerId === id);
  const joueur = id => lire(`S.clubs[S.club].players.find(p=>p.id===${JSON.stringify(id)})||null`);
  const etape = nom => process.env.CD_ETAPES && console.error(((Date.now() - t0) / 1000).toFixed(1), nom);
  const refus = (nom, payload, motif) => { const r = jeu.brut(nom, payload); assert.equal(r.ok, false, nom + ' devait être refusée'); assert.match(r.error, motif); };
  const essayer = (playerId, blesseId, salary) => {
    const r = jeu.brut('joker_signer', { playerId, blesseId, salary });
    if (!r.ok) return { erreur: r.error };
    modele = r.model;
    return { arrive: lire(`S.clubs[S.club].players.some(p=>p.id===${JSON.stringify(playerId)})`) };
  };
  const signer = (candidat, blesseId, salaire = candidat.salaire) => {
    const r = essayer(candidat.playerId, blesseId, salaire);
    assert.equal(r.erreur, undefined);
    return r.arrive;
  };

  let choisis = [], reserve = null;
  if (jokerMedical) {
    // Marge sous le plafond : la mise en situation ne dépend pas de la masse de départ du club.
    // Statuts de formation posés d'avance pour choisir les blessés.
    poser('CDJiff.initialize(S);for(const p of S.clubs[S.club].players)p.salary=Math.round(p.salary*0.7)');
    const sains = lire('S.clubs[S.club].players.filter(p=>!(p.injury>0)).map(p=>({id:p.id,pos:p.pos,forme:CDJiff.isJiff(S,p)}))');
    const arrieres = sains.filter(p => /Centre|Ailier|Arrière|ouverture|mêlée/u.test(p.pos));
    const piliers = sains.filter(p => /Pilier|Talonneur/u.test(p.pos));
    // Pilier non formé en France quand il y en a un : son joker peut prendre sa place.
    choisis = [...arrieres.slice(0, 3), piliers.find(p => !p.forme) || piliers[0]];
    reserve = arrieres[arrieres.length - 1];
  }
  const blesserLongtemps = () => poser(`for(const p of S.clubs[S.club].players)if(${JSON.stringify(choisis.map(p => p.id))}.includes(p.id))p.injury=30`);

  // Un club qui refuse, puis un club qui laisse partir son joueur, pour le blessé donné.
  const sousContrat = blesse => {
    const effectif = lire(`S.clubs.filter(c=>c.id!==S.club).flatMap(c=>c.players.filter(p=>p.pos===${JSON.stringify(blesse.pos)}&&!(p.injury>0)&&p.contractEnd>=S.season).map(p=>({playerId:p.id,club:c.id,refuse:nativeSystems.domain('jokerMedical')._tests.clubRefuse(S,p,c)})))`);
    const garde = effectif.filter(x => x.refuse).slice(0, 12).find(x => essayer(x.playerId, blesse.id, 12000).arrive === false);
    assert.ok(garde, 'un club a refusé');
    const preteur = effectif.filter(x => !x.refuse).slice(0, 12).find(x => essayer(x.playerId, blesse.id, 12000).arrive === true);
    assert.ok(preteur, 'un club a laissé partir un joueur');
    return { garde, preteur };
  };

  return { jeu, run, lire, vue, absent, commande, poser, joueur, signer, refus, etape, choisis, reserve, blesserLongtemps, sousContrat, modele: () => modele };
}

module.exports = { monter };
