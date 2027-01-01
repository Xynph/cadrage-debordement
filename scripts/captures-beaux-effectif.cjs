'use strict';
// Outil jetable (branche -cap) : Suivi, Tireurs, Rotation, Vestiaire en trois tailles. CD_BE_OUTPUT=<dossier>.
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const { spawnSync } = require('node:child_process');
const godot = process.env.CD_GODOT_EXECUTABLE || process.env.CD_GODOT_EXE;
const sortie = path.resolve(process.env.CD_BE_OUTPUT);
fs.mkdirSync(sortie, { recursive: true });
const profil = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-be-')), textes = fs.mkdtempSync(path.join(os.tmpdir(), 'cd-be-t-'));
const prepare = `
const fs=require('node:fs');const {createBridge}=require('./native/engine/worker.cjs');const {signerExport}=require('./tests/helpers/signature-export.cjs');
const {settleClubMeetings}=require('./tests/helpers/club-meetings.cjs');const {jusquAuMatch}=require('./tests/helpers/carriere-monde.cjs');
const b=createBridge({dataDir:process.argv[1],seed:410,now:1700000000000,dailyCalendar:true,mandatoryPress:true,internationalCareer:true,matchHighlights:'dynamique',testVm:true});
let n=0;const req=(command,payload={})=>{const r=b.handle({id:++n,command,payload});if(!r.ok)throw Error(command+' : '+r.error);return r.model;};
let m=jusquAuMatch({call:req,regler:x=>settleClubMeetings(x,req)},settleClubMeetings(req('new_career',{mode:'world-champ',club:29}),req));
const t=req('export').meta.exportText;const d=JSON.parse(t),ps=d.state.clubs[29].players.filter(p=>p.fam<2||/ilier|alonneur/.test(p.pos));
console.log('premieres lignes',ps.map(p=>p.pos+' '+p.id).join(','));
ps[0].injury=3;ps[3].injury=1;[1,4,5].forEach((i,k)=>{if(ps[i]){ps[i].condition=52+k*6;if(ps[i].physicalLoad)ps[i].physicalLoad.fatigue=75-k*6;}});
signerExport(d,b.vm);fs.writeFileSync(process.argv[1]+'/saison.txt',JSON.stringify(d));b.close();`;
const avant = spawnSync(process.execPath, ['-e', prepare, textes], { cwd: path.resolve(__dirname, '..'), encoding: 'utf8', timeout: 1200000, maxBuffer: 1 << 26 });
console.log(avant.stdout.slice(-1500), avant.stderr.slice(-1500));
const r = spawnSync(godot, ['--rendering-method', 'gl_compatibility', '--windowed', '--resolution', '1920x1080', '--audio-driver', 'Dummy', '--max-fps', '120',
  '--path', path.resolve(__dirname, '../native/godot'), '--script', path.resolve(__dirname, 'captures-beaux-effectif.gd')],
  { env: { ...process.env, CD_NODE_EXECUTABLE: process.execPath, CD_GODOT_SELF_TEST: '0', CD_GODOT_SEED: '4242', CD_HARNAIS_COURRIER_LU: '1', CD_HARNAIS_FEUILLE_HISTORIQUE: '1',
    CD_HARNAIS_ACCUEIL_GABI: '0', CD_HARNAIS_PRESSE_ARRIVEE: '0', CD_GODOT_DATA_DIR: profil, CD_BE_OUTPUT: sortie, CD_BE_TEXTES: textes }, encoding: 'utf8', timeout: 2400000, maxBuffer: 1 << 28 });
const journal = (r.stdout || '') + (r.stderr || '');
console.log(journal.split('\n').filter(l => /^BE|ERROR|Parse Error|^\s+at: |GDScript/.test(l)).slice(0, 200).join('\n'));
process.exit(/BE : [1-9]\d* captures/.test(journal) && !/SCRIPT ERROR|Parse Error/.test(journal) ? 0 : 1);
