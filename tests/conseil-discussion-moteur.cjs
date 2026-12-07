'use strict';
// Le point avec la direction en discussion (07/12/2026) : côté moteur.
// 1. Les cinq dirigeants sont projetés (board.people) : noms et tempéraments stables, calculés à la lecture, sans rien écrire.
// 2. Garde assouplie : une fois le rendez-vous décidé (première décision), les autres décisions de la discussion
//    (jalons, projet) passent encore tant qu'il est ouvert, dans son contexte ; après « Continuer », il est clos.
//    Règle seulement plus permissive : une ligne de journal acceptée avant se rejoue à l'identique.
const assert = require('node:assert/strict');
const { test } = require('node:test');
const { ouvrir } = require('./helpers/carriere-monde.cjs');

const hashS = jeu => jeu.bridge.vm.run(`(()=>{const t=JSON.stringify(S);let h=2166136261;for(let i=0;i<t.length;i++){h^=t.charCodeAt(i);h=Math.imul(h,16777619)>>>0}return h+':'+t.length})()`);

// Rendez-vous d'ouverture réglés jusqu'à celui de la direction (conférence d'arrivée : premières réponses).
function jusquALaDirection(jeu, m) {
  for (let n = 0; n < 10 && m.clubLife.clubMeetings.scene?.kind !== 'board'; n++) {
    const sc = m.clubLife.clubMeetings.scene;
    assert.ok(sc, 'rendez-vous d\'ouverture attendu');
    if (sc.kind === 'press') {
      const press = m.clubLife.press;
      m = jeu.call('press_conference', { context: press.context, answers: press.conference.questions.map(q => ({ questionId: q.id, answerId: q.answers[0].id })),
        ...(typeof press.conference.invitationId === 'string' ? { invitationId: press.conference.invitationId } : {}) });
    } else if (!sc.completed && sc.ackAllowed) m = jeu.call('club_meeting_ack', { meetingId: sc.id });
    m = jeu.call('club_meeting_continue', { meetingId: sc.id });
  }
  assert.equal(m.clubLife.clubMeetings.scene?.kind, 'board', 'rendez-vous de la direction');
  return m;
}

test('Monde : cinq dirigeants projetés et discussion complète sur le rendez-vous décidé', () => {
  const jeu = ouvrir({ testVm: true, leanModel: true, mandatoryPress: false, internationalCareer: false });
  try {
    let m = jusquALaDirection(jeu, jeu.call('new_career', { mode: 'world-champ', club: 102 }));
    const sc = m.clubLife.clubMeetings.scene;

    const people = m.clubLife.clubStrategy.board.people;
    assert.deepEqual(people.map(p => p.key), ['tres', 'com', 'pres', 'ds', 'form'], 'cinq sièges dans l\'ordre de la table');
    for (const p of people) {
      assert.ok(typeof p.name === 'string' && p.name.trim().split(' ').length >= 2, 'nom complet inventé : ' + p.key);
      assert.ok(['prudent', 'ambitieux', 'jovial', 'bourru'].includes(p.temper), 'tempérament : ' + p.key);
      assert.ok(Number.isInteger(p.age) && p.age >= 48 && p.age <= 72, 'âge : ' + p.key);
    }
    assert.equal(new Set(people.map(p => p.name)).size, 5, 'cinq noms différents');
    // Trésorier, commercial et formation ne reprennent aucun nom de famille de la table (sur tous les clubs) ; le
    // président et le directeur sportif gardent ceux, enregistrés, de la direction.
    const doubles = jeu.bridge.vm.run(`(()=>{const out=[];for(const c of S.clubs){const f=nativeClubDirections.boardPeople(c.id).map(p=>p.name.trim().split(/\\s+/).pop().toLowerCase());if([0,1,4].some(i=>f.indexOf(f[i])!==f.lastIndexOf(f[i])))out.push(c.id+':'+f.join(','));}return out})()`);
    assert.deepEqual([...doubles], [], 'noms de famille répétés');
    const avant = hashS(jeu);
    assert.deepEqual(jeu.call('snapshot').clubLife.clubStrategy.board.people, people, 'mêmes dirigeants à chaque lecture');
    assert.equal(hashS(jeu), avant, 'la projection des dirigeants n\'écrit rien dans la carrière');

    const ctx = m.clubLife.clubStrategy.context;
    const weeks = m.clubLife.clubStrategy.finance.weeksPerSeason;
    m = jeu.call('club_board_priority', { context: ctx, key: 'finances' });
    assert.equal(m.clubLife.clubMeetings.scene.completed, true, 'la priorité décide le rendez-vous');
    m = jeu.call('club_board_objective', { context: ctx, type: 'cash', target: 320000, deadline: Math.min(weeks, ctx.week + 23) });
    m = jeu.call('club_board_objective', { context: ctx, type: 'wins', target: 12, deadline: weeks });
    const cash = m.finance.cash;
    m = jeu.call('club_board_project', { context: ctx, kind: 'video', confirmed: true });
    assert.equal(m.finance.cash, cash - 12000, 'le projet est payé');
    const types = m.clubLife.clubStrategy.board.objectives.map(o => o.type);
    assert.ok(types.includes('cash') && types.includes('wins'), 'les jalons de la discussion sont enregistrés');
    assert.equal(m.clubLife.clubMeetings.scene.id, sc.id, 'toujours le même rendez-vous');

    const perime = jeu.brut('club_board_objective', { context: { ...ctx, week: ctx.week + 1 }, type: 'points', target: 30, deadline: weeks });
    assert.equal(perime.ok, false, 'contexte périmé refusé');
    const encoreProjet = jeu.brut('club_board_project', { context: ctx, kind: 'video', confirmed: true });
    assert.equal(encoreProjet.ok, false, 'un projet déjà engagé reste refusé');

    m = jeu.call('club_meeting_continue', { meetingId: sc.id });
    assert.notEqual(m.clubLife.clubMeetings.scene?.id, sc.id, '« Continuer » clôt le rendez-vous');
    assert.equal(jeu.brut('club_meeting_continue', { meetingId: sc.id }).ok, false, 'un rendez-vous clos ne se rouvre pas');
  } finally {
    jeu.fermer();
  }
});
