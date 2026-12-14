'use strict';
// Sonde jetable : inventaire des courriers depuis un point de reprise.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const M = require('../tests/helpers/carriere-monde.cjs');
const src = process.argv[2];
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-expl-'));
fs.cpSync(src, dir, { recursive: true });
fs.rmSync(path.join(dir, 'PrototypeGodot', 'profil.lock'), { force: true });
const jeu = M.ouvrir({ testVm: true, deferredCommits: true, mandatoryPress: false, dataDir: dir });
const vm = jeu.bridge.vm;
const m = jeu.call('snapshot');
const mails = JSON.parse(vm.run('JSON.stringify(S.clubMail.mails)'));
console.log('mails', mails.length, 'statuts', JSON.stringify(mails.reduce((a, x) => (a[x.status] = (a[x.status] || 0) + 1, a), {})));
console.log('clés mail', Object.keys(mails[0]).join(','));
const types = {}; for (const x of mails) types[x.type] = (types[x.type] || 0) + 1;
console.log('types', JSON.stringify(types));
// doublons: même type+joueur+date, même sujet
const k = {}; for (const x of mails) { const key = x.type + '|' + x.player + '|' + x.date; (k[key] = k[key] || []).push(x.id); }
console.log('doublons type/joueur/date', JSON.stringify(Object.entries(k).filter(([, v]) => v.length > 1)));
const cl = m.clubLife?.clubMail || m.clubMail || null;
console.log('modèle clubMail?', cl ? Object.keys(cl).join(',') : 'non', '| attente', cl?.attente);
const lm = (cl?.mails || []);
console.log('modèle mails', lm.length, 'champs', lm[0] ? Object.keys(lm[0]).join(',') : '');
const nouveaux = lm.filter(x => x.status === 'nouveau');
for (const x of nouveaux.slice(0, 12)) console.log(JSON.stringify({ id: x.id, type: x.type, date: x.date, sujet: x.sujet, nature: x.nature, arret: x.arret, rep: (x.reponses || []).map(r => r.id + (r.disponible ? '' : '(indispo:' + r.raison + ')')), ecran: x.ecran }));
// action sans réponses / sans corps
for (const x of lm) { if (x.nature === 'action' && !(x.reponses || []).length) console.log('ACTION SANS REPONSE', x.id, x.type, x.sujet); if (!x.corps && !x.texte) console.log('SANS CORPS', x.id, x.type, Object.keys(x).join(',')); }
console.log('date', m.meta.calendarToday);
jeu.fermer(); fs.rmSync(dir, { recursive: true, force: true });
