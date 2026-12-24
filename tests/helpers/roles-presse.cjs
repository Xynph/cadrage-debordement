'use strict';
// Oracle de cohérence des conférences de presse (16/12/2026, retour testeur « buteur-pilier ») : le joueur affiché sous
// une question doit avoir le poste ou le rôle dont elle parle, et après un match il doit l'avoir joué. Les attentes sont
// lues dans le texte affiché, sans reprendre la table du moteur. Code exécuté dans la VM du jeu (S, CDRelationsV70…).

// [motif dans la question affichée, nom de la règle]
const ATTENTES = [
  [/buteurs?\b/i, 'buteur'],
  [/capitaine|quel rôle concret|avis diffère publiquement|la relève de ce leader/i, 'capitaine'],
  [/deux demis de mêlée/i, 'demi de mêlée'],
  [/concurrence à l’ouverture|votre ouvreur/i, 'ouvreur'],
  [/les deux demis|votre (future )?charnière|postes de la charnière|le neuf et le dix|installer un titulaire clair/i, 'charnière'],
  [/pilier/i, 'pilier'],
  [/(votre|de la) première ligne(?! adverse)|les deux côtés de la première ligne/i, 'première ligne'],
  [/(votre futur|profil de) troisième ligne/i, 'troisième ligne'],
  [/vos ailiers|un ailier attiré/i, 'ailier'],
  [/votre arrière/i, 'arrière'],
  [/vos centres/i, 'centre'],
  [/espoir|jeunes? (remplaçants|joueur)|vos jeunes|remplaçants jeunes|ce jeune|les jeunes savent/i, 'jeune'],
  [/un cadre|d’un cadre|cadre historique|un titulaire contesté/i, 'cadre'],
  [/quel ancien du club/i, 'ancien'],
  [/nouveau joueur|une recrue(?! chère)/i, 'recrue'],
];

// Fonction autonome évaluée dans la VM : questions affichées pour les conférences demandées, avec les faits du joueur.
// `banque` : toute la banque passe par la conférence, quatre questions à la fois (au lieu du tirage de la semaine).
function releverDansLaVM(genres, climats, banque = false) {
  const press = nativeSystems.domain('press'), out = [];
  const gardes = { invitations: S.pressInvitations, morale: S.morale, trust: S.trust, banque: CDV60RichPress };
  const club = S.clubs[S.club];
  const apres = !!S.live?.finished && S.worldMode?.resultConfirmed === true;
  let capitaine = null;
  try { capitaine = CDRelationsV70.leader(S) || null; } catch (e) {}
  if (!capitaine) capitaine = [...club.players].filter(p => !p.injury).sort((a, b) => (b.attributesV2?.leadership ?? 0) - (a.attributesV2?.leadership ?? 0) || String(a.id).localeCompare(String(b.id)))[0];
  const feuille = apres ? S.live.sheets?.[S.live.userSide] : null;
  const joue = feuille ? [...new Set([...(feuille.used || []), ...(feuille.on || [])].filter(Boolean).map(String))] : null;
  const alignes = (joue || (S.lineup || []).filter(Boolean)).map(String);
  const meilleur = chooseScorer(club, alignes.filter(id => club.players.some(p => String(p.id) === id)))?.id;
  const buteurs = [S.playerRoles?.buteur, S.playerRoles?.secours, meilleur].filter(Boolean).map(String);
  // Une conférence déjà tenue cette semaine est écartée le temps du relevé (les rendez-vous réglés l’ont souvent consommée).
  const conf = S.pressConference?.history, vues = S.pressRelations?.used;
  if (conf) S.pressConference.history = conf.filter(h => !(h.season === S.season && h.week === S.round));
  if (vues) S.pressRelations.used = vues.filter(u => !u.startsWith(S.season + ':' + S.round + ':'));
  try {
    for (const climat of climats) {
      S.morale = climat === 'tendu' ? 40 : gardes.morale;
      S.trust = climat === 'tendu' ? 30 : gardes.trust;
      for (const kind of genres) for (let debut = 0; debut < (banque ? CDPressQuestionBank.questions.length : 1); debut += 4) {
        if (banque) {
          const journaliste = CDPressQuestionBank.journalistsFor(CDPressQuestionBank.regionFor(S))[0];
          const lot = CDPressQuestionBank.questions.slice(debut, debut + 4).map(q => ({ ...q, question: q.variants[0], journalist: journaliste }));
          CDV60RichPress = { ...gardes.banque, prepare: () => lot };
        }
        const context = { season: S.season, week: S.round, club: S.club, ...(apres ? { slot: 'apres' } : {}) };
        const id = 'press-v1:' + context.season + ':' + context.week + ':' + context.club + (apres ? ':apres' : '');
        S.pressInvitations = { version: 1, entries: [{ id, context, kind, status: 'pending' }] };
        for (const q of press.project().conference.questions) {
          const p = q.player && club.players.find(x => String(x.id) === String(q.player.id));
          out.push({
            kind, climat, apres, id: q.id, theme: q.theme, question: q.question, news: q.player?.news ?? null,
            joueur: p ? {
              id: String(p.id), nom: p.name, pos: p.pos, age: p.age, capitaine: String(p.id) === String(capitaine?.id),
              buteur: buteurs.includes(String(p.id)), aJoue: joue ? joue.includes(String(p.id)) : null,
              blesse: p.injury > 0, recrue: p.joinedSeason === S.season && !p.academy,
            } : null,
          });
        }
      }
    }
  } finally {
    if (banque) CDV60RichPress = gardes.banque;
    if (conf) S.pressConference.history = conf;
    if (vues) S.pressRelations.used = vues;
    for (const [cle, v] of [["pressInvitations", gardes.invitations], ["morale", gardes.morale], ["trust", gardes.trust]]) if (v === undefined) delete S[cle]; else S[cle] = v;
  }
  return JSON.stringify(out);
}

