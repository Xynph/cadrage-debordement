'use strict';
const {test}=require('node:test'),{spawn}=require('node:child_process'),path=require('node:path');const avant=require('./helpers/n31-avant.cjs');
test('sonde montre',async()=>{const A=avant(),B=path.resolve(__dirname,'..');
 await Promise.all([[A,'AVANT'],[B,'APRES']].map(([r,n])=>new Promise((ok,ko)=>spawn(process.execPath,[path.join(__dirname,'helpers/n31-montre.cjs'),r,'40',n],{stdio:'inherit'}).on('close',c=>c?ko(Error(n+c)):ok()))));});
