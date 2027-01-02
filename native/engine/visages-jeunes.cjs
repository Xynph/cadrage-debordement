'use strict';
// Visages jeunes pour les moins de 20 ans (décision de Léo, 02/01/2027). La banque de 160 portraits était tirée sans regarder
// l'âge : des jeunes du centre de 16 ans portaient une barbe de trentenaire. L'âge apparent de chaque portrait est dans les
// données (portrait-bank-looks.json, `ages`) : J = jeune, P = jeune adulte (repli), A = adulte, jamais donné ici.
// Un joueur de moins de 20 ans reçoit un identifiant d'apparence « <id>:jN » dont l'empreinte tombe sur un portrait choisi ;
// il est écrit dans la carrière et ne change plus : le joueur garde ce visage toute sa carrière. portrait-looks.cjs ne
// redirige jamais un identifiant « :jN ».
// Sans aléa ni horloge. Actif seulement avec `S.visagesJeunes===1`, posé à la création (marque `visagesJeunes` du journal) :
// dans les carrières d'avant, rien ne change, même pour leurs futurs jeunes.
const portraits = require('./portraits.cjs');
const VERSION = 1, AGE = 20, CHOISI = /:j\d+$/, ESSAIS = 20000;
// Coûts d'un portrait pour un joueur, du plus gênant au moins gênant : déjà porté dans son groupe (centre ou effectif), carrure
// opposée au poste, déjà porté dans l'autre groupe du club, autre teinte que celle tirée (mais courante dans son pays), jeune
// adulte plutôt que jeune, carrure un peu éloignée.
const COUT = { groupe: 10000, carrureOpposee: 2000, club: 400, teinte: 60, repli: 40, carrure: 10 };
const actif = s => !!s && s.visagesJeunes === VERSION;
const aTraiter = (looks, p) => p && typeof p === 'object' && typeof p.id === 'string' && Number.isFinite(p.age) && p.age < AGE
  && !(typeof p.appearanceId === 'string' && CHOISI.test(p.appearanceId)) && !looks.hasRealPhoto(p);

// Premier N tel que l'empreinte de « <id>:jN » tombe sur la cellule voulue (même empreinte que portraits.hash, reprise après le préfixe).
function identifiant(id, cellule) {
  const debut = portraits.hash(id + ':j');
  for (let n = 1; n <= ESSAIS; n++) {
    let h = debut;
    for (const c of String(n)) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
    if (h % 160 === cellule) return id + ':j' + n;
  }
  return null;
}

// Groupes où un même visage se verrait : par club, le centre (et la génération qui s'y présente) puis l'effectif. Les jeunes sans
// club (libres, marché, centres invités) forment leurs propres groupes.
function groupes(s) {
  const centres = new Map((s.aiRoster?.academies || []).map(a => [a.clubId, a.players || []]));
  if (s.development?.academy) centres.set(s.club, [...s.development.academy, ...(s.academyIntake?.players || [])]);
  const out = (s.clubs || []).map(c => [centres.get(c.id) || [], c.players || []]);
  for (const c of s.nativeAcademy?.centers || []) if (Array.isArray(c.players)) out.push([c.players, []]);
  out.push([s.economy?.freeAgents || [], []], [s.market || [], []]);
  return out;
}

function choisir(looks, p, pris, prisClub) {
  const { voulue, possibles } = looks.teintes(p), score = looks.carrure(p), depart = portraits.hash(p.id + ':visage') % 160;
  let choix = -1, moindre = Infinity;
  for (let k = 0; k < 160; k++) {
    const c = (depart + k) % 160, age = looks.AGES[c], teinte = looks.TONES[c];
    if (age === 'A' || possibles && !possibles.includes(teinte) && teinte !== voulue) continue;
    const cout = (pris.get(c) || 0) * COUT.groupe + (prisClub.get(c) || 0) * COUT.club + (voulue && teinte !== voulue ? COUT.teinte : 0)
      + (age === 'P' ? COUT.repli : 0) + (looks.far(score, c) ? COUT.carrureOpposee : looks.fits(score, c) ? 0 : COUT.carrure);
    if (cout < moindre) { moindre = cout; choix = c; }
  }
  return choix;
}

// Attribue un visage à chaque moins de 20 ans qui n'en a pas encore reçu ; renvoie le nombre de joueurs touchés.
function assurer(s, looks) {
  if (!actif(s)) return 0;
  let touches = 0;
  for (const groupe of groupes(s)) {
    if (!groupe.some(joueurs => joueurs.some(p => aTraiter(looks, p)))) continue;
    // Un visage provisoire (moins de 20 ans pas encore passé ici) ne compte pas comme pris, ni un effectif encore sans visages.
    const comptes = groupe.map(joueurs => {
      const m = new Map();
      for (const p of joueurs) if (p && typeof p.appearanceId === 'string' && p.appearanceId && !aTraiter(looks, p) && !looks.hasRealPhoto(p)) { const c = looks.resolve(p, true).cell; m.set(c, (m.get(c) || 0) + 1); }
      return m;
    });
    groupe.forEach((joueurs, i) => {
      // Les plus jeunes d'abord : les portraits les plus jeunes vont aux 15-17 ans, les replis et les doublons aux 18-19 ans.
      for (const p of joueurs.filter(x => aTraiter(looks, x)).sort((a, b) => a.age - b.age)) {
        const c = choisir(looks, p, comptes[i], comptes[1 - i]), id = c < 0 ? null : identifiant(p.id, c);
        if (id === null) continue;
        p.appearanceId = id; p.appearanceBankVersion = 2;
        comptes[i].set(c, (comptes[i].get(c) || 0) + 1);
        touches++;
      }
    });
  }
  return touches;
}

module.exports = { VERSION, AGE, CHOISI, actif, assurer, identifiant, groupes };