const PILIERS = ['Pilier gauche', 'Pilier droit'];
const CHARNIERE = ['Demi de mêlée', 'Demi d’ouverture'];
const RESPECTE = {
  'buteur': j => j.buteur,
  'capitaine': j => j.capitaine,
  'demi de mêlée': j => j.pos === 'Demi de mêlée',
  'ouvreur': j => j.pos === 'Demi d’ouverture',
  'charnière': j => CHARNIERE.includes(j.pos),
  'pilier': j => PILIERS.includes(j.pos),
  'première ligne': j => [...PILIERS, 'Talonneur'].includes(j.pos),
  'troisième ligne': j => ['Troisième ligne', 'Numéro 8'].includes(j.pos),
  'ailier': j => j.pos === 'Ailier',
  'arrière': j => j.pos === 'Arrière',
  'centre': j => j.pos === 'Centre',
  'jeune': j => j.age <= 21,
  'cadre': j => j.age >= 23,
  'ancien': j => j.age >= 30,
  'recrue': j => j.recrue,
};

// Incohérences d'une ligne relevée : un joueur nommé dans la question doit être celui de la carte ; sinon le rôle de la
// question ; après un match, le joueur affiché l'a joué (sauf recrue, rumeur ou blessé nommés).
function incoherences(ligne, effectif) {
  const j = ligne.joueur, out = [];
  if (!j) return out;
  const nomme = effectif.filter(n => ligne.question.includes(n));
  if (nomme.length) return nomme.includes(j.nom) ? out : ['nomme un autre joueur'];
  for (const [motif, regle] of ATTENTES) {
    if (motif.test(ligne.question) && !RESPECTE[regle](j)) { out.push(regle); break; }
  }
  if (ligne.apres && ['victoire', 'defaite', 'serie', 'attaque', 'defense', 'discipline', 'crise'].includes(ligne.theme) && j.aJoue === false) out.push('n’a pas joué');
  return out;
}

module.exports = { releverDansLaVM, incoherences, ATTENTES };
