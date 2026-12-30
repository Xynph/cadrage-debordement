'use strict';
// Récit d'après-match (match-recit.cjs) sur de vrais matchs : joue une saison Monde (ou --matchs n), relève la phrase-titre et le
// souvenir de chaque bilan, CONTRÔLE chaque fait affirmé contre d'autres sources que celles du récit (fil des marques, historique
// et classement une fois le résultat validé, journal des débuts, notes de match) et mesure la variété.
// Usage : node scripts/sonde-recit-apres-match.cjs [--club 29] [--graine 4242] [--matchs 60] [--sortie x.json] [--etat e.json --duree 500]
//         node scripts/sonde-recit-apres-match.cjs --bilan x.json [y.json …]  (variété des relevés, sans jouer)
const fs = require('node:fs');
const H = require('../tests/helpers/carriere-monde.cjs');
const V = require('../tests/helpers/recit-verite.cjs');
const opt = (nom, d) => { const i = process.argv.indexOf('--' + nom); return i < 0 ? d : process.argv[i + 1]; };

function jouer({ club, graine, matchs, sortie, etat = '', duree = Infinity }) {
  const debut = Date.now();
  const jeu = H.ouvrir({ testVm: true, hebdomadaire: true, rapide: true, seed: graine }), lignes = [], fautes = [];
  const lire = code => JSON.parse(jeu.bridge.vm.run('JSON.stringify((' + code + ')??null)'));
  try {
    let model, courant = null;
    // Reprise d'une saison jouée en plusieurs fois (--etat fichier --duree secondes).
    if (etat && fs.existsSync(etat)) {
      const garde = JSON.parse(fs.readFileSync(etat, 'utf8'));
      jeu.bridge.vm.reprendre(garde.S); lignes.push(...garde.lignes); fautes.push(...garde.fautes);
      model = jeu.regler(jeu.call('snapshot'));
    } else model = H.creer(jeu, club);
    const call = jeu.call;
    jeu.call = (commande, charge) => {
      const r = call(commande, charge), d = r?.live?.finished ? r.live.direct : null;
      if (d && d.recit !== undefined && d.pourquoi && courant?.rencontre !== d.rencontre)
        courant = { rencontre: d.rencontre, camp: d.camp, score: r.live.score, paire: r.live.pair, essais: r.live.tries, recit: d.recit, marques: d.marques, bonus: d.bonus, raisons: d.pourquoi.raisons, minutes: lire('CDMatchNotes.contexte(S.live).minutes'), avant: V.avant(lire), force: lire('S.contextualMatch?.current?.phases?.[0]?.context?.pronostic') };
      return r;
    };
    while (lignes.length < matchs && Date.now() - debut < duree * 1000) {
      model = H.jusquAuMatch(jeu, model);
      if (model.meta.season > 1 && opt('saisons', '1') === '1') break;
      courant = null;
      model = H.jouerLeMatch(jeu, model);
      if (!courant) { fautes.push('aucun récit relevé'); continue; }
      const f = V.controler(courant, V.apres(lire, courant), club);
      fautes.push(...f.map(x => courant.rencontre + ' : ' + x));
      lignes.push({ rencontre: courant.rencontre, score: [courant.score[courant.camp], courant.score[1 - courant.camp]], titre: courant.recit?.titre, souvenir: courant.recit?.souvenir, gabi: V.puceGabi(courant.raisons), fautes: f });
      console.log(lignes.length, lignes.at(-1).score.join('-'), courant.recit?.titre?.cle, '|', courant.recit?.titre?.texte, '|', courant.recit?.souvenir ? courant.recit.souvenir.nom + ' · ' + courant.recit.souvenir.texte : '-', f.length ? 'FAUX ' + f.join(' ; ') : '');
      if (sortie) fs.writeFileSync(sortie, JSON.stringify(lignes));
    }
    if (etat) fs.writeFileSync(etat, JSON.stringify({ S: jeu.bridge.vm.etat(), lignes, fautes }));
  } finally { jeu.fermer(); }
  return { lignes, fautes };
}

module.exports = { jouer };
if (require.main === module) {
  if (process.argv.includes('--bilan')) {
    for (const f of process.argv.slice(process.argv.indexOf('--bilan') + 1)) V.afficherVariete(f, JSON.parse(fs.readFileSync(f, 'utf8')));
  } else {
    const { lignes, fautes } = jouer({ club: Number(opt('club', 29)), graine: Number(opt('graine', 4242)), matchs: Number(opt('matchs', 60)), sortie: opt('sortie', ''), etat: opt('etat', ''), duree: Number(opt('duree', Infinity)) });
    V.afficherVariete('saison', lignes);
    console.log(fautes.length ? 'FAUTES\n' + fautes.join('\n') : 'Aucune phrase fausse sur ' + lignes.length + ' matchs');
    process.exitCode = fautes.length ? 1 : 0;
  }
}
