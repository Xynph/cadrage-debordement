'use strict';
// Prévision de la saison semaine par semaine (Trésorerie, Stratégie · Finances) : estimation en lecture seule. Elle
// finit sur la prévision du budget corrigée des engagements, bouge quand un partenaire est signé et n'écrit rien.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {createBridge}=require('../native/engine/worker.cjs');
const {settleClubMeetings}=require('./helpers/club-meetings.cjs');
const root=fs.mkdtempSync(path.join(os.tmpdir(),'cd-prevision-'));let b,seq=0,m;
const call=(command,payload={})=>{const r=b.handle({id:++seq,command,payload});assert.ok(r.ok,command+' : '+r.error);const x=r.model||r.result||r;if(command!=='export'&&x.clubLife)m=x;return x;};
const vue=()=>m.clubLife.clubStrategy.finance;
const controle=f=>{
 const p=f.previsionSaison;assert.ok(p,'prévision présente');
 assert.equal(p.semaines.length,f.remainingWeeks,'un point par semaine restante');
 assert.equal(p.semaines.at(-1).cash,p.fin,'le dernier point est la fin prévue');
 assert.ok(p.semaines.every(s=>Number.isFinite(s.cash)),'soldes lisibles');
 assert.ok(Math.abs(p.entrees-p.sorties-(f.cash-p.depart))<=1,'entrées moins sorties = écart de la caisse sur la saison');
 assert.ok(p.rendezVous.every(r=>r.semaine>=1&&r.semaine<=f.remainingWeeks),'rendez-vous dans la saison');
 return p;
};
try{
 b=createBridge({dataDir:root,seed:31,now:1700000000000,testVm:true});settleClubMeetings(call('new_career',{mode:'world-champ',club:5}),call);
 const avant=controle(vue()),base=vue().baseForecast;
 assert.ok(avant.rendezVous.some(r=>r.type==='partenaire'),'partenaire à signer annoncé');
 assert.ok(avant.rendezVous.some(r=>r.type==='prime'),'prime de classement annoncée');
 assert.ok(avant.rendezVous.some(r=>r.type==='derby'),'derby à domicile annoncé');
 const sauvegarde=call('export').meta.exportText;call('snapshot');assert.equal(call('export').meta.exportText,sauvegarde,'lire n’écrit rien');
 assert.ok(!sauvegarde.includes('previsionSaison')&&!sauvegarde.includes('gainReception'),'rien dans la sauvegarde');
 call('club_sponsor_sign',{context:m.clubLife.clubStrategy.context,confirmed:true,key:'prudent'});
 const apres=controle(vue());
 assert.equal(apres.fin-avant.fin-(vue().baseForecast-base),9500*vue().remainingWeeks,'le partenaire signé compte chaque semaine');
 assert.equal(vue().finPrevue,apres.fin,'une seule fin de saison pour les écrans');
 assert.equal(vue().projection.forecast,apres.fin);
 assert.ok(!apres.rendezVous.some(r=>r.type==='partenaire'),'plus rien à signer');
 console.log('Prévision de la saison : OK (fin '+avant.fin+' → '+apres.fin+', '+apres.rendezVous.filter(r=>r.type==='derby').length+' derby(s)).');
}finally{try{b?.close?.();}catch(e){}fs.rmSync(root,{recursive:true,force:true});}
