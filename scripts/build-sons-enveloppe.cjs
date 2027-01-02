'use strict';
// Sons de l'enveloppe de l'ancien coach (ui/immersive08/reception_enveloppe.gd) : cire, papier, petits « toc », plume.
// Synthèse déterministe écrite pour le jeu, sans enregistrement, échantillon tiers, service ni paquet.
// Papier froissé = des centaines de minuscules plis : chaque pli est un choc très bref sur une feuille qui résonne,
// beaucoup de faibles et quelques forts (loi de puissance), sur un léger frottement. Usage : node scripts/build-sons-enveloppe.cjs [--check]
const fs = require('node:fs'), path = require('node:path'), crypto = require('node:crypto');
const RATE = 44100, TAU = 2 * Math.PI, SORTIE = path.resolve(__dirname, '../native/godot/audio/assets/lettre');

const hasard = graine => { let s = graine >>> 0; return () => { s = (s + 0x6D2B79F5) >>> 0; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };
const piste = duree => new Float64Array(Math.round(duree * RATE));
const cloche = (x, a, b) => x <= 0 || x >= 1 ? 0 : Math.sin(Math.PI / 2 * Math.min(1, x / a)) ** 2 * Math.sin(Math.PI / 2 * Math.min(1, (1 - x) / b)) ** 2;
// Filtre du second ordre (formules usuelles) : 'bas', 'haut' ou 'bande'.
function filtrer(x, genre, f, q) {
  const w = TAU * f / RATE, c = Math.cos(w), a = Math.sin(w) / (2 * q), n = 1 + a;
  const [b0, b1, b2] = genre === 'bas' ? [(1 - c) / 2, 1 - c, (1 - c) / 2] : genre === 'haut' ? [(1 + c) / 2, -1 - c, (1 + c) / 2] : [a, 0, -a];
  const y = new Float64Array(x.length); let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < x.length; i++) { y[i] = (b0 * x[i] + b1 * x1 + b2 * x2 + 2 * c * y1 - (1 - a) * y2) / n; x2 = x1; x1 = x[i]; y2 = y1; y1 = y[i]; }
  return y;
}
const melanger = (vers, x, gain = 1, depuis = 0) => { const d = Math.round(depuis * RATE); for (let i = 0; i < x.length && i + d < vers.length; i++) vers[i + d] += x[i] * gain; return vers; };
// Choc : bruit bref et quelques résonances amorties. modes : [fréquence, amortissement (s), part].
function choc(x, quand, force, modes, souffle, r) {
  const d = Math.round(quand * RATE), phases = modes.map(() => r() * TAU), long = Math.round(RATE * Math.max(souffle * 6, ...modes.map(m => m[1] * 7)));
  for (let i = 0; i < long && i + d < x.length; i++) {
    if (i + d < 0) continue;
    const t = i / RATE, attaque = Math.min(1, t / 0.0004); let v = (r() * 2 - 1) * Math.exp(-t / souffle) * 0.7;
    modes.forEach(([f, a, p], k) => { v += Math.sin(TAU * f * t + phases[k]) * Math.exp(-t / a) * p; });
    x[i + d] += v * force * attaque;
  }
}
// Plis du papier : `densite(t)` en plis par seconde.
function plis(duree, densite, r, { bas = 1400, haut = 8200, fort = 1.25 } = {}) {
  const x = piste(duree), pas = 0.0005;
  for (let t = 0; t < duree; t += pas) {
    if (r() >= densite(t / duree) * pas) continue;
    const force = Math.min(1, 0.085 * Math.pow(1 - r() * 0.998, -1 / fort)), f = bas * Math.pow(haut / bas, r());
    choc(x, t, force, [[f, 0.0007 + r() * 0.0022, 0.8], [f * (1.5 + r() * 0.5), 0.0006 + r() * 0.001, 0.35]], 0.0005 + r() * 0.0012, r);
  }
  return x;
}
// Frottement de feuille : bruit dans une bande, qui « vit » au rythme des fibres.
function frottement(duree, enveloppe, r, bande = [1800, 6500], vie = 55) {
  const x = piste(duree); let v = 0, cible = 0, prochain = 0;
  for (let i = 0; i < x.length; i++) {
    if (i >= prochain) { cible = 0.55 + 0.9 * r() * r(); prochain = i + RATE / (vie * (0.6 + 0.8 * r())); }
    v += (cible - v) * 0.004;
    x[i] = (r() * 2 - 1) * v * enveloppe(i / x.length);
  }
  return filtrer(filtrer(x, 'haut', bande[0], 0.7), 'bas', bande[1], 0.6);
}
// La feuille qui claque mollement dans l'air.
const souffle = (duree, enveloppe, r, f = 420) => { const x = piste(duree); for (let i = 0; i < x.length; i++) x[i] = (r() * 2 - 1) * enveloppe(i / x.length); return filtrer(filtrer(x, 'bande', f, 0.8), 'bas', 1400, 0.7); };
// Le tiroir et le bureau autour : quelques retours très courts, sourds.
function piece(x, r, part = 0.16) {
  const sourd = filtrer(x, 'bas', 2600, 0.7), y = Float64Array.from(x);
  for (const [ms, g] of [[5.3, 1], [9.1, 0.8], [14.7, 0.62], [22.9, 0.42], [34.1, 0.25]]) melanger(y, sourd, g * part * (r() < 0.5 ? -1 : 1), ms / 1000);
  return y;
}
// Couche ramenée à sa crête (ou à son niveau moyen pour un bruit continu) : les dosages ci-dessous sont comparables.
const niveau = (x, moyen = false) => { let m = 0, c = 0; for (const v of x) { m += v * v; c = Math.max(c, Math.abs(v)); } const g = 1 / Math.max(1e-9, moyen ? Math.sqrt(m / x.length) : c); return x.map(v => v * g); };
const couches = (...l) => { const x = new Float64Array(l[0][0].length); for (const [y, g, moyen] of l) melanger(x, niveau(y, moyen), g); return x; };
const SONS = {
  // La cire cède : un craquement en grappe, deux éclats qui suivent, des miettes.
  'cachet.wav': { crete: 0.26, faire(r) {
    const x = piste(0.40);
    choc(x, 0.012, 0.22, [[2100, 0.0022, 0.5], [3900, 0.0012, 0.3]], 0.0012, r);
    for (const [q, f] of [[0.041, 0.45], [0.050, 0.8], [0.054, 0.55], [0.063, 0.65], [0.078, 0.42], [0.104, 0.30], [0.139, 0.24]])
      choc(x, q, f, [[310 + 60 * r(), 0.011, 0.5], [900 + 500 * r(), 0.0052, 0.7], [2000 + 700 * r(), 0.0032, 0.55], [3900 + 600 * r(), 0.0016, 0.3]], 0.0022, r);
    for (let k = 0; k < 26; k++) choc(x, 0.07 + 0.27 * r() * r(), 0.03 + 0.14 * r() * r(), [[1900 + 3200 * r(), 0.0016, 0.7]], 0.0009, r);
    return piece(filtrer(x, 'bas', 7000, 0.7), r, 0.24);
  } },
  // Le rabat se lève : papier épais, des plis francs et espacés, un souffle.
  'rabat.wav': { crete: 0.15, faire(r) {
    return piece(couches([plis(0.70, t => 120 * cloche(t / 0.9, 0.3, 0.6) + 240 * cloche((t - 0.02) / 0.20, 0.3, 0.6) + 150 * cloche((t - 0.5) / 0.3, 0.4, 0.6), r, { bas: 700, haut: 4200, fort: 1.1 }), 1],
      [frottement(0.70, t => cloche(t, 0.45, 0.5), r, [900, 3600], 34), 0.035, true], [souffle(0.70, t => cloche((t - 0.2) / 0.7, 0.35, 0.6), r, 380), 0.07, true]), r, 0.2);
  } },
  // La lettre glisse hors de l'enveloppe : papier contre papier, plus vite au milieu, et le bord qui se libère.
  'glisse.wav': { crete: 0.15, faire(r) {
    const e = t => cloche(t, 0.48, 0.40), x = couches([frottement(0.56, e, r, [900, 4300], 85), 0.16, true], [plis(0.56, t => 240 * e(t), r, { bas: 1100, haut: 5600, fort: 1.3 }), 0.9], [souffle(0.56, e, r, 480), 0.07, true]);
    choc(x, 0.478, 0.45, [[520, 0.008, 0.6], [1250, 0.004, 0.4]], 0.0026, r);
    return piece(x, r, 0.2);
  } },
  // Elle se déplie : deux plis qui s'ouvrent l'un après l'autre, puis la feuille s'aplatit.
  'deplie.wav': { crete: 0.24, faire(r) {
    return piece(couches([plis(0.86, t => 400 * cloche(t / 0.42, 0.2, 0.7) + 540 * cloche((t - 0.26) / 0.42, 0.2, 0.65) + 90 * cloche((t - 0.6) / 0.38, 0.2, 0.8), r, { bas: 800, haut: 6200, fort: 1.0 }), 1],
      [frottement(0.86, t => cloche(t, 0.2, 0.55), r, [1000, 4600], 48), 0.022, true],
      [souffle(0.86, t => cloche((t - 0.06) / 0.32, 0.3, 0.6) + 1.3 * cloche((t - 0.36) / 0.34, 0.25, 0.65), r, 430), 0.06, true]), r, 0.2);
  } },
  // La plume : petits traits inégaux, une pause entre deux mots, puis le long trait sous le nom.
  'plume.wav': { crete: 0.07, faire(r) {
    const x = piste(0.66); let t = 0.01;
    for (let k = 0; k < 7; k++) {
      const long = 0.034 + 0.034 * r(), fort = 0.45 + 0.55 * r();
      melanger(x, frottement(long, u => cloche(u, 0.3, 0.45), r, [1500 + 500 * r(), 4600], 190), fort, t);
      choc(x, t + 0.001, 0.07 * fort, [[1200 + 500 * r(), 0.002, 0.6]], 0.0012, r);
      t += long + (k === 3 ? 0.054 : 0.010 + 0.016 * r());
    }
    melanger(x, frottement(0.15, u => cloche(u, 0.18, 0.55), r, [1400, 4200], 130), 0.8, 0.485);
    return piece(x, r, 0.10);
  } },
};
// Photo, billet, vue du stade : le carton touche le bois, un « toc » étouffé, chacun à sa hauteur.
[[285, 1.0], [330, 0.8], [250, 1.0]].forEach(([f, poids], k) => {
  SONS['pose-' + (k + 1) + '.wav'] = { crete: 0.19 * poids, faire(r) {
    const x = piste(0.20);
    choc(x, 0.014, 0.9, [[f, 0.011, 0.8], [f * 1.87, 0.0075, 0.5], [f * 3.3, 0.0042, 0.3], [f * 5.9, 0.002, 0.12]], 0.0040, r);
    choc(x, 0.024, 0.22, [[f * 1.3, 0.007, 0.6]], 0.0050, r);
    melanger(x, niveau(plis(0.05, () => 220, r, { bas: 900, haut: 3600, fort: 1.3 })), 0.16, 0.008);
    return piece(filtrer(x, 'bas', 2400, 0.6), r, 0.24);
  } };
});

