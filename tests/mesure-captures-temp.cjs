'use strict';
const {spawnSync}=require('node:child_process'),fs=require('node:fs'),R=process.env.RUNNER_TEMP+'/resultats/captures/variete';fs.mkdirSync(R,{recursive:true});
const run=(n,a,env)=>{const r=spawnSync(process.execPath,a,{encoding:'utf8',timeout:600000,env:{...process.env,...env}});console.log('== '+n,r.status,((r.stdout||'')+(r.stderr||'')).slice(-900));};
const H={CD_HARNAIS_COURRIER_LU:'1',CD_HARNAIS_FEUILLE_HISTORIQUE:'1',CD_HARNAIS_PRESSE_ARRIVEE:'0'};
for(const t of ['720','1080']){fs.mkdirSync(R+'/ecrans-'+t,{recursive:true});run('ecrans '+t,['scripts/captures-ecrans.cjs'],{...H,CD_ECRANS_TAILLE:t,CD_ECRANS_VUES:'avant-match,bureau',CD_ECRANS_OUTPUT:R+'/ecrans-'+t});}
fs.mkdirSync(R+'/soir',{recursive:true});run('soir',['tests/godot-ce-soir.cjs'],{...H,CD_CESOIR_CAPTURES:R+'/soir'});
fs.mkdirSync(R+'/vest',{recursive:true});run('vest',['tests/godot-contextual.cjs'],{CD_CONTEXTUAL_GRAPHICS:'1',CD_CONTEXTUAL_ONLY:'ui',CD_CONTEXTUAL_ARTIFACTS:R+'/vest/art',CD_VESTIAIRE_OUTPUT:R+'/vest'});
