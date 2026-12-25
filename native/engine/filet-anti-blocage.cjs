'use strict';
// Filet anti-blocage (22/12/2026, captures/audit-fable-20261222/FILET-ANTI-BLOCAGE.md) : quand le contrôle de cohérence de
// la sauvegarde (dist/saves.js, validateCareer) refuse la carrière en mémoire, worker.cjs revient au dernier état validé
// au lieu de garder la décision fautive au journal. Ce module ne décide rien : il dit OÙ le contrôle a refusé (quel
// joueur ou club, quelle grandeur) et garde le détail dans un fichier du profil. Aucun contrôle n'est retiré ni élargi.
const fs = require('node:fs');
const path = require('node:path');

const PREFIXE = 'diagnostic-blocage-', GARDES = 20;

// Dans la VM : rejoue le contrôle refusé sur la carrière en mémoire, lue à travers un relais qui note les dernières
// valeurs lues (en lecture), et renvoie l'endroit du refus. Deux passes :
//   1. parcours général (mêmes règles que safeTree : texte, nombre, liste, clé) : chemin exact de la valeur refusée ;
//   2. contrôles typés (validateCareer sans son parcours général) : dernière valeur lue avant le refus.
// `attendu` : message du refus d'origine ; un autre message à la seconde passe ne localise rien (null).
function localiserDansLaVM(attendu) {
  const racine = S;
  if (!racine || typeof racine !== 'object') return 'null';
  const court = v => { const t = typeof v === 'string' ? v : JSON.stringify(v) ?? String(v); return t.length > 60 ? t.slice(0, 57) + '…' : t; };
  const tous = () => { const m = new Map(); for (const c of Array.isArray(racine.clubs) ? racine.clubs : []) for (const p of Array.isArray(c?.players) ? c.players : []) if (p && typeof p.id === 'string') m.set(p.id, [p, c]); return m; };
  function decrire(chemin, valeur, passe) {
    const objets = [racine]; let o = racine;
    for (const k of chemin.slice(0, -1)) { o = o == null ? undefined : o[k]; objets.push(o); }
    let club = null, joueur = null, nom = null;
    if (chemin[0] === 'clubs' && typeof racine.clubs?.[chemin[1]]?.name === 'string') club = racine.clubs[chemin[1]].name;
    for (let i = objets.length - 1; i >= 1 && !joueur; i--) {
      const x = objets[i];
      if (!x || typeof x !== 'object') continue;
      if (chemin[i - 2] === 'players' && typeof x.name === 'string') joueur = x.name;
      else if (typeof x.playerId === 'string') { const t = tous().get(x.playerId); if (t) { joueur = t[0].name; club = club ?? t[1].name; } }
      if (nom === null && typeof x.name === 'string') nom = x.name;
    }
    if (!joueur && !club && typeof racine.clubs?.[racine.club]?.name === 'string' && chemin[0] !== 'clubs') nom = nom ?? null;
    const texte = chemin.map((k, i) => /^\d+$/.test(k) ? '[' + k + ']' : (i ? '.' : '') + k).join('');
    return { passe, chemin: texte, cles: chemin.slice(-3), valeur: valeur === undefined ? 'absente' : court(valeur), joueur, club, nom: joueur ? null : nom };
  }
  // Passe 1 : parcours général, sans relais.
  let trouve = null;
  (function visite(v, chemin, profondeur) {
    if (trouve || profondeur > 40) return;
    if (typeof v === 'string') { if (v.length > 6000 || /[<>"`&\u0000-\u0008\u000b\u000c\u000e-\u001f]/.test(v)) trouve = decrire(chemin, v, 'texte'); }
    else if (typeof v === 'number') { if (!Number.isFinite(v) || v < -1e12 || v > 1e12) trouve = decrire(chemin, String(v), 'nombre'); }
    else if (Array.isArray(v)) { for (let i = 0; i < v.length && !trouve; i++) visite(v[i], chemin.concat(String(i)), profondeur + 1); }
    else if (v !== null && typeof v === 'object') { for (const k of Object.keys(v)) { if (trouve) break; if (k.length >= 200 || /[<>"`&]/.test(k)) { trouve = decrire(chemin.concat(k), k, 'clé'); break; } visite(v[k], chemin.concat(k), profondeur + 1); } }
    else if (v !== null && typeof v !== 'boolean') trouve = decrire(chemin, typeof v === 'undefined' ? undefined : typeof v, 'valeur');
  })(racine, [], 0);
  if (trouve) return JSON.stringify({ lieu: trouve, lectures: [] });
  // Passe 2 : contrôles typés à travers un relais (au plus 300 000 objets relayés).
  const metas = new WeakMap(), relais = new WeakMap(), lectures = []; let crees = 0;
  // Le contrôle pose et retire lui-même quelques valeurs (identité d'un club d'une ancienne carrière) : ces écritures
  // passent telles quelles, comme hors diagnostic ; un objet relayé est rendu à la carrière sans son relais.
  const cibles = new WeakMap(), nu = v => (v !== null && typeof v === 'object' && cibles.get(v)) || v;
  const poignee = {
    get(cible, cle) {
      const v = Reflect.get(cible, cle, cible);
      if (typeof cle !== 'string' || typeof v === 'function') return v;
      if (v !== null && typeof v === 'object') return relayer(v, cible, cle);
      if (cle !== 'length') { lectures.push([cible, cle, v]); if (lectures.length > 48) lectures.splice(0, 24); }
      return v;
    },
    set(cible, cle, v) { return Reflect.set(cible, cle, nu(v), cible); },
    defineProperty(cible, cle, d) { return Reflect.defineProperty(cible, cle, 'value' in d ? { ...d, value: nu(d.value) } : d); }
  };
  function relayer(objet, parent, cle) {
    let r = relais.get(objet);
    if (r) return r;
    if (crees >= 300000) return objet;
    crees++; metas.set(objet, [parent, cle]); r = new Proxy(objet, poignee); relais.set(objet, r); cibles.set(r, objet);
    return r;
  }
  const cheminDe = (objet, cle) => { const c = [cle]; let o = objet; for (let n = 0; n < 60 && o !== racine; n++) { const m = metas.get(o); if (!m) return null; c.unshift(m[1]); o = m[0]; } return o === racine ? c : null; };
  const parcours = safeTree; let message = null;
  try {
    S = relayer(racine, null, ''); safeTree = function () {};
    try { validateCareer(S); } catch (e) { message = String(e?.message); }
  } finally { S = racine; safeTree = parcours; }
  if (message === null || message !== attendu) return JSON.stringify({ lieu: null, lectures: [], autre: message });
  const lues = lectures.slice(-12).map(([o, k, v]) => ({ c: cheminDe(o, k), v })).filter(x => x.c);
  const derniere = lues[lues.length - 1];
  return JSON.stringify({ lieu: derniere ? decrire(derniere.c, derniere.v, 'contrôle') : null, lectures: lues.map(x => decrire(x.c, x.v, 'contrôle')).map(x => ({ chemin: x.chemin, valeur: x.valeur })) });
}
const SOURCE = 'globalThis.nativeFiletLocaliser=' + localiserDansLaVM.toString() + ';';

// Grandeur en mots du club d'après les dernières clés du chemin ; null quand elle n'a pas de nom pour le manager (la clé
// technique reste au fichier de diagnostic, jamais à l'écran).
const MOTS = Object.freeze({
  'satisfaction.score': 'satisfaction', satisfaction: 'satisfaction', condition: 'forme', injury: 'blessure', cash: 'trésorerie', rating: 'niveau',
  potential: 'potentiel', morale: 'moral', wage: 'salaire', salary: 'salaire', contractEnd: 'fin de contrat', age: 'âge', fatigue: 'fatigue',
  fanTrust: 'confiance des supporters', mediaTrust: 'relation avec la presse', boardPressure: 'pression du conseil', budget: 'budget', points: 'points'
});
const VAGUES = new Set(['score', 'value', 'v', 'n', 'level', 'total']);
function grandeur(cles) {
  const noms = (cles || []).filter(k => !/^\d+$/.test(k)), cle = noms[noms.length - 1], avant = noms[noms.length - 2];
  if (cle === undefined) return null;
  return MOTS[avant + '.' + cle] ?? MOTS[cle] ?? (VAGUES.has(cle) ? MOTS[avant] : null) ?? null;
}
// Phrase courte pour le joueur : qui, quelle grandeur, quelle valeur. Vide quand rien ne se dit simplement.
function phrase(lieu) {
  const qui = lieu ? lieu.joueur ? lieu.joueur + (lieu.club ? ' (' + lieu.club + ')' : '') : lieu.club || lieu.nom || null : null;
  const quoi = lieu ? grandeur(lieu.cles) : null;
  if (!qui && !quoi) return '';
  const valeur = /^-?\d+(\.\d+)?$/.test(lieu.valeur) ? ' à ' + String(Math.round(Number(lieu.valeur) * 10) / 10).replace('.', ',').replace('-', '−') : '';
  return 'En cause : ' + [qui, quoi && quoi + valeur].filter(Boolean).join(', ') + '.';
}

// Localise le refus (jamais d'exception : un diagnostic impossible ne doit pas aggraver le refus).
function localiser(run, message) {
  try { return JSON.parse(run('nativeFiletLocaliser(' + JSON.stringify(String(message)) + ')')); }
  catch (e) { return { lieu: null, lectures: [], echec: String(e?.message) }; }
}

// Écrit le fichier de diagnostic dans le dossier du profil ; garde les GARDES plus récents. Renvoie son nom, ou null.
function ecrire(dataDir, rapport, nom = null) {
  try {
    fs.mkdirSync(dataDir, { recursive: true });
    if (!nom) {
      const d = new Date(), z = n => String(n).padStart(2, '0');
      const base = PREFIXE + d.getFullYear() + z(d.getMonth() + 1) + z(d.getDate()) + '-' + z(d.getHours()) + z(d.getMinutes()) + z(d.getSeconds());
      nom = base + '.json';
      for (let n = 2; fs.existsSync(path.join(dataDir, nom)); n++) nom = base + '-' + n + '.json';
    }
    fs.writeFileSync(path.join(dataDir, nom), JSON.stringify(rapport, null, 1) + '\n');
    const anciens = fs.readdirSync(dataDir).filter(f => f.startsWith(PREFIXE) && f.endsWith('.json')).sort();
    for (const f of anciens.slice(0, Math.max(0, anciens.length - GARDES))) { try { fs.unlinkSync(path.join(dataDir, f)); } catch { /* ménage facultatif */ } }
    return nom;
  } catch { return null; }
}

// Autre tirage au sort d'une journée refusée (worker.cjs, filetAutreTirage) : graine n d'après celle de la journée. Même
// carrière, même journée, mêmes nouveaux tirages à chaque essai.
const TIRAGES = 3;
const autreGraine = (graine, n) => (Math.imul((graine ^ (graine >>> 15)) >>> 0, 0x2c1b3c6d) + Math.imul(n, 0x9e3779b9)) >>> 0;

const MOIS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
function jourDit(date) {
  const m = /^\d{4}-(\d{2})-(\d{2})$/.exec(date ?? '');
  return m && MOIS[m[1] - 1] ? (Number(m[2]) === 1 ? '1er' : Number(m[2])) + ' ' + MOIS[m[1] - 1] : null;
}
const jourAnnee = date => { const j = jourDit(date); return j ? j + ' ' + date.slice(0, 4) : null; };
const toutesJournees = actions => actions.every(a => a.c === 'advance_day');
const journee = actions => { const j = jourDit(actions[0]?.p?.fromDate); return j ? 'La journée du ' + j : 'Cette journée'; };
// Ce que le joueur lit après une annulation : titre de la fenêtre, première phrase et suite. `rejouee` : la première journée
// annulée a été rejouée avec un autre tirage ; `butee` : aucun autre tirage n'est accepté, elle refusera encore ;
// `precedente` : date de jeu de la sauvegarde précédente de la même carrière, proposée par un bouton de la fenêtre.
function annonce(actions, { rejouee = false, butee = false, lieu = null, precedente = null } = {}) {
  const n = actions.length, jours = toutesJournees(actions);
  if (rejouee) {
    return { titre: 'Journée rejouée', phrases: [
      journee(actions) + ' n’a pas pu être enregistrée : elle vient d’être rejouée et certains résultats ont pu changer.',
      (n > 1 ? 'Les journées suivantes restent à jouer. ' : '') + 'Ton dernier clic n’a pas été pris en compte.', 'Le reste de ta partie est intact, tu peux continuer.'
    ] };
  }
  const debut = n === 1 ? 'Ta dernière ' + (jours ? 'journée' : 'décision') + ' n’a pas pu être enregistrée ; elle est annulée'
    : 'Tes ' + n + ' dernières ' + (jours ? 'journées' : 'actions') + ' n’ont pas pu être enregistrées ; elles sont annulées';
  return { titre: 'Retour en arrière', phrases: [
    debut + ' et cette nouvelle action n’a pas été appliquée.', phrase(lieu),
    butee ? journee(actions) + ' bloque encore après ' + TIRAGES + ' autres essais. Change une décision qui touche à ce point, ou '
      + (precedente ? 'reviens à ta sauvegarde précédente, au ' + jourAnnee(precedente) + '.' : 'rouvre une sauvegarde plus ancienne dans « Mes carrières ».')
      : 'Le reste de ta partie est intact, tu peux continuer.'
  ].filter(Boolean) };
}
function resume(actions, lieu, { rejouee = false } = {}) {
  if (rejouee) return journee(actions) + ' n’avait pas pu être enregistrée : elle a été rejouée.';
  const n = actions.length;
  return (n + (toutesJournees(actions) ? ' journée' : ' action') + (n > 1 ? 's annulées. ' : ' annulée. ') + phrase(lieu)).trim();
}

// Avis d'une annulation que le joueur n'a pas encore lue (jeu quitté juste après) : gardé à côté du profil auquel il
// s'applique (empreinte), montré à la relance, puis retiré. Celui d'une autre carrière n'est ni montré ni touché.
const AVIS = 'avis-annulation.json';
function garderAvis(dataDir, avis) { try { fs.writeFileSync(path.join(dataDir, AVIS), JSON.stringify(avis)); } catch { /* avis facultatif */ } }
function retirerAvis(dataDir) { try { fs.unlinkSync(path.join(dataDir, AVIS)); } catch { /* déjà retiré */ } }
function lireAvis(dataDir, profil) {
  try {
    const avis = JSON.parse(fs.readFileSync(path.join(dataDir, AVIS), 'utf8'));
    return typeof profil === 'string' && avis.profil === profil && typeof avis.text === 'string' ? avis : null;
  } catch { return null; }
}

module.exports = { jourAnnee, TIRAGES, autreGraine, annonce, resume, garderAvis, retirerAvis, lireAvis, SOURCE, PREFIXE, GARDES, localiser, phrase, grandeur, ecrire };
