'use strict';
// node mes/ecran.cjs <racine> <export.json> <clics> <sortie>
const { spawnSync } = require('node:child_process'), fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const [racine, imp, clics, sortie] = process.argv.slice(2), R = path.resolve(racine), d = fs.mkdtempSync(path.join(os.tmpdir(), 'rl27-ecr-'));
const r = spawnSync(process.env.CD_GODOT_EXECUTABLE, ['--headless', '--audio-driver', 'Dummy', '--path', R + '/native/godot', '--script', path.join(__dirname, 'ecran.gd')], { stdio: 'inherit', timeout: 1500000, env: { ...process.env, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '7', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '0', CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_DATA_DIR: d + '/PrototypeGodot', CD_MES_IMPORT: imp === 'neuf' ? 'neuf' : path.resolve(imp), CD_MES_CLICS: clics, CD_MES_SORTIE: path.resolve(sortie) } });
fs.rmSync(d, { recursive: true, force: true }); process.exit(r.status ?? 1);
