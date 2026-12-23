'use strict';
// Deux blocages qui figeaient une carrière Monde (23/12/2026). Chacun est rejoué par les vraies commandes du jeu.
//  1. Club géré sous plafond salarial, poste de la feuille découvert : la promotion d'urgence libère un pro pour faire
//     de la place, l'effectif garde sa taille, et le moteur prenait cela pour un échec (« aucun renfort qualifié
//     disponible pour compléter les 23 ») : la semaine était refusée, sans fin.
//  2. Retrait de points JIFF de 12 (barème officiel) : le club ouvre la saison à -12, le contrôle de sauvegarde
//     s'arrêtait à -10 et « Nouvelle saison » était refusée, sans fin.
const assert = require('node:assert/strict');
const test = require('node:test');
const { ouvrir, creer, jouer } = require('./helpers/carriere-monde.cjs');
const { preparerFin } = require('./helpers/fin-de-saison-monde.cjs');

test('Club géré au plafond salarial : la promotion d\'urgence qui libère un pro complète la feuille, la semaine se joue', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, reglesOfficielles: true });
  try {
    let modele = creer(jeu, 102);
    const lire = src => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + src + ')'));
    // Un club géré sous plafond salarial qui joue cette semaine contre un autre club géré (les premières semaines n'ont
    // que des championnats sans plafond) : effectif ramené sous sa cible par des libérations ordinaires, tous ses
    // talonneurs blessés (poste que personne ne dépanne), masse salariale posée exactement au plafond.
    const poser = () => lire(`(()=>{
      const f=CDWorldCareer.fixtures(S).find(f=>f.homeId!==S.club&&f.awayId!==S.club&&Number.isFinite(aiRosterLeagueCap(S.clubs[f.homeId])));
      if(!f)return null;
      const c=S.clubs[f.homeId],centre=aiRosterAcademy(c),cible=Math.max(40,aiRosterTarget(c));
      const surplus=c.players.filter(p=>!naturalSlot(p,1)).sort((a,b)=>a.rating-b.rating||a.id.localeCompare(b.id));
      while(c.players.length>cible-2){const p=surplus.shift();c.players=c.players.filter(q=>q!==p);aiRosterReleaseForRoom(c,p);}
      for(const p of c.players)if(naturalSlot(p,1))p.injury=12;
      const jeune=centre.players.filter(p=>p.age>=18&&naturalSlot(p,1)).length;
      const riche=c.players.filter(p=>!naturalSlot(p,1)).sort((a,b)=>b.salary-a.salary)[0];
      riche.salary+=aiRosterLeagueCap(c)-aiRosterPayroll(c);
      S.aiRoster.events=S.aiRoster.events.filter(e=>e.clubId!==c.id);
      return {club:c.id,jeune,effectif:c.players.length,ids:c.players.map(p=>p.id),masse:aiRosterPayroll(c),plafond:aiRosterLeagueCap(c),
        cible,places:professionalPlaces(c),trou:buildSheet(c).lineup[1]===null};
    })()`);
    let pose = poser();
    for (let semaine = 0; !pose && semaine < 8; semaine++) { modele = jouer(jeu, modele, 1); pose = poser(); }
    assert.ok(pose, 'un club géré sous plafond salarial joue cette semaine');
    assert.ok(pose.jeune > 0, 'un talonneur de 18 ans ou plus au centre');
    assert.equal(pose.trou, true, 'feuille sans talonneur');
    assert.equal(pose.masse, pose.plafond, 'masse salariale au plafond');
    assert.ok(pose.effectif < pose.cible && pose.places > 0, 'une place de professionnel libre');

    modele = jouer(jeu, modele, 1);

    const apres = lire(`(c=>({ids:c.players.map(p=>p.id),masse:aiRosterPayroll(c),plafond:aiRosterLeagueCap(c),
      evenements:S.aiRoster.events.filter(e=>e.clubId===c.id).map(e=>e.kind),joue:S.history.some(r=>r.season===S.season&&r.pair.includes(c.id))}))(S.clubs[${pose.club}])`);
    assert.equal(apres.joue, true, 'la rencontre du club géré est jouée');
    assert.ok(apres.evenements.includes('release') && apres.evenements.includes('promote'), 'un pro libéré, un espoir promu : ' + apres.evenements);
    assert.ok(apres.ids.some(id => !pose.ids.includes(id)), 'un joueur de plus sur la feuille');
    assert.ok(apres.masse <= apres.plafond, 'plafond salarial respecté');
    // La carrière reste enregistrable : export et reprise.
    const reprise = jeu.call('import', { text: jeu.call('export').meta.exportText });
    assert.equal(reprise.meta.week, modele.meta.week);
  } finally { jeu.fermer(); }
});

test('Retrait JIFF de 12 points : « Nouvelle saison » est acceptée, le club ouvre à -12', () => {
  const jeu = ouvrir({ testVm: true, hebdomadaire: true, reglesOfficielles: true });
  try {
    creer(jeu, 102); // club anglais, comme la carrière où le blocage a été constaté
    const lire = src => JSON.parse(jeu.bridge.vm.run('JSON.stringify(' + src + ')'));
    jeu.regler(jeu.call('finish_round')); // première clôture : le suivi JIFF s'ouvre
    preparerFin(jeu);
    // Un club de l'élite française finit à 10 JIFF de moyenne pour 16 exigés : retrait de 12 (jiff.cjs, officialDeduction).
    const cible = lire('S.worldMode.leagues.elite.members[3]');
    jeu.bridge.vm.run(`S.jiff.counts[${cible}]=[26,260]`);
    const suite = jeu.brut('next_season', { confirmed: true });
    assert.equal(suite.ok, true, 'Nouvelle saison : ' + suite.error);
    assert.deepEqual(lire(`[S.season,S.jiff.deductions[${cible}],S.clubs[${cible}].points]`), [2, 12, -12]);
    // Enregistrable, et relue telle quelle.
    jeu.call('import', { text: jeu.call('export').meta.exportText });
    assert.equal(lire(`S.clubs[${cible}].points`), -12);
    // Le contrôle garde sa borne : -13 n'existe dans aucun barème.
    jeu.bridge.vm.run(`S.clubs[${cible}].points=-13`);
    assert.throws(() => jeu.bridge.vm.run('validateCareer(S)'), /incohérentes|points/u);
    jeu.bridge.vm.run(`S.clubs[${cible}].points=-12`);
    // Carrière d'avant le barème officiel : retrait de 10 au plus, borne inchangée.
    jeu.bridge.vm.run('delete S.reglesOfficielles');
    assert.throws(() => jeu.bridge.vm.run('validateCareer(S)'));
  } finally { jeu.fermer(); }
});
