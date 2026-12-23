'use strict';
// Garde « une commande fermée dit pourquoi » (22/12/2026). Le jeu n'affiche aucune bulle : une commande grisée sans mot
// laisse le joueur sans raison. Toute fermeture passe donc par le composant commun native/godot/ui/ferme.gd
// (cadenas + mot court), sauf les cas listés dans tests/boutons-fermes-exemptions.json avec leur motif :
//   evident       bornes, rien de choisi, formulaire incomplet : l'état de l'écran suffit ;
//   attente       commande en vol, chargement ;
//   deja_lisible  la raison est déjà écrite à l'écran par un autre moyen (pastille, mot, état) ;
//   match         commandes du match en direct, traitées à part ;
//   outil         outils hors partie (éditeurs, packs) ;
//   technique     fabrique ou condition dont la raison est posée juste après par Ferme.si, écran mort.
// Lecture du code seulement, sans Godot. Ce qui est garanti, et rien de plus :
//   1. un nouveau `x.disabled = …` hors composant et hors exemptions échoue ;
//   2. une pilule Tuile.pilule fermable sans Ferme.si juste après échoue (hors exemptions « pilules ») ;
//   3. retirer un Ferme.si, Ferme.etiquette ou Ferme.entete d'un fichier (ou le remplacer par Ferme.occupe) échoue :
//      leur nombre par fichier est tenu dans tests/boutons-fermes-raisons.json.
// Non garanti : que le mot soit le bon, qu'une raison en mode ECRAN soit bien visible sur le même écran, qu'une raison
// écrite autrement (pastille, mot) reste affichée, ni les boutons fermés par une autre fabrique.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');

const RACINE = path.join(__dirname, '../native/godot');
const MOTIFS = ['evident', 'attente', 'deja_lisible', 'match', 'outil', 'technique'];
const exemptions = JSON.parse(fs.readFileSync(path.join(__dirname, 'boutons-fermes-exemptions.json'), 'utf8'));

function scripts(dossier, liste = []) {
  for (const e of fs.readdirSync(dossier, { withFileTypes: true })) {
    if (e.name.startsWith('.') || ['addons', 'tests', 'art', 'assets', 'engine', 'build'].includes(e.name)) continue;
    const p = path.join(dossier, e.name);
    if (e.isDirectory()) scripts(p, liste);
    else if (e.name.endsWith('.gd')) liste.push(p);
  }
  return liste;
}

// Lignes qui ferment une commande à la main : `x.disabled = <autre chose que false>` ou `set_disabled(<…>)`.
function fermetures(code) {
  const lignes = [];
  for (const brute of code.split(/\r?\n/)) {
    const ligne = brute.trim();
    if (ligne.startsWith('#')) continue;
    const sans = ligne.replace(/"(?:[^"\\]|\\.)*"/g, '""');
    for (const m of sans.matchAll(/(?:\.|\b)disabled\s*=(?!=)\s*([^;]*)/g)) {
      const droite = m[1].replace(/#.*$/, '').trim();
      if (droite !== 'false') { lignes.push(ligne); break; }
    }
    if (/\bset_disabled\(\s*(?!false\s*\))/.test(sans) && !lignes.includes(ligne)) lignes.push(ligne);
  }
  return lignes;
}

