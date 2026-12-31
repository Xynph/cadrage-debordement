'use strict';
// Gabi, adjoint de confiance (lot 3, demande de Léo, 15 novembre 2026) : choix de la réplique spontanée.
//
// Une réplique spontanée (bulle ouverte d'office, première visite d'un écran) commence toujours par une
// information utile tirée de l'état du jeu, avec un bouton d'action quand l'écran où agir existe :
// courrier important, feuille de match, condition ou blessure des titulaires, contrat urgent, prochain
// match. L'ambiance (« la cafetière peut attendre ») n'est qu'un complément, une fois sur quatre au plus.
//
// Fonction pure et déterministe sur le modèle projeté (ce que voit le manager) : mêmes données, même
// réplique, aucun tirage aléatoire. Le moteur l'attache à chaque instantané (`model.gabi`) ; l'interface
// Godot (coach_canvas.gd) ne fait que l'afficher.
const SEUIL_CONDITION = 70;
const JOURS_ALERTE = 3;
const AMBIANCE_UNE_SUR = 4;

const num = (v, d = 0) => (typeof v === 'number' && Number.isFinite(v) ? v : d);
const liste = v => (Array.isArray(v) ? v : []);
const obj = v => (v && typeof v === 'object' && !Array.isArray(v) ? v : {});

function fnv(texte) {
  let h = 0x811c9dc5;
  for (let i = 0; i < texte.length; i++) { h ^= texte.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
  return h;
}

function jourUnix(date) {
  if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}/.test(date)) return null;
  const t = Date.parse(date.slice(0, 10) + 'T12:00:00Z');
  return Number.isFinite(t) ? t : null;
}

// Jours entre aujourd'hui (calendrier du jeu) et la rencontre ; null si inconnu.
function joursAvant(model, fixture) {
  const a = jourUnix(model.meta?.calendarToday ?? model.calendarPlanning?.today), b = jourUnix(fixture?.date);
  return a === null || b === null ? null : Math.max(0, Math.round((b - a) / 86400000));
}

function prochainMatch(model) {
  if (obj(model.next).home) return model.next;
  const own = model.club?.id, week = num(model.meta?.week);
  let best = null;
  for (const f of liste(model.calendar)) {
    if (!f || f.played || (f.home?.id !== own && f.away?.id !== own) || num(f.week) < week) continue;
    if (!best || num(f.week) < num(best.week)) best = f;
  }
  return best;
}

// Rotation sans tirage (31/12/2026, demande de Léo) : le jour du calendrier choisit la tournure et, quand rien ne presse, le
// sujet. Même partie rechargée le même jour, même texte ; le lendemain, un autre sujet.
const jourNumero = model => Math.round((jourUnix(model.meta?.calendarToday ?? model.calendarPlanning?.today) ?? num(model.meta?.week) * 604800000) / 86400000);
const tour = (rang, choix) => choix[((rang % choix.length) + choix.length) % choix.length];
const de = nom => (/^[aeiouyàâäéèêëîïôöùûü]/i.test(nom) ? 'd’' : 'de ') + nom;
const place = n => n + (n === 1 ? 'er' : 'e');

const adversaire = (model, f) => f ? (f.home?.id === model.club?.id ? f.away?.name : f.home?.name) || '' : '';
const quand = j => j === null ? '' : j === 0 ? 'aujourd’hui' : j === 1 ? 'demain' : `dans ${j} jours`;
const prenomNom = p => String(p?.name ?? '') || 'un joueur';
const liste2 = noms => noms.length <= 1 ? (noms[0] || '') : noms.slice(0, -1).join(', ') + ' et ' + noms.at(-1);