function wav(x, crete) {
  const y = filtrer(x, 'haut', 90, 0.7), n = y.length, bord = Math.round(0.003 * RATE), queue = Math.round(0.02 * RATE); let max = 0;
  for (let i = 0; i < n; i++) { y[i] *= Math.min(1, i / bord) * Math.min(1, (n - 1 - i) / queue); max = Math.max(max, Math.abs(y[i])); }
  const b = Buffer.alloc(44 + n * 2); b.write('RIFF'); b.writeUInt32LE(36 + n * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
  b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) b.writeInt16LE(Math.round(y[i] / max * crete * 32767), 44 + i * 2);
  return b;
}
const fabriquer = () => Object.fromEntries(Object.entries(SONS).map(([nom, s], k) => [nom, wav(s.faire(hasard(20270102 + k * 7919)), s.crete)]));
const sha = d => crypto.createHash('sha256').update(d).digest('hex');
const manifeste = sons => ({ version: 1, origine: 'Synthèse originale écrite pour le jeu (02/01/2027)', script: 'scripts/build-sons-enveloppe.cjs', enregistrements: false, tiers: false, licence: 'Original du projet, sans attribution',
  sons: Object.entries(sons).map(([fichier, d]) => ({ fichier, duree: +((d.length - 44) / 2 / RATE).toFixed(3), sha256: sha(d) })) });
function ecrire(verifier = false) {
  const sons = fabriquer(), tout = { ...sons, 'manifest.json': Buffer.from(JSON.stringify(manifeste(sons), null, 2) + '\n') };
  if (!verifier) fs.mkdirSync(SORTIE, { recursive: true });
  for (const [nom, d] of Object.entries(tout)) { const f = path.join(SORTIE, nom); if (!verifier) fs.writeFileSync(f, d); else if (!fs.existsSync(f) || !fs.readFileSync(f).equals(d)) throw new Error('Son à régénérer : ' + f); }
  return Object.keys(sons);
}
module.exports = { fabriquer, ecrire, RATE, SORTIE };
if (require.main === module) console.log(ecrire(process.argv.includes('--check')).length + ' sons');
