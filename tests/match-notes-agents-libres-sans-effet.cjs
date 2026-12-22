'use strict';

const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true, rapide: true });
try {
  creer(jeu, 5);
  const { vm } = jeu.bridge;
  const scenario = JSON.parse(vm.run(`JSON.stringify((() => {
    const origine = club();
    const p = origine.players.find(p => p.age >= 22 && p.age <= 33 && p.age < p.dev.retireAge - 1);
    if (!p) throw Error('Aucun joueur admissible au scénario');
    const slot = POS.indexOf(p.pos);
    const recruteur = S.clubs.find(c => c.id !== S.club && c.players.some(q => q.pos === p.pos));
    const id = p.id;
    p.salary = 4100;
    S.matchNotes = {
      version: 1, saison: S.season,
      joueurs: { [id]: { s: [16, 1168, 1280, 3, 32, 90, 2], f: [73] } },
      detail: {}, passees: {}, confiance: {}, semaine: null, recompenses: [], dernier: null,
    };
    origine.players = origine.players.filter(q => q !== p);
    p.formerClub = origine.name;
    p.contractEnd = null;
    p.injury = 0;
    S.economy.freeAgents = [p];
    S.market = [p];

    const avancer = () => { S.season++; CDMatchNotes.rollover(S); };
    const demande = () => askingWage(p, 'recruit');
    const demandeSansArchive = () => {
      // Même joueur, même saison et même marché. Seul le bilan conservé diffère.
      const archive = S.matchNotes.passees[id];
      delete S.matchNotes.passees[id];
      try { return demande(); }
      finally { if (archive) S.matchNotes.passees[id] = archive; }
    };
    avancer();
    const apresBascule = demande();
    const basculeSansArchive = demandeSansArchive();
    avancer();
    S.matchNotes = JSON.parse(JSON.stringify(S.matchNotes));
    CDMatchNotes.validate(S);
    const apresSaisonSansJouer = demande();
    const saisonSansArchive = demandeSansArchive();
    const fiche = CDMatchNotes.project().joueurs[id]?.saisons.at(-1) ?? null;
    const forme = CDMatchNotes.formeJoueur(id)?.forme;
    const moyenneConsultable = CDMatchNotes.moyenne(id);
    const archive = S.matchNotes.passees[id];
    const interet = CDMatchNotes.effets.interet(id), valeur = CDMatchNotes.effets.valeur(id);

    // L'ancienne bascule effaçait l'archive du joueur libre. On vérifie le choix
    // de référence dans le vrai recrutement d'un joker avec deux candidats proches.
    delete S.matchNotes.passees[id];
    const estime = joueur => nativeClubDirections.estimate(recruteur, joueur, null);
    const estimationSansArchive = estime(p);
    let autre = null;
    for (let n = 0; n < 128 && !autre; n++) {
      const q = { ...p, id: 'candidat-joker-' + n, name: 'Candidat joker' };
      const ecart = estime(q) - estimationSansArchive;
      if (ecart > 0 && ecart < 1.6) autre = q;
    }
    if (!autre) throw Error('Aucun candidat de référence suffisamment proche');
    const blesse = recruteur.players.find(q => q.pos === p.pos);
    blesse.injury = 9;
    recruteur.players = [blesse];
    recruteur.cash = 10000000;
    S.worldMode.week = S.round = 7;
    if (!calendrierJokersOuverts() || !slotEligible(p, slot) || !slotEligible(autre, slot)) {
      throw Error('Les deux jokers doivent être admissibles');
    }
    S.economy.freeAgents.push(autre);
    nativeClubDirections._internal.medicalJokers();
    const jokerSansArchive = recruteur.players.find(q => q !== blesse)?.id ?? null;
    recruteur.players = [blesse];
    delete S.clubDirections.clubs[recruteur.id].marks.joker;
    for (const q of [p, autre]) q.contractEnd = null;
    S.economy.freeAgents = [p, autre];
    S.matchNotes.passees[id] = archive;
    nativeClubDirections._internal.medicalJokers();
    const joker = recruteur.players.find(q => q !== blesse)?.id ?? null;

    recruteur.players = recruteur.players.filter(q => q !== p);
    S.economy.freeAgents = S.economy.freeAgents.filter(q => q !== p);
    p.contractEnd = S.season + 1;
    origine.players.push(p);
    const effetApresSignature = CDMatchNotes.effets.salaire(id);
    S.matchNotes.joueurs[id].s = [16, 1136, 1280, 3, 32, 90, 2];
    avancer();
    const effetApresNouveauBilan = CDMatchNotes.effets.salaire(id);

    return { autre: autre.id, jokerSansArchive, joker, basculeSansArchive, saisonSansArchive, apresBascule, apresSaisonSansJouer,
      interet, valeur, moyenneConsultable, forme, fiche, club: origine.name, clubId: origine.id, effetApresSignature, effetApresNouveauBilan };
  })())`));

  assert.equal(scenario.jokerSansArchive, scenario.autre, 'le candidat légèrement meilleur est engagé sans archive');
  assert.deepEqual({
    bascule: scenario.apresBascule, saisonSansJouer: scenario.apresSaisonSansJouer,
    joker: scenario.joker, interet: scenario.interet, valeur: scenario.valeur,
  }, {
    bascule: scenario.basculeSansArchive, saisonSansJouer: scenario.saisonSansArchive,
    joker: scenario.jokerSansArchive, interet: 0, valeur: 1,
  }, 'le bilan conservé est sans effet sur la demande, le classement des jokers et la valeur');
  assert.equal(scenario.moyenneConsultable, 7.3);
  assert.deepEqual(scenario.forme, [7.3], 'la forme reste consultable au Recrutement');
  assert.deepEqual(scenario.fiche, {
    saison: 1, clubId: scenario.clubId, club: scenario.club, matchs: 16, moyenne: 7.3, essais: 3, hommeDuMatch: 2, plaquages: 32, metres: 90,
  }, 'la fiche de la piste peut lire le bilan conservé');
  assert.equal(scenario.effetApresSignature, 1, 'l’ancienne archive reste consultable après la signature sans modifier le salaire');
  assert.equal(scenario.effetApresNouveauBilan, 1.024, 'un nouveau bilan joué sous contrat redevient la référence habituelle');
  console.log('OK match-notes-agents-libres-sans-effet — 16 matchs conservés, demande, valeur et joker inchangés');
} finally {
  jeu.fermer();
}