const table = (() => {
  const code = fs.readFileSync(path.join(RACINE, 'ui/ferme.gd'), 'utf8');
  const bloc = code.match(/const MOTS := \{([\s\S]*?)\n\}/)[1];
  return Object.fromEntries([...bloc.matchAll(/"([a-z_0-9]+)":\s*"([^"]+)"/g)].map(m => [m[1], m[2]]));
})();

test('Vocabulaire commun : un mot court par raison, majuscule initiale, sans point', () => {
  assert.ok(Object.keys(table).length >= 30, 'table MOTS lue');
  const vus = new Map();
  for (const [cle, mot] of Object.entries(table)) {
    assert.ok([...mot].length <= 12, `« ${mot} » (${cle}) dépasse 12 caractères`);
    assert.ok(!mot.includes('.'), `« ${mot} » (${cle}) porte un point d'abréviation`);
    assert.equal(mot[0], mot[0].toUpperCase(), `« ${mot} » (${cle}) commence par une minuscule`);
    assert.ok(mot.split(/\s+/).length <= 3, `« ${mot} » (${cle}) est une phrase`);
    assert.ok(!vus.has(mot), `« ${mot} » sert deux clés : ${vus.get(mot)} et ${cle}`);
    vus.set(mot, cle);
  }
});

test('Toute commande fermée passe par ui/ferme.gd, sauf exemption motivée', () => {
  const manques = [], perimees = [];
  const restantes = new Map(Object.entries(exemptions).map(([f, l]) => [f, l.map(e => ({ ...e, vu: false }))]));
  for (const [f, l] of restantes) for (const e of l) assert.ok(MOTIFS.includes(e.motif), `${f} : motif « ${e.motif} » inconnu`);
  for (const fichier of scripts(RACINE)) {
    const rel = path.relative(RACINE, fichier).replace(/\\/g, '/');
    if (rel === 'ui/ferme.gd') continue;
    for (const ligne of fermetures(fs.readFileSync(fichier, 'utf8'))) {
      const e = (restantes.get(rel) || []).find(x => !x.vu && x.code === ligne);
      if (e) e.vu = true; else manques.push(`${rel} : ${ligne}`);
    }
  }
  for (const [f, l] of restantes) for (const e of l) if (!e.vu) perimees.push(`${f} : ${e.code}`);
  assert.deepEqual(manques, [], `Commande fermée sans raison visible : passer par Ferme.si(bouton, condition, "clé") (native/godot/ui/ferme.gd) ou motiver une exemption dans tests/boutons-fermes-exemptions.json.\n${manques.join('\n')}`);
  assert.deepEqual(perimees, [], `Exemptions qui ne correspondent plus à aucune ligne (à retirer de tests/boutons-fermes-exemptions.json) :\n${perimees.join('\n')}`);
});

test('Les clés passées au composant existent dans le vocabulaire commun', () => {
  const fautes = [];
  let appels = 0;
  for (const fichier of scripts(RACINE)) {
    const rel = path.relative(RACINE, fichier).replace(/\\/g, '/');
    if (rel === 'ui/ferme.gd') continue;
    for (const ligne of fs.readFileSync(fichier, 'utf8').split(/\r?\n/)) {
      if (ligne.trim().startsWith('#') || !/Ferme\.(si|etiquette|entete)\(/.test(ligne)) continue;
      appels++;
      const apres = ligne.slice(ligne.search(/Ferme\.(si|etiquette|entete)\(/));
      // Clés littérales en position d'argument : les lectures de données (get, has, meta, crochets, commandes envoyées)
      // ne sont pas des clés du vocabulaire. Le dernier argument « detail » (nom accessible) reste libre.
      for (const m of apres.matchAll(/(.{0,12})"([a-z][a-z_0-9]*)"(?!\s*:)/g)) {
        if (/(get|has|get_meta|has_meta|_send|send|call|emit|contains|begins_with|ends_with|_command|command)\(\s*$|[\[:]\s*$|[=!]=\s*$|\bin\s+$/.test(m[1])) continue;
        if (!(m[2] in table)) fautes.push(`${rel} : clé « ${m[2]} » absente de MOTS (native/godot/ui/ferme.gd)`);
      }
    }
  }
  assert.ok(appels >= 20, `le composant est branché (${appels} appels)`);
  assert.deepEqual(fautes, [], fautes.join('\n'));
});

test('Le composant garde ses garanties : cadenas, mot, 12 px au moins, pas de bulle', () => {
  const code = fs.readFileSync(path.join(RACINE, 'ui/ferme.gd'), 'utf8');
  assert.match(code, /icon_texture\("lock"/, 'cadenas maison');
  assert.match(code, /static func corps\(grand: bool = false\) -> int:\n\treturn maxi\(14, [^\n]+\) if grand else maxi\(1[2-9], /, 'plancher de 12 px réels');
  assert.match(code, /bouton\.tooltip_text = ""/, 'aucune bulle sur une commande fermée');
  assert.doesNotMatch(code, /tooltip_text = (?!"")/, 'le composant ne pose jamais de bulle');
});

// Fichier → nombre de raisons écrites (Ferme.si, Ferme.etiquette, Ferme.entete).
function raisons() {
  const n = {};
  for (const fichier of scripts(RACINE)) {
    const rel = path.relative(RACINE, fichier).replace(/\\/g, '/');
    if (rel === 'ui/ferme.gd') continue;
    let total = 0;
    for (const ligne of fs.readFileSync(fichier, 'utf8').split(/\r?\n/)) {
      if (!ligne.trim().startsWith('#')) total += (ligne.match(/Ferme\w*\.(si|etiquette|entete)\(/g) || []).length;
    }
    if (total) n[rel] = total;
  }
  return n;
}

test('Aucune raison écrite ne disparaît (nombre par fichier)', () => {
  const tenu = JSON.parse(fs.readFileSync(path.join(__dirname, 'boutons-fermes-raisons.json'), 'utf8'));
  const vu = raisons();
  const pertes = Object.entries(tenu).filter(([f, n]) => (vu[f] || 0) < n).map(([f, n]) => `${f} : ${vu[f] || 0} au lieu de ${n}`);
  assert.deepEqual(pertes, [], `Une raison de fermeture a disparu ; si c'est voulu (commande supprimée), baisser tests/boutons-fermes-raisons.json.\n${pertes.join('\n')}`);
  const nouveaux = Object.entries(vu).filter(([f, n]) => n > (tenu[f] || 0)).map(([f, n]) => `${f} : ${n}`);
  assert.deepEqual(nouveaux, [], `Nouvelles raisons à inscrire dans tests/boutons-fermes-raisons.json.\n${nouveaux.join('\n')}`);
});

test('Une pilule fermable porte sa raison', () => {
  // Pilules dont la raison est écrite une fois pour le groupe (Ferme.entete) ou dont la fabrique n'est plus appelée.
  const pilules = {
    'ui/support_view.gd': ['suivi', 'progressif', 'complet'],
    'ui/strategy_view.gd': ['return'],
  };
  const manques = [];
  for (const fichier of scripts(RACINE)) {
    const rel = path.relative(RACINE, fichier).replace(/\\/g, '/');
    const lignes = fs.readFileSync(fichier, 'utf8').split(/\r?\n/);
    lignes.forEach((ligne, i) => {
      if (!ligne.includes('Tuile.pilule(') || ligne.includes(', true, "", ')) return;
      const nom = (ligne.match(/(\w+)\s*:?=\s*Tuile\.pilule/) || [null, 'return'])[1];
      if ((pilules[rel] || []).includes(nom)) return;
      if (!lignes.slice(i + 1, i + 9).some(l => l.includes(`Ferme.si(${nom},`))) manques.push(`${rel} : ${ligne.trim().slice(0, 90)}`);
    });
  }
  assert.deepEqual(manques, [], `Pilule fermable sans raison : ajouter Ferme.si juste après.\n${manques.join('\n')}`);
});
