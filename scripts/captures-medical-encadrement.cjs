'use strict';
// Cellule médicale (vide, avec blessés, pleine, fermée) et Formation › Encadrement (avant et après activation, avec mentors)
// en 1280 × 720, 1440 × 900 et 1920 × 1080, avec les clics de ces pages. Outil à la demande : bash ci/en-ligne.sh --captures medical-encadrement
// CD_MEDENC_OUTPUT=<dossier>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
if (!godot) { console.error('SDK Godot requis : CD_GODOT_EXECUTABLE absent'); process.exit(2); }
const sortie = path.resolve(process.env.CD_MEDENC_OUTPUT || 'temp/captures-medical-encadrement');
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-captures-medenc-'));
const prepare = `
const fs=require('node:fs');const {createBridge}=require('./native/engine/worker.cjs');const {signerExport}=require('./tests/helpers/signature-export.cjs');
const {settleClubMeetings}=require('./tests/helpers/club-meetings.cjs');const {jusquAuMatch}=require('./tests/helpers/carriere-monde.cjs');
const b=createBridge({dataDir:process.argv[1],seed:410,now:1700000000000,dailyCalendar:true,mandatoryPress:true,internationalCareer:true,matchHighlights:'dynamique',testVm:true});
let n=0;const req=(command,payload={})=>{const r=b.handle({id:++n,command,payload});if(!r.ok)throw Error(command+' : '+r.error);return r.model;};
let m=jusquAuMatch({call:req,regler:x=>settleClubMeetings(x,req)},settleClubMeetings(req('new_career',{mode:'world-champ',club:29}),req));
fs.writeFileSync(process.argv[1]+'/sain.txt',m=req('export').meta.exportText);
const d=JSON.parse(m),p=d.state.clubs[29].players;p[25].injury=2;p[4].injury=6;p[12].injury=0;p[12].medicalV68={version:1,protocol:'standard',stage:'reprise'};
[1,2,8,17,20,30].forEach((i,k)=>{p[i].condition=58+k*5;if(p[i].physicalLoad)p[i].physicalLoad.fatigue=78-k*6;});signerExport(d,b.vm);fs.writeFileSync(process.argv[1]+'/blesses.txt',JSON.stringify(d));b.close();`;
const env = { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
  CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil, CD_MEDENC_OUTPUT: sortie };
const textes = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-medenc-textes-'));
const avant = spawnSync(process.execPath, ['-e', prepare, textes], { cwd: path.resolve(__dirname, '..'), encoding: 'utf8', timeout: 1200000, maxBuffer: 1 << 26 });
if (avant.status !== 0) { console.error(avant.stderr); process.exit(1); }
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-medical-encadrement.gd')],
  { env: { ...env, CD_MEDENC_TEXTES: textes }, encoding: 'utf8', windowsHide: true, timeout: 2100000, maxBuffer: 1 << 28 });
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^MEDENC|SCRIPT ERROR|Parse Error|^\s+at: /.test(l)).join('\n'));
for (const d of [profil, textes]) fs.rmSync(d, { recursive: true, force: true });
process.exit(!r.error && /MEDENC : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error|MEDENC-ALERTE/.test(journal) ? 0 : 1);