// `varie` : la tournure et le sujet calme du jour (choisir) ; sans lui, la première tournure de chaque sujet.
function candidats(model, varie = false) {
  const sorties = [];
  const fixture = prochainMatch(model), jours = fixture ? joursAvant(model, fixture) : null;
  const adv = adversaire(model, fixture);
  const squad = liste(model.squad), parId = new Map(squad.map(p => [p.id, p]));
  const proche = jours !== null && jours <= JOURS_ALERTE, jour = varie ? jourNumero(model) : 0;

  // 1. Courrier important : changement de date en attente, conférence de presse en attente.
  const courrier = liste(model.calendarMail).filter(m => m?.status === 'pending');
  if (courrier.length) {
    const m = courrier[courrier.length - 1];
    sorties.push({ cle: 'courrier:' + m.id, genre: 'courrier', priorite: 100, route: 'Réception', libelle: 'Ouvrir le courrier',
      texte: (match => tour(jour, [
        `Un courrier t’attend : la date de ${match} a changé. Dis-moi si on recale la préparation.`,
        `La date de ${match} a bougé. Regarde ton courrier, il faut décider de la semaine.`,
        `Changement au calendrier : ${match} n’est plus au même jour. Le courrier attend ta réponse.`,
        `On a déplacé ${match}. Lis le courrier, puis on refait le programme.`,
      ]))(m.opponent ? 'ton match contre ' + m.opponent : 'ton prochain match') });
  }
  const invitations = liste(model.clubLife?.press?.invitations).filter(i => i?.status === 'pending');
  if (invitations.length) {
    sorties.push({ cle: 'presse:' + invitations[0].id, genre: 'courrier', priorite: 70, route: 'Réception', libelle: 'Ouvrir le courrier',
      texte: (n => tour(jour, [
        `La presse t’attend : ${n > 1 ? n + ' invitations' : 'une invitation'} en attente dans ton courrier.`,
        `Les journalistes veulent t’entendre. ${n > 1 ? n + ' invitations sont' : 'L’invitation est'} dans ton courrier.`,
        `${n > 1 ? n + ' demandes' : 'Une demande'} de presse dans ton courrier. Réponds avant qu’ils n’écrivent sans toi.`,
        `Un micro t’attend quelque part. Regarde ${n > 1 ? 'les ' + n + ' invitations' : 'l’invitation'} dans ton courrier.`,
      ]))(invitations.length) });
  }

  // 2. Feuille de match incomplète à l'approche du match.
  if (fixture && jours !== null && jours <= 2 && obj(model.selection).valid === false) {
    sorties.push({ cle: 'feuille:' + fixture.id, genre: 'feuille', priorite: 90, route: 'Composition', libelle: 'Ouvrir la composition',
      texte: ((q, a) => tour(jour, [
        `La feuille de match n’est pas complète, et c’est ${q}${a}. On la termine ensemble ?`,
        `Il manque du monde sur ta feuille. Le match, c’est ${q}${a}.`,
        `Match ${q}${a}, et la feuille n’est pas prête. C’est le moment.`,
        `On ne peut pas aligner cette feuille ${q}${a} : il reste des places à remplir.`,
      ]))(quand(jours), adv ? ' contre ' + adv : '') });
  }

  // 3. Joueurs blessés ou fatigués sur la feuille du prochain match.
  if (fixture && proche) {
    const slots = liste(obj(model.selection).slots);
    const joueurs = slots.map(s => parId.get(s?.playerId)).filter(Boolean);
    const blesses = joueurs.filter(p => num(p.injury) > 0);
    const fatigues = joueurs.filter(p => !(num(p.injury) > 0) && num(p.condition, 100) < SEUIL_CONDITION)
      .sort((a, b) => num(a.condition, 100) - num(b.condition, 100) || String(a.id).localeCompare(String(b.id)));
    if (blesses.length) {
      sorties.push({ cle: 'blesses:' + fixture.id + ':' + blesses.map(p => p.id).sort().join(','), genre: 'blesses', priorite: 85, route: 'Composition', libelle: 'Ouvrir la composition',
        texte: ((qui, n, q) => tour(jour, [
          `${qui} ${n > 1 ? 'sont blessés et figurent' : 'est blessé et figure'} sur ta feuille ${q}. Il faut ${n > 1 ? 'les' : 'le'} remplacer.`,
          `Ta feuille compte encore ${qui}, ${n > 1 ? 'blessés' : 'blessé'}. On joue ${q} : trouve ${n > 1 ? 'des remplaçants' : 'un remplaçant'}.`,
          `${qui} ne ${n > 1 ? 'joueront' : 'jouera'} pas ${q} : ${n > 1 ? 'ils sont à l’infirmerie et toujours alignés' : 'il est à l’infirmerie et toujours aligné'}.`,
          `Match ${q}, et l’infirmerie garde ${qui}. Change la feuille.`,
        ]))(liste2(blesses.slice(0, 2).map(prenomNom)), blesses.length, quand(jours)) });
    }
    if (fatigues.length) {
      const suffixe = fatigues.length > 1 ? 's' : '';
      const bancConcerne = slots.some(s => s?.slot >= 15 && fatigues.some(p => p.id === s.playerId));
      const groupe = bancConcerne ? `joueur${suffixe} de la feuille` : `titulaire${suffixe}`;
      const detail = liste2(fatigues.slice(0, 2).map(p => `${prenomNom(p)} (${Math.round(num(p.condition))} %)`));
      sorties.push({ cle: 'condition:' + fixture.id + ':' + fatigues.map(p => p.id).sort().join(','), genre: 'condition', priorite: 80, route: 'Composition', libelle: 'Suivre le conseil',
        texte: ((n, liste_, q) => tour(jour, [
          `${n} ${groupe} sous ${SEUIL_CONDITION} % de condition ${q} : ${liste_}. À ménager.`,
          `Les jambes sont lourdes : ${liste_}. On joue ${q}, pense à faire tourner.`,
          `${n} ${groupe} à moins de ${SEUIL_CONDITION} % de condition, et c’est ${q} : ${liste_}.`,
          `Je m’inquiète pour ${liste_}. Match ${q}, et le réservoir est bas.`,
          `Regarde la condition avant de valider : ${liste_}. C’est ${q}.`,
          `Match ${q}. À ta place, je soufflerais un mot au banc : ${liste_}, c’est peu.`,
        ]))(fatigues.length, detail + (fatigues.length > 2 ? ' et ' + (fatigues.length - 2) + ' autre' + (fatigues.length > 3 ? 's' : '') : ''), quand(jours)) });
    }
  }

  // 4. Contrat urgent : les meilleurs joueurs dont le contrat s'arrête à la fin de cette saison.
  const saison = num(model.meta?.season, 1);
  const expirants = squad.filter(p => p.contractEnd !== null && p.contractEnd !== undefined && num(p.contractEnd, 99) <= saison)
    .sort((a, b) => num(b.rating) - num(a.rating) || String(a.id).localeCompare(String(b.id)));
  if (expirants.length) {
    // Deux joueurs cités, pas toujours les mêmes : les huit meilleurs passent à tour de rôle, deux par deux.
    const cites = expirants.slice(0, 8), dire = rang => {
    const depart = (((rang * 2 + Math.floor(rang / 8)) % cites.length) + cites.length) % cites.length;
    const tete = cites.length <= 2 ? cites : [cites[depart], cites[(depart + 1) % cites.length]];
    const noms = liste2(tete.map(p => `${prenomNom(p)} (${Math.round(num(p.rating))})`));
    const seul = tete.length === 1;
    const autres = expirants.length - tete.length;
    const suite = autres > 0 ? `, comme ${autres} ${autres === 1 ? 'autre contrat' : 'autres contrats'}` : '', total = expirants.length;
    return { cle: 'contrat:' + saison + ':' + tete.map(p => p.id).join(','), texte: tour(rang, [
        `${noms} : ${seul ? 'son contrat expire' : 'leurs contrats expirent'} en fin de saison${suite}. Prolonge avant ${seul ? 'qu’il n’écoute' : 'qu’ils n’écoutent'} ailleurs.`,
        `Tu as parlé contrat avec ${noms} ? ${seul ? 'Il est libre' : 'Ils sont libres'} en fin de saison.`,
        `${total} contrat${total > 1 ? 's s’arrêtent' : ' s’arrête'} en fin de saison. Je commencerais par ${noms}.`,
        `En fin de saison, ${noms} ${seul ? 'peut partir' : 'peuvent partir'} pour rien. À toi de voir qui tu gardes.`,
        `Un joueur sans nouvelles de son contrat, ça se voit à l’entraînement. Pense à ${noms}, en fin de contrat.`,
        `Les agents ${tete.length > 1 ? 'de ' : ''}${tete.length > 1 ? noms : de(noms)} vont appeler : ${seul ? 'son contrat finit' : 'leurs contrats finissent'} avec la saison.`,
        `Dossier à ouvrir : ${noms}, en fin de contrat${suite}.`,
        `Si tu veux garder ${noms}, c’est maintenant : ${seul ? 'le contrat s’arrête' : 'les contrats s’arrêtent'} en fin de saison.`,
      ]) };
    };
    sorties.push({ genre: 'contrat', priorite: 60, route: 'Effectif', libelle: 'Ouvrir l’effectif', dire });
  }

  // 5. Ce que la saison raconte : série, classement, joueur en forme, joueur attendu, dernier duel, météo du match.
  const matchs = liste(model.history).filter(r => liste(r?.pair).includes(model.club?.id) && liste(r?.score).length === 2 && (r.season === undefined || r.season === saison))
    .map(r => { const k = r.pair.indexOf(model.club.id); return { adv: r.pair[1 - k], pour: num(r.score[k]), contre: num(r.score[1 - k]) }; });
  const issue = m => Math.sign(m.pour - m.contre);
  let suite = 0; while (suite < matchs.length && issue(matchs.at(-1 - suite)) === issue(matchs.at(-1))) suite++;
  const ajouter = (cle, genre, route, libelle, choix) => sorties.push({ cle, genre, priorite: 50, route, libelle, dire: rang => ({ cle, texte: tour(rang, choix) }) });
  if (suite >= 2 && issue(matchs.at(-1)) > 0) ajouter('serie:' + saison + ':' + matchs.length, 'serie', 'Entraînement', 'Ouvrir l’entraînement', [
    `${suite} victoires de suite. Ne change pas ce qui marche, change juste qui se repose.`,
    `On reste sur ${suite} victoires. Les gars marchent sur l’eau, garde-les les pieds dans la boue.`,
    `${suite} victoires d’affilée, et l’entraînement le sent. Profites-en pour leur en demander plus.`,
    `Une série de ${suite} victoires, ça attire les regards. En face, ils se préparent mieux.`,
  ]);
  if (suite >= 2 && issue(matchs.at(-1)) < 0) ajouter('serie:' + saison + ':' + matchs.length, 'serie', 'Entraînement', 'Ouvrir l’entraînement', [
    `${suite} défaites de suite. Une semaine simple : conquête, défense, et du ballon.`,
    `On reste sur ${suite} défaites. Les gars n’ont pas besoin de cris, ils ont besoin de repères.`,
    `${suite} défaites d’affilée. Choisis une seule chose à corriger cette semaine.`,
    `Après ${suite} défaites, chacun se regarde. Fais-les jouer ensemble à l’entraînement.`,
  ]);
  const table = liste(model.league), rangDe = r => num(r?.rank, table.indexOf(r) + 1), moi = table.find(r => r?.id === model.club?.id);
  if (moi && num(moi.played) >= 3 && Number.isFinite(moi.points)) {
    const rang = rangDe(moi), voisin = table.find(r => rangDe(r) === (rang === 1 ? 2 : rang - 1));
    if (voisin?.name && Number.isFinite(voisin.points)) {
      const e = Math.abs(voisin.points - moi.points), points = e + (e > 1 ? ' points' : ' point');
      ajouter('classement:' + saison + ':' + moi.played, 'classement', 'Classements', 'Voir le classement', rang === 1 ? [
        e ? `On est premiers, ${points} devant ${voisin.name}. Tout le monde veut notre peau.` : `Premiers à égalité de points avec ${voisin.name}. Rien n’est acquis.`,
        e ? `Regarde le classement, coach : nous, puis ${voisin.name} à ${points}. Ça fait plaisir.` : `Nous devant, ${voisin.name} avec autant de points. Ça se jouera longtemps.`,
        e ? `${voisin.name} est à ${points} derrière nous. On ne regarde pas trop le rétroviseur, mais un peu.` : `${voisin.name} nous colle : même nombre de points. La première place se défend.`,
      ] : [
        e ? `On est ${place(rang)}, à ${points} ${de(voisin.name)}. La place au-dessus est à portée de travail.` : `On est ${place(rang)}, avec autant de points que ${voisin.name}. Un rien nous sépare.`,
        e ? `${place(rang)} au classement. Juste devant, ${voisin.name} a ${points} de plus que nous.` : `${place(rang)} au classement, à égalité de points avec ${voisin.name}, juste devant.`,
        e ? `J’ai regardé le classement : ${place(rang)}, et ${points} à reprendre à ${voisin.name}.` : `J’ai regardé le classement : ${place(rang)}, et ${voisin.name} n’a pas un point de plus que nous.`,
      ]);
    }
  }
  const forme = p => { const f = liste(obj(obj(obj(model.clubLife).matchNotes).joueurs)[p.id]?.forme).filter(Number.isFinite).slice(-3); return f.length >= 2 ? f.reduce((a, b) => a + b, 0) / f.length : null; };
  const enForme = squad.filter(p => !(num(p.injury) > 0) && (forme(p) ?? 0) >= 7).sort((a, b) => forme(b) - forme(a) || String(a.id).localeCompare(String(b.id))).slice(0, 3);
  if (enForme.length) {
    const p = tour(Math.floor(jour / 7), enForme), n = prenomNom(p), note = String(Math.round(forme(p) * 10) / 10).replace('.', ',');
    ajouter('forme:' + p.id + ':' + matchs.length, 'forme', 'Effectif', 'Ouvrir l’effectif', [
      `${n} tourne à ${note} de moyenne sur ses derniers matchs. Dis-le-lui.`,
      `Tu as vu ${n} ces temps-ci ? ${note} de moyenne. Je ne toucherais à rien.`,
      `Le nom qui revient au bord du terrain, c’est ${n} : ${note} de moyenne sur ses derniers matchs.`,
      `${n} est en pleine forme, ${note} de moyenne. Garde-le frais.`,
    ]);
  }
  const retour = squad.filter(p => num(p.injury) === 1).sort((a, b) => num(b.rating) - num(a.rating) || String(a.id).localeCompare(String(b.id)))[0];
  if (retour) ajouter('retour:' + retour.id, 'retour', 'Effectif', 'Ouvrir l’effectif', [
    `${prenomNom(retour)} arrive au bout de sa blessure : encore une semaine environ. Pense à lui pour la suite.`,
    `L’infirmerie va bientôt rendre ${prenomNom(retour)}. Une semaine, à peu près.`,
    `${prenomNom(retour)} trépigne. Il lui reste une semaine de soins, ne le brusque pas.`,
  ]);
  const duel = fixture && matchs.filter(m => m.adv === (fixture.home?.id === model.club?.id ? fixture.away?.id : fixture.home?.id)).at(-1);
  if (duel && adv && issue(duel)) ajouter('duel:' + fixture.id, 'match', 'Préparation', 'Ouvrir la préparation', issue(duel) < 0 ? [
    `On retrouve ${adv} ${quand(jours) || 'bientôt'}. Cette saison, ils nous ont battus ${duel.contre}-${duel.pour}. Je ne l’ai pas digéré.`,
    `${adv}, tu te souviens ? Perdu ${duel.pour}-${duel.contre}. On les rejoue ${quand(jours) || 'bientôt'}.`,
    `J’ai ressorti mes notes sur ${adv} : la dernière fois, ${duel.pour}-${duel.contre} contre nous. Il y a des choses à changer.`,
  ] : [
    `On rejoue ${adv} ${quand(jours) || 'bientôt'}. On les a battus ${duel.pour}-${duel.contre} : ils auront préparé quelque chose.`,
    `${adv}, on a déjà gagné contre eux cette saison, ${duel.pour}-${duel.contre}. Ne crois pas que ce sera pareil.`,
    `J’ai ressorti mes notes sur ${adv} : ${duel.pour}-${duel.contre} pour nous la dernière fois. À refaire.`,
  ]);

  // 6. Prochain match : toujours disponible quand il existe.
  if (fixture) {
    const q = quand(jours) || 'au calendrier', c = adv ? ' contre ' + adv : '', veille = jours !== null && jours <= 1;
    sorties.push({ cle: 'match:' + (fixture.id ?? fixture.date), genre: 'match', priorite: 40, route: jours === 0 ? 'Composition' : 'Préparation', libelle: jours === 0 ? 'Ouvrir la composition' : 'Ouvrir la préparation',
      dire: rang => ({ texte: tour(rang, veille ? [
        `Prochain match ${q}${c}. Séance légère, feuille vérifiée.`,
        `C’est ${q}${c}. On ne leur apprend plus rien, on les laisse arriver frais.`,
        `Match ${q}${c}. Relis ta feuille une fois, pas dix.`,
        `On joue ${q}${c}. Un dernier lancement de touche, et au calme.`,
        `${adv || 'Le match'}, c’est ${q}. Vérifie ton banc : les fins de match se gagnent là.`,
        `Plus qu’une chose à faire ${q}${c} : jouer. Regarde la feuille avant.`,
        `Rendez-vous ${q}${c}. Les gars savent ce qu’ils ont à faire.`,
        `Match ${q}${c}. Je m’occupe des ballons, occupe-toi de la causerie.`,
      ] : [
        `Prochain match ${q}${c}. On prépare dans l’ordre : effectif, composition, plan de jeu.`,
        `On joue ${q}${c}. Choisis un point fort à travailler, pas trois.`,
        `Match ${q}${c}. Regarde d’abord comment ils jouent, on choisira les hommes ensuite.`,
        `Rendez-vous ${q}${c}. On a le temps de bien faire, pas de temps à perdre.`,
        `Ça se joue ${q}${c}. Commence par la conquête : sans ballon, pas de plan.`,
        `Prochain rendez-vous ${q}${c}. Qui a besoin de jouer, qui a besoin de souffler ? Tout part de là.`,
        `Le match est ${q}${c}. Une idée claire dans la tête des gars, et le reste suit.`,
        `${adv || 'Le prochain match'} ${q}, ça se prépare maintenant. Pense au banc en même temps qu’au quinze.`,
      ]) }) });
  }
  // Rien ne presse : contrats, saison et match se relaient d'un jour à l'autre (« Prochain match » reste le repli).
  // La tournure avance quand le sujet revient, pas tous les jours : sinon deux ou trois seulement serviraient.
  const calmes = sorties.filter(x => x.dire), rang = Math.floor(jour / Math.max(1, calmes.length));
  if (varie && calmes.length > 1) tour(jour, calmes).priorite = 65;
  for (const x of calmes) { Object.assign(x, x.dire(rang)); delete x.dire; }
  return sorties.sort((a, b) => b.priorite - a.priorite || a.cle.localeCompare(b.cle));
}

// Retour : { replique: {cle, genre, priorite, texte, route, libelle, action}|null, autres: [cle], ambiance: bool }.
// `ambiance` : autorise le complément d'ambiance (une fois sur quatre, déterministe selon le jour et la réplique).
function choisir(model) {
  if (!obj(model).club || !obj(model.meta).hasCareer) return { replique: null, autres: [], ambiance: false };
  const liste_ = candidats(model, true), premier = liste_[0] || null;
  const jour = String(model.meta?.calendarToday ?? '') + '|' + String(model.club.id);
  const ambiance = fnv(jour + '|' + (premier ? premier.cle : 'rien')) % AMBIANCE_UNE_SUR === 0;
  return {
    replique: premier ? { ...premier, action: { type: 'ecran', route: premier.route, libelle: premier.libelle, detail: 'Ouvrir l’écran concerné' } } : null,
    autres: liste_.slice(1, 4).map(c => c.cle),
    ambiance,
  };
}

module.exports = { choisir, candidats, joursAvant, prochainMatch, SEUIL_CONDITION, AMBIANCE_UNE_SUR };
