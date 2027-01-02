'use strict';
// Portrait cohérent avec la carrure et l'origine d'un joueur (professionnel ou jeune), calculé à la projection :
// aucune donnée de sauvegarde n'est modifiée, le résultat ne dépend que de l'identifiant, du poste, des
// mensurations (documentées ou estimées) et de l'origine. Sans aucune inférence ni génération d'image.
const portraits = require('./portraits.cjs');
// Copie embarquée avec le moteur des étiquettes du catalogue de la banque v2 (le moteur peut tourner sans les images).
const bank = require('./portrait-bank-looks.json');
const TONES = Array.from(bank.tones), CARRURES = Array.from(bank.carrures, Number), AGES = Array.from(bank.ages);
const CENTRES = [-.8, -.25, .35, .85], WINDOW = .55;
const EUROPE = [['L', 66], ['T', 27], ['B', 5], ['D', 2]], PACIFIC = [['T', 20], ['B', 45], ['D', 35]], ASIA = [['L', 62], ['T', 38]], AFRICA = [['T', 10], ['B', 45], ['D', 45]];
// Mêmes tables que YOUTH_LOOKS de dist/development.js, complétées par quelques nations d'Europe des pros.
const LOOKS = {
  FRA: EUROPE, ENG: EUROPE, SCO: EUROPE, WAL: EUROPE, IRE: EUROPE, ITA: EUROPE, POR: EUROPE, ROU: EUROPE,
  ESP: EUROPE, GER: EUROPE, NED: EUROPE, BEL: EUROPE, SUI: EUROPE, POL: EUROPE, SWE: EUROPE, RUS: EUROPE,
  GEO: [['L', 55], ['T', 40], ['B', 5]], ARG: [['L', 58], ['T', 37], ['B', 5]], RSA: [['L', 38], ['T', 14], ['B', 26], ['D', 22]],
  NAM: AFRICA, ZIM: AFRICA, KEN: AFRICA, NZL: [['L', 45], ['T', 25], ['B', 20], ['D', 10]], AUS: [['L', 58], ['T', 24], ['B', 12], ['D', 6]],
  FIJ: PACIFIC, TGA: PACIFIC, SAM: PACIFIC, JPN: ASIA, KOR: ASIA,
};
const POST_SCORES = [['pilier', .85], ['talonneur', .6], ['deuxi', .6], ['troisi', .5], ['num', .55], ['n°', .55], ['demi de m', -.6], ['mêlée', -.6],
  ['demi d', -.45], ['ouverture', -.45], ['ail', -.4], ['centre', 0], ['arri', -.4]];

function postScore(pos) {
  const p = String(pos ?? '').toLowerCase().replace('’', "'");
  for (const [prefix, score] of POST_SCORES) if (p.startsWith(prefix)) return score;
  return null;
}
const clamp = (x, lo, hi) => Math.max(lo, Math.min(hi, x));
// Carrure attendue de -1 (très fin) à 1 (très costaud) : mensurations documentées si elles existent
// (poids corrigé de la taille), sinon le poste (les mensurations estimées en dérivent déjà).
function expectedScore({ pos, heightCm, weightKg, dimensionsSource } = {}) {
  if (dimensionsSource === 'documented' && Number.isFinite(heightCm) && Number.isFinite(weightKg)) return clamp((weightKg - .65 * (heightCm - 185) - 97) / 22, -1, 1);
  return postScore(pos);
}
const fits = (score, cell) => score === null || Math.abs(CENTRES[CARRURES[cell] - 1] - score) <= WINDOW;
const far = (score, cell) => score !== null && Math.abs(CENTRES[CARRURES[cell] - 1] - score) > .9;

function wantedTone(id, nation) {
  const table = LOOKS[nation];
  if (!table) return null;
  let roll = portraits.hash(id + ':look') % 100;
  for (const [tone, weight] of table) { if (roll < weight) return tone; roll -= weight; }
  return table[table.length - 1][0];
}

