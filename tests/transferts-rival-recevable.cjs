'use strict';
const assert = require('node:assert/strict');
const { ouvrir, creer } = require('./helpers/carriere-monde.cjs');

const jeu = ouvrir({ testVm: true, hebdomadaire: true });
try {
  creer(jeu);
  const run = jeu.bridge.vm.run;
  const lire = source => JSON.parse(run('JSON.stringify(' + source + ')'));
  const cas = lire(`(()=>{
    const im=nativeSystems.domain('interclubMarket');
    const dossiers=[];
    const etat=S.affairesTransferts={version:1,suivant:1,affaires:{}};
    const occupes=new Set([S.club]);
    const dejaEnJeu=new Set();
    for (const nom of ['sans-caisse','sans-place','masse','joueur-parti','possible']){
      const buyer=S.clubs.find(c=>!occupes.has(c.id)&&!dejaEnJeu.has(c.id)&&c.cash>=2000000&&
        calIAPeutAcheter(c,1800));
      if(!buyer)throw Error('Acheteur initialement recevable attendu');
      occupes.add(buyer.id);
      let dv=null;
      for (const seller of S.clubs){
        if(occupes.has(seller.id)||dejaEnJeu.has(seller.id))continue;
        for(const p of seller.players){
          const d=im.devisVendeur(p.id,seller.id);
          if(!d.releaseReason&&!d.clauseRequise&&d.fee>=10000&&d.salary<=100000&&calIAPeutAcheter(buyer,d.salary)){
            dv=d;break;
          }
        }
        if(dv)break;
      }
      if(!dv)throw Error('Vendeur et joueur éligibles attendus');
      const {seller,player}=dv, fee=dv.fee, salary=dv.salary;
      dejaEnJeu.add(seller.id);
      const id='a'+etat.suivant++, jour=venteJour();
      etat.affaires[id]={id,sens:'achat',playerId:player.id,clubId:seller.id,
        etape:2,statut:'a_traiter',ouverteJour:jour,echeanceJour:null,reponseJour:null,
        echanges:[{jour,de:'nous',kind:'offre',montant:fee,unite:'eur',verdict:'ok'}],
        propositions:{n:1,max:3},reaction:null,club:{demandeMin:null},agent:{demande:null},
        accord:null,nom:player.name,poste:player.pos,age:player.age,
        rival:{clubId:buyer.id,nom:buyer.name,etape:'club',statut:'en_lice',notre:fee,offre:fee,
          transfert:{fee,salary}}};
      if(nom==='sans-caisse')buyer.cash=fee-1;
      if(nom==='sans-place'){
        const capacite=professionalCapacity(buyer);
        const manque=capacite-buyer.players.length;
        if(manque>0){
          const donneur=S.clubs.find(c=>!occupes.has(c.id)&&!dejaEnJeu.has(c.id)&&c.players.length>manque);
          buyer.players.push(...donneur.players.splice(0,manque));
        }
        for(const p of buyer.players)p.contractEnd=S.season+1;
        if(calIASuivante(buyer).places>0)throw Error('Effectif rempli attendu');
      }
      if(nom==='masse'){
        for(const p of buyer.players)if(p.contractEnd>S.season)p.salary=100000;
        if(calIASuivante(buyer).places<=0||calIAPeutAcheter(buyer,salary))throw Error('Masse seule bloquante attendue');
      }
      if(nom==='joueur-parti')seller.players=seller.players.filter(p=>p.id!==player.id);
      dossiers.push({id,nom,playerId:player.id,acheteur:buyer.id,vendeur:seller.id,fee});
    }
    return dossiers;
  })()`);
  const resultats = cas.map(({ id, nom, playerId, acheteur, vendeur, fee }) => {
    const caisses = () => lire(`[S.clubs[${acheteur}].cash,S.clubs[${vendeur}].cash]`);
    const avant = caisses();
    const r = jeu.brut('affaire_abandonner', { id });
    if (nom === 'possible') assert.equal(r.ok, true, r.error);
    const affaire = r.model?.meta?.affaire ?? lire(`nativeSystems.domain('affairesTransferts').project().affaires.find(a=>a.id===${JSON.stringify(id)})`);
    const accord = lire(`calIAAccord(${JSON.stringify(playerId)})`);
    const apres = caisses();
    return { nom, gagne: affaire?.rival?.statut === 'gagne', accord: accord?.acheteurId === acheteur,
      caisses: apres.map((x, i) => x - avant[i]), fee };
  });
  assert.deepEqual(resultats.map(({ nom, gagne, accord, caisses }) => ({ nom, gagne, accord, caisses })),
    resultats.map(({ nom, fee }) => nom === 'possible'
      ? { nom, gagne: true, accord: true, caisses: [-fee, fee] }
      : { nom, gagne: false, accord: false, caisses: [0, 0] }),
    'le rival ne gagne qu’après validation de son transfert');
  console.log('Rival : trésorerie, place, masse et présence du joueur vérifiées avant la victoire.');
} finally {
  jeu.fermer();
}
