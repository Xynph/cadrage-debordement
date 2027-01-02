'use strict';
// Première heure d'un nouveau joueur (capture, branche -cap). CD_HEURE_OUTPUT=<dossier> ; CD_HEURE_CLUB=pauvre|riche.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawn } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const profil = process.env.CD_HEURE_CLUB || 'pauvre';
const sortie = path.resolve(process.env.CD_HEURE_OUTPUT || 'temp/heure', profil);
fs.mkdirSync(sortie, { recursive: true });
const data = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-heure-'));
const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_DATA_DIR: data,
  CD_GODOT_INTRO: '1', CD_HARNAIS_ACCUEIL_GABI: '1', CD_HEURE_OUTPUT: sortie, CD_HEURE_CLUB: profil };
for (const k of Object.keys(env)) if (/^CD_HARNAIS_(COURRIER|FEUILLE|NEGO|PRESSE|POSTE)/.test(k)) delete env[k];
const child = spawn(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '30',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'premiere-heure.gd')], { env });
const journal = fs.createWriteStream(path.join(sortie, 'godot.log'));
let fin = false;
const lire = d => { const s = d.toString(); journal.write(s); process.stdout.write(s.split('\n').filter(l => /^HEURE[ -](?!B )|ERROR|WARNING/.test(l)).map(l => l.slice(0, 300) + '\n').join('')); if (s.includes('HEURE-FIN')) fin = true; };
child.stdout.on('data', lire); child.stderr.on('data', lire);
const limite = setTimeout(() => child.kill('SIGKILL'), 52 * 60000);
child.on('close', () => { clearTimeout(limite); journal.end(() => { const zlib = require('node:zlib'); for (const f of ['etapes.json', 'godot.log']) { const p = path.join(sortie, f); if (fs.existsSync(p)) { fs.writeFileSync(p + '.gz', zlib.gzipSync(fs.readFileSync(p))); fs.rmSync(p); } } process.exit(fin ? 0 : 1); }); });