// facts : player-facts.cjs (mensurations et nation). Renvoie le portrait à utiliser pour un joueur projeté.
function createLooks(facts) {
  const memo = new Map();
  // upgrade : carrière Monde (décision de Léo du 13/11/2026), les joueurs historiques sans marqueur de banque (32 visages)
  // passent sur la banque v2 (160 visages) ; ailleurs la banque historique reste celle du joueur.
  function resolve(player, upgrade = false) {
    const bank = player.appearanceBankVersion === 2 || upgrade ? 2 : 1, cells = bank === 2 ? 160 : 32;
    const physical = facts.project(player.id, null, player), fromModel = player.playerFacts;
    const dims = fromModel && Number.isFinite(fromModel.heightCm) ? fromModel : physical;
    const score = expectedScore({ pos: player.pos, ...dims });
    const persisted = typeof player.appearanceId === 'string' && player.appearanceId.length > 0;
    const base = persisted ? player.appearanceId : player.id;
    // Un portrait déjà orienté à la création (jeune) garde sa teinte ; les autres reçoivent la teinte de leur origine.
    const want = persisted && /:look\d+$/.test(base) ? null : wantedTone(player.id, facts.origin(player.id));
    const cell = id => portraits.hash(id) % cells;
    let id = base;
    // Suffixe « :uN » (visages-clubs.cjs) : visage choisi pour être unique dans l'effectif quand la teinte attendue n'offrait plus de
    // visage libre ; la carrure reste respectée, la teinte n'est plus exigée. Aucun identifiant d'avant ne porte ce suffixe.
    const libre = /:u\d+$/.test(base);
    // Suffixe « :jN » (visages-jeunes.cjs) : portrait jeune choisi pour un moins de 20 ans, teinte et carrure déjà pesées ; jamais redirigé.
    const jeune = /:j\d+$/.test(base);
    if (!jeune && !(fits(score, cell(base)) && (libre || want === null || TONES[cell(base)] === want))) {
      let found = null;
      for (const strict of [true, false]) {
        for (let k = 1; k <= 400 && found === null; k++) {
          const candidate = base + ':c' + k, c = cell(candidate);
          if (fits(score, c) && (!strict || want === null || TONES[c] === want)) found = candidate;
        }
        if (found !== null) break;
      }
      if (found !== null) id = found;
    }
    const c = cell(id);
    const build = score === null ? null : Math.round(clamp((score - CENTRES[CARRURES[c] - 1]) / WINDOW, -1, 1) * 100) / 100;
    return { appearanceId: id, appearanceBuild: build, cell: c, score, tone: TONES[c], want, bank };
  }
  // Un joueur qui a une photo réelle (pack d'identité « Rugby Réel » : portraitPath posé par la projection du pack) garde
  // son image : la banque ne sert qu'aux joueurs sans photo réelle, et on ne touche à aucun de leurs champs de portrait.
  const hasRealPhoto = o => (typeof o.portraitPath === 'string' && o.portraitPath !== '') || (typeof o.identity?.portraitPath === 'string' && o.identity.portraitPath !== '');
  const isPlayer = o => o && typeof o === 'object' && typeof o.id === 'string' && typeof o.pos === 'string' && typeof o.name === 'string' && Number.isFinite(o.age) && typeof o.role !== 'string' && o.sourcePlayerId === undefined;
  // `source` : le joueur de la carrière quand la ligne en est un relevé. Le visage se calcule sur lui, jamais sur la ligne,
  // qui n'en reprend souvent qu'une partie (apparence absente ou vide, poste tenu ce jour-là) : un joueur, un visage.
  function patch(player, upgrade = false, source = player) {
    if (hasRealPhoto(player) || hasRealPhoto(source)) return;
    upgrade = upgrade && (source.appearanceBankVersion === undefined || source.appearanceBankVersion === null);
    const key = [upgrade, source.id, source.pos, source.age, source.appearanceId ?? '', source.appearanceBankVersion ?? 1, source.playerFacts?.weightKg ?? '', source.playerFacts?.heightCm ?? ''].join('|');
    let r = memo.get(key);
    if (!r) { r = resolve(source, upgrade); if (memo.size > 50000) memo.clear(); memo.set(key, r); }
    if (source !== player) {
      player.appearanceId = r.appearanceId;
      if (r.appearanceBuild !== null) player.appearanceBuild = r.appearanceBuild; else delete player.appearanceBuild;
      if (r.bank === 2) player.appearanceBankVersion = 2; else delete player.appearanceBankVersion;
      return;
    }
    if (r.appearanceId !== (player.appearanceId ?? player.id)) player.appearanceId = r.appearanceId;
    if (r.appearanceBuild !== null) player.appearanceBuild = r.appearanceBuild;
    if (upgrade) player.appearanceBankVersion = 2;
  }
  // Ligne d'un joueur de la carrière, même réduite à son nom et son poste.
  const isRow = o => typeof o.name === 'string' && (typeof o.pos === 'string' || o.appearanceId !== undefined) && o.sourcePlayerId === undefined;
  // Lignes qui nomment le joueur sous `nom` (piste d'une recherche, transfert, joueur cité par une lettre) : l'écran n'a qu'elles pour
  // dessiner un joueur qui n'est pas dans l'effectif.
  const citation = o => typeof o.nom !== 'string' || typeof o.name === 'string' ? null : [o.id, o.joueur, o.playerId].find(x => typeof x === 'string') ?? null;
  // Parcourt un modèle projeté (lecture seule de l'état : on ne modifie que la copie envoyée à l'interface).
  function walk(node, seen, upgrade, known) {
    if (!node || typeof node !== 'object' || seen.has(node)) return node;
    seen.add(node);
    if (Array.isArray(node)) { for (const x of node) walk(x, seen, upgrade, known); return node; }
    let source = typeof node.id === 'string' ? known(node.id) : undefined;
    // Visage rangé à part (`look` : carte d'un joueur suivi parti, marqueur d'un compte rendu) : le même que sur la ligne.
    // Joueur disparu : ce que la carte a gardé de lui.
    const look = typeof node.id === 'string' && node.look && typeof node.look === 'object' ? node.look : null;
    if (look && !source && typeof node.pos === 'string') source = { ...look, id: node.id, pos: node.pos, age: node.age };
    if (look && source) {
      // Le pack pose la photo sur la ligne, pas sur le visage rangé à part : la photo le suit.
      if (hasRealPhoto(node) && !hasRealPhoto(look) && node.portraitPath) look.portraitPath = node.portraitPath;
      patch(look, upgrade, source);
    }
    if (source && isRow(node)) patch(node, upgrade, source);
    else if (isPlayer(node)) patch(node, upgrade);
    else { const cite = citation(node), p = cite === null ? undefined : known(cite); if (p) patch(node, upgrade, p); }
    for (const key of Object.keys(node)) { const v = node[key]; if (v && typeof v === 'object') walk(v, seen, upgrade, known); }
    return node;
  }
  const apply = (model, upgrade = /^world/.test(String(model?.meta?.mode ?? '')), known = () => undefined) => walk(model, new Set(), upgrade, known);
  // Pour visages-jeunes.cjs : teinte tirée pour ce joueur (celle du portrait déjà orienté d'un jeune du centre), teintes courantes dans
  // son pays (null : pays inconnu, toutes), et carrure attendue.
  function teintes(player) {
    const nation = facts.origin(player.id, player), table = LOOKS[nation], a = player.appearanceId;
    const orientee = typeof a === 'string' && /:look\d+$/.test(a) ? TONES[portraits.hash(a) % 160] : null;
    return { voulue: orientee ?? wantedTone(player.id, nation), possibles: table ? table.map(([tone]) => tone) : null };
  }
  const carrure = player => expectedScore({ pos: player.pos, ...(Number.isFinite(player.playerFacts?.heightCm) ? player.playerFacts : facts.project(player.id, null, player)) });
  return { resolve, apply, patch, hasRealPhoto, teintes, carrure, fits, far, TONES, AGES };
}
module.exports = { createLooks, expectedScore, postScore, fits, far, wantedTone, TONES, CARRURES, AGES, CENTRES, WINDOW, LOOKS };
