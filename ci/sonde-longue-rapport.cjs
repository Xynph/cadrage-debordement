'use strict';
// Tableaux de la sonde longue du mode Monde : node ci/sonde-longue-rapport.cjs g7.json g4242.json > rapport.md
// Lit les relevés de ci/sonde-longue-monde.cjs et rend les courbes saison par saison (Markdown). Aucun jugement :
// les chiffres seuls, plus les alertes que la sonde a levées.
const fs = require('node:fs');
const fichiers = process.argv.slice(2);
if (!fichiers.length) { console.error('Usage : node ci/sonde-longue-rapport.cjs <relevé.json>…'); process.exit(2); }
const R = fichiers.map(f => JSON.parse(fs.readFileSync(f, 'utf8'))).sort((a, b) => a.graine - b.graine || (a.conditions < b.conditions ? 1 : -1));
const nom = r => r.graine + (r.conditions === 'jeu' ? ' (conditions du jeu' + (r.memoireNode ? ', ' + r.memoireNode : '') + ')' : '');
const ETATS = { 'en cours': 'INTERROMPUE (processus tué : mémoire ou délai)', terminee: 'terminée', bloquee: 'BLOQUÉE', budget: 'arrêtée au budget de temps' };
const out = [];
const table = (tetes, lignes) => { out.push('| ' + tetes.join(' | ') + ' |', '|' + tetes.map(() => ' --- ').join('|') + '|', ...lignes.map(l => '| ' + l.map(x => x ?? '–').join(' | ') + ' |'), ''); };
const k = n => n === null || n === undefined ? '–' : Math.abs(n) >= 1e6 ? (Math.round(n / 1e5) / 10).toLocaleString('fr-FR') + ' M' : Math.abs(n) >= 1e3 ? Math.round(n / 1e3) + ' k' : String(n);
const pc = x => x === null || x === undefined ? '–' : Math.round(x * 100) + ' %';
const sum = l => l.reduce((s, x) => s + x, 0);
const DIVISIONS = { elite: 'Élite (France 1)', accession: 'Pro D2 (France 2)', nationale: 'Nationale (France 3)', prem: 'Angleterre 1', champ: 'Angleterre 2', urc: 'Ligue celte', srp: 'Super Rugby', 'jlo-d1': 'Japon 1', 'jlo-d2': 'Japon 2', guest: 'Invités' };
const nomDiv = d => DIVISIONS[d] || d;

out.push('# Sonde longue du mode Monde', '');
table(['Graine', 'État', 'Saisons jouées', 'Durée', 'Code', 'Machine'], R.map(r => [nom(r), (ETATS[r.etat] || r.etat) + (r.arret ? ' : ' + r.arret.raison.replace(/\|/g, '/').slice(0, 300) : ''), r.saisons.length + ' / ' + r.saisonsDemandees, r.minutes + ' min', String(r.source || '').slice(0, 10), r.plateforme + ', node ' + r.node]));
const alertes = R.flatMap(r => r.alertes.map(a => `- graine ${nom(r)} : ${a}`));
out.push('## Alertes de la sonde', '', ...(alertes.length ? alertes : ['Aucune.']), '');

