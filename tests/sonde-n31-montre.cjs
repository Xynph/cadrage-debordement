'use strict';
const {test}=require('node:test'),{spawn}=require('node:child_process'),path=require('node:path');const avant=require('./helpers/n31-avant.cjs');
test('sonde montre',async()=>{const A=avant(),B=path.resolve(__dirname,'..');
 await Promise.all([[A,'AVANT',0,8],[B,'APRES',0,8],[B,'APRES',10,8]].map(([r,n,d,k])=>new Promise((ok,ko)=>spawn(process.execPath,[path.join(__dirname,'helpers/n31-montre.cjs'),r,d,k,n],{stdio:'inherit'}).on('close',c=>c?ko(Error(n+c)):ok()))));});
