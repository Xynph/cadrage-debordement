'use strict';
// Identifiants libres d'un texte JavaScript, sans dépendance (aucun analyseur dans le dépôt) : découpage en lexèmes,
// puis liste des noms qui ne sont déclarés nulle part dans le texte (variable, fonction, paramètre, motif de
// déstructuration). Approximation volontaire : la portée n'est pas suivie, un nom déclaré quelque part compte comme lié
// partout. Sert à vérifier qu'une fonction injectée dans la VM ne lit que ses outils et des globaux de la VM.
const MOTS = new Set('break case catch class const continue debugger default delete do else export extends finally for function if import in instanceof let new of return super switch this throw try typeof var void while with yield async await null true false static get set'.split(' '));
function tokens(src) {
  const out = [], pile = [];
  let i = 0;
  const idStart = c => /[\p{L}_$]/u.test(c), idPart = c => /[\p{L}\p{N}_$]/u.test(c);
  const dernier = () => out[out.length - 1];
  function modele() { // lit un gabarit depuis i (après ` ou }) ; renvoie quand ` fermant ou ${
    while (i < src.length) {
      const c = src[i];
      if (c === '\\') { i += 2; continue; }
      if (c === '`') { i++; return; }
      if (c === '$' && src[i + 1] === '{') { i += 2; pile.push('tpl'); out.push({ t: 'p', v: '${' }); return; }
      i++;
    }
  }
  while (i < src.length) {
    const c = src[i];
    if (/\s/.test(c)) { i++; continue; }
    if (c === '/' && src[i + 1] === '/') { while (i < src.length && src[i] !== '\n') i++; continue; }
    if (c === '/' && src[i + 1] === '*') { i = src.indexOf('*/', i + 2) + 2; continue; }
    if (c === '"' || c === "'") { const q = c; i++; while (src[i] !== q) { if (src[i] === '\\') i++; i++; } i++; out.push({ t: 's', v: '' }); continue; }
    if (c === '`') { i++; out.push({ t: 's', v: '' }); modele(); continue; }
    if (c === '/') {
      const d = dernier();
      const regex = !d || (d.t === 'p' && ![')', ']', '}'].includes(d.v)) || (d.t === 'id' && ['return', 'typeof', 'case', 'in', 'of', 'delete', 'void', 'throw'].includes(d.v));
      if (regex) { i++; let cl = false; while (i < src.length && (cl || src[i] !== '/')) { if (src[i] === '\\') i++; else if (src[i] === '[') cl = true; else if (src[i] === ']') cl = false; i++; } i++; while (idPart(src[i] || ' ')) i++; out.push({ t: 'r', v: '' }); continue; }
    }
    if (/[0-9]/.test(c) || (c === '.' && /[0-9]/.test(src[i + 1] || ''))) { while (/[0-9a-zA-Z_.]/.test(src[i] || ' ')) i++; out.push({ t: 'n', v: '' }); continue; }
    if (idStart(c)) { let j = i; while (j < src.length && idPart(src[j])) j++; out.push({ t: 'id', v: src.slice(i, j) }); i = j; continue; }
    if (c === '{') { pile.push('b'); out.push({ t: 'p', v: '{' }); i++; continue; }
    if (c === '}') { const p = pile.pop(); i++; if (p === 'tpl') { out.push({ t: 'p', v: '}tpl' }); modele(); } else out.push({ t: 'p', v: '}' }); continue; }
    const m = /^(\?\.|\.\.\.|=>|===|!==|\*\*=|>>>|<<=|>>=|&&=|\|\|=|\?\?=|==|!=|<=|>=|&&|\|\||\?\?|\+\+|--|\+=|-=|\*=|\/=|%=|&=|\|=|\^=|<<|>>|\*\*)/.exec(src.slice(i, i + 4));
    if (m) { out.push({ t: 'p', v: m[1] }); i += m[1].length; continue; }
    out.push({ t: 'p', v: c }); i++;
  }
  if (pile.length) throw Error('accolades déséquilibrées');
  return out;
}
const OUV = { '(': ')', '[': ']', '{': '}', '${': '}tpl' }, FERM = new Set([')', ']', '}', '}tpl']);
function fermant(tk, i) { // index du fermant de tk[i]
  let d = 0;
  for (let j = i; j < tk.length; j++) { const v = tk[j].t === 'p' ? tk[j].v : null; if (v && OUV[v]) d++; else if (v && FERM.has(v)) { d--; if (d === 0) return j; } }
  throw Error('fermant introuvable');
}
// Liens introduits par un motif (paramètre ou déclaration) entre a et b (exclus) : ids qui ne sont ni clés ni valeurs par défaut.
function motif(tk, a, b, decl) {
  let j = a;
  while (j < b) {
    const x = tk[j];
    if (x.t === 'p' && x.v === '=') { // valeur par défaut : saute jusqu'à la virgule du même niveau
      let d = 0;
      for (j++; j < b; j++) { const v = tk[j].t === 'p' ? tk[j].v : null; if (v && OUV[v]) d++; else if (v && FERM.has(v)) { if (d === 0) break; d--; } else if (v === ',' && d === 0) break; }
      continue;
    }
    if (x.t === 'id' && !MOTS.has(x.v)) { const suiv = tk[j + 1]; if (!(suiv && suiv.t === 'p' && suiv.v === ':')) decl.add(x.v); }
    j++;
  }
}
function libres(src) {
  const tk = tokens(src), decl = new Set(), cles = new Set();
  for (let i = 0; i < tk.length; i++) {
    const x = tk[i];
    if (x.t === 'id' && (x.v === 'const' || x.v === 'let' || x.v === 'var')) {
      let d = 0, debut = i + 1, j = i + 1;
      for (; j < tk.length; j++) {
        const v = tk[j].t === 'p' ? tk[j].v : (tk[j].t === 'id' ? tk[j].v : null);
        if (tk[j].t === 'p' && OUV[v]) d++; else if (tk[j].t === 'p' && FERM.has(v)) { if (d === 0) break; d--; }
        else if (d === 0 && (v === ';' || ((v === 'of' || v === 'in') && tk[j].t === 'id'))) break;
        else if (d === 0 && v === ',' && tk[j].t === 'p') { /* nouveau déclarateur */ }
      }
      // découpe en déclarateurs au niveau 0 ; le motif est avant le « = » de niveau 0
      let k = debut; d = 0; let motifDebut = debut, enInit = false;
      for (let q = debut; q <= j; q++) {
        const t = q < j ? tk[q] : null, v = t && t.t === 'p' ? t.v : null;
        if (!t || (v === ',' && d === 0)) { if (!enInit) motif(tk, motifDebut, q, decl); motifDebut = q + 1; enInit = false; continue; }
        if (v && OUV[v]) d++; else if (v && FERM.has(v)) d--;
        else if (v === '=' && d === 0 && !enInit) { motif(tk, motifDebut, q, decl); enInit = true; }
      }
    } else if (x.t === 'id' && x.v === 'function') {
      let j = i + 1;
      if (tk[j].t === 'p' && tk[j].v === '*') j++;
      if (tk[j].t === 'id') { decl.add(tk[j].v); j++; }
      motif(tk, j + 1, fermant(tk, j), decl);
    } else if (x.t === 'id' && x.v === 'catch' && tk[i + 1].v === '(') {
      motif(tk, i + 2, fermant(tk, i + 1), decl);
    } else if (x.t === 'p' && x.v === '=>') {
      const p = tk[i - 1];
      if (p.t === 'id') decl.add(p.v);
      else if (p.v === ')') { let d = 0, j = i - 1; for (; j >= 0; j--) { if (tk[j].v === ')') d++; else if (tk[j].v === '(') { d--; if (d === 0) break; } } motif(tk, j + 1, i - 1, decl); }
    }
  }
  const libre = new Set();
  for (let i = 0; i < tk.length; i++) {
    const x = tk[i];
    if (x.t !== 'id' || MOTS.has(x.v)) continue;
    const p = tk[i - 1], n = tk[i + 1];
    if (p && p.t === 'p' && (p.v === '.' || p.v === '?.')) continue;
    if (n && n.t === 'p' && n.v === ':' && p && p.t === 'p' && (p.v === '{' || p.v === ',')) { cles.add(x.v); continue; }
    if (!decl.has(x.v)) libre.add(x.v);
  }
  return { libre, decl, cles };
}
module.exports = { libres, tokens };