for (const r of R) {
  const L = r.plafonds, S = r.saisons;
  out.push(`## Graine ${nom(r)}`, '');
  if (r.arret) out.push('**Arrêt** : ' + r.arret.raison + (r.arret.commande ? ` (commande ${r.arret.commande}, saison ${r.arret.saison}, semaine ${r.arret.semaine}, phase ${r.arret.phase})` : ''), '');

  out.push('### Durée, mémoire, sauvegarde', '', `Plafonds : ${k(L.maxSaveNodes)} nœuds, ${Math.round(L.saveBytes / 1048576)} Mio de texte (export), tableaux de ${L.tableau} éléments, connaissance ${k(L.connaissance)}, évolution ${k(L.evolution)}, ${L.maxMatches} rencontres. « Pire » = le plus haut des contrôles de la saison (en cours de saison, à sa fin, puis après « Saison suivante »).`, '');
  const ligneCtl = (nom, s, ctls, extra) => {
    const pire = cle => Math.max(...ctls.map(c => c.parts[cle]));
    const gros = ctls.map(c => c.tableaux.find(t => !/^(potentialEvolution|playerKnowledge)\.records\[\]$/.test(t[1])) || c.tableaux[0]).sort((a, b) => b[0] - a[0])[0];
    const fin = ctls.find(c => c.moment === 'fin de saison') || ctls[ctls.length - 1];
    return [nom, ...extra, fin.mo, fin.profilMo, fin.gzipMo, k(Math.max(...ctls.map(c => c.noeuds))), pc(pire('noeuds')), pc(pire('octets')), pc(pire('exportCompresse')), pc(pire('connaissance')), pc(pire('evolution')), gros[0] + ' (' + gros[1] + ')', pc(pire('tableau')), pc(pire('rencontres')), pc(pire('libres')), pc(pire('marche')), pc(pire('effectif')), pc(pire('centre')), pc(pire('profil')), Math.max(...ctls.map(c => c.validationMs)), ctls.every(c => c.valide) ? 'oui' : 'NON : ' + ctls.find(c => !c.valide).erreur.slice(0, 120)];
  };
  table(['Saison', 'Saison (min)', 'Passage (min)', 'Pic RSS (Mo)', 'Pic tas (Mo)', 'Texte fin (Mo)', 'Profil fin (Mo)', 'gzip (Mo)', 'Nœuds max', '% nœuds', '% texte brut / export', '% export compressé', '% connaissance', '% évolution', 'Plus grand tableau (hors anneau)', '% tableau', '% rencontres', '% libres', '% marché', '% effectif', '% centre', '% profil (64 Mio)', 'Validation (ms)', 'Valide'],
    [ligneCtl('création', null, [r.creation.controle], [r.creation.minutes, '–', r.creation.rssMo, '–']), ...S.map(s => ligneCtl(s.n, s, [...s.controles, s.controleFin, s.controleApres], [s.minutesSaison, s.minutesPassage, s.picRssMo, s.picTasMo]))]);

  out.push('### Le monde au début de chaque saison (après « Saison suivante »)', '');
  const rel = [['1 (création)', r.creation.releve], ...S.map(s => [s.n + 1, s.apres])];
  table(['Début de saison', 'Joueurs pros', 'Note moy.', 'p10 / méd. / p90', 'Max', '≥ 85', '≥ 90', 'Âge moy.', '≤ 21 ans', '≥ 33 ans', 'Libres', 'Libres ≥ 75', 'Libres ≥ 85', 'Âge libres', 'Jeunes (centres)', 'Transferts notés', 'Événements IA'],
    rel.map(([n, x]) => { const m = x.monde, t = m.tranches, lt = m.libresTranches; return [n, m.joueurs, m.notes.moy, `${m.notes.p10} / ${m.notes.med} / ${m.notes.p90}`, m.notes.max, t[6] + t[7], t[7], m.ages.moy, m.agesTranches.m21, m.agesTranches.p33, m.libres, sum(lt.slice(4)), sum(lt.slice(6)), m.libresAges?.moy, m.jeunes, m.transferts, m.evenementsIA]; }));

  const divs = Object.keys(r.creation.releve.divisions);
  const parDiv = (titre, f, source = 'apres') => {
    out.push('### ' + titre, '');
    table(['Championnat', ...(source === 'apres' ? ['S1'] : []), ...S.map(s => 'S' + (source === 'apres' ? s.n + 1 : s.n))], divs.map(d => [nomDiv(d), ...(source === 'apres' ? [f(r.creation.releve.divisions[d])] : []), ...S.map(s => s[source].divisions[d] ? f(s[source].divisions[d]) : '–')]));
  };
  parDiv('Note moyenne des joueurs par championnat (début de saison)', d => d.notes.moy);
  parDiv('Joueurs à 85 et plus par championnat (début de saison)', d => d.tranches[6] + d.tranches[7]);
  parDiv('Note des 23 meilleurs, médiane des clubs (min – max)', d => `${Math.round(d.note23.med * 10) / 10} (${Math.round(d.note23.min)}–${Math.round(d.note23.max)})`);
  parDiv('Âge moyen par championnat (début de saison)', d => d.ages.moy);
  parDiv('Effectif des clubs au début de saison : médiane (min – max)', d => `${d.effectif.med} (${d.effectif.min}–${d.effectif.max})`);
  parDiv('Effectif des clubs en fin de saison : médiane (min – max)', d => `${d.effectif.med} (${d.effectif.min}–${d.effectif.max})`, 'fin');
  parDiv('Jeunes des centres de formation par club : médiane (min – max)', d => d.jeunes ? `${d.jeunes.med} (${d.jeunes.min}–${d.jeunes.max})` : '–');
  parDiv('Caisse des clubs en fin de saison : médiane (min … max)', d => `${k(d.caisse.med)} (${k(d.caisse.min)} … ${k(d.caisse.max)})`, 'fin');
  parDiv('Clubs en difficulté en fin de saison : caisse négative / endettés / caisse − dette négative', d => `${d.caisseNegative} / ${d.endettes} / ${d.netNegatif}`, 'fin');
  parDiv('Masse salariale annuelle en fin de saison : médiane (max)', d => `${k(d.masse.med)} (${k(d.masse.max)})`, 'fin');
  parDiv('Masse / recettes en fin de saison : médiane (max)', d => `${d.masseSurRecettes.med} (${d.masseSurRecettes.max})`, 'fin');
  parDiv('Clubs au-dessus du plafond de la ligue / de la limite que le club s\'autorise (fin de saison)', d => d.sansPlafond === d.clubs ? `sans plafond / ${d.horsLimiteClub ?? '–'}` : `${d.horsPlafond ?? '–'} / ${d.horsLimiteClub ?? '–'}`, 'fin');

  out.push('### Le club du manager (fin de saison)', '');
  table(['Saison', 'Championnat', 'Rang', 'Pts (V-N-D)', 'Caisse', 'Masse', 'Recettes', 'Effectif', 'Note des 23', 'Âge', 'Confiance', 'Jeunes', 'Prolongés par le DS', 'Recrues (refus)'],
    S.map(s => { const j = s.fin.joue; return [s.n, nomDiv(j.division), j.rang + '/' + j.sur, `${j.points} (${j.v}-${j.n}-${j.d})`, k(j.caisse), k(j.masse), k(j.recettes), j.effectif, j.note23, j.age, j.confiance, j.jeunes, j.prolongationsDS, s.recrutement ? s.recrutement.signes.length + ' (' + s.recrutement.refus.length + ')' : '–']; }));
  const refus = S.flatMap(s => (s.recrutement?.refus || []).map(x => x.raison));
  if (refus.length) { const c = {}; for (const x of refus) c[x] = (c[x] || 0) + 1; out.push('Refus de recrutement : ' + Object.entries(c).sort((a, b) => b[1] - a[1]).slice(0, 5).map(([x, n]) => `${n} × « ${x} »`).join(' ; '), ''); }

  if (S.length) {
    const fin = S[S.length - 1];
    out.push(`### Ce qui grossit dans la sauvegarde (création → fin de la saison ${fin.n})`, '');
    const avant = new Map(r.creation.sections);
    table(['Section', 'Création (Mo)', 'Fin (Mo)', '×'], fin.sections.slice(0, 10).map(([c, n]) => [c, avant.has(c) ? Math.round(avant.get(c) / 104857.6) / 10 : '–', Math.round(n / 104857.6) / 10, avant.get(c) ? Math.round(n / avant.get(c) * 10) / 10 : '–']));
    const ca = new Map(r.creation.champsJoueurs.champs), nA = r.creation.champsJoueurs.joueurs, nB = fin.champsJoueurs.joueurs;
    table(['Champ d\'un joueur', 'Octets par joueur à la création', 'À la fin', '×'], fin.champsJoueurs.champs.map(([c, n]) => { const a = ca.has(c) ? Math.round(ca.get(c) / nA) : null, b = Math.round(n / nB); return [c, a, b, a ? Math.round(b / a * 10) / 10 : '–']; }));
  }
}
process.stdout.write(out.join('\n') + '\n');
