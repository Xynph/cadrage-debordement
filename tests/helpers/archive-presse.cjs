'use strict';
// Archive de presse d'ancienne sauvegarde (la conférence de presse n'existe plus depuis le 29/11/2026, mais
// `pressConference`, `pressPeople` et `pressRelations` restent lus et validés) : ajoute à l'état d'une carrière
// exportée des échanges déjà archivés, avec la même forme que ceux que l'ancienne conférence écrivait. Les tests de
// lecture (journal, portraits, historique, packs d'identités) partent de cette donnée au lieu de tenir une conférence.
const bank = require('../../dist/press-question-bank.js');
const relations = require('../../dist/press-relations.js');

// state : `doc.state` d'un export (modifié sur place). ids : journalistes cités ; renvoie les lignes d'historique.
function ajouterArchive(state, { ids = ['presse-0', 'presse-1', 'presse-2'], answerId = 'r1', week = state.round, season = state.season } = {}) {
  const club = state.club;
  const history = [];
  let people = state.pressPeople;
  ids.forEach((id, i) => {
    const journalist = bank.journalists.find(j => j.id === id), q = bank.questions[(i + 1) * 17];
    const answer = q.answers.find(a => a.id === answerId);
    history.push({ id: q.id, season, week, answerId, club, questionText: q.variants[0], answerText: answer.text,
      journalist: { id: journalist.id, name: journalist.name, outlet: journalist.outlet } });
    people = relations.recordDialogue(people, journalist, { season, week, club, questionId: q.id, answerId }, 1);
  });
  state.pressConference = { version: 1, history: [...(state.pressConference?.history || []), ...history] };
  state.pressPeople = people;
  return history;
}

module.exports = { ajouterArchive };
