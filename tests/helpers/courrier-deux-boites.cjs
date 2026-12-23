'use strict';
const DATA = require('../../native/engine/club-mail.json');
// Courrier du jour reçu par deux boîtes tenues à part, dans le même monde : `avec` la limite par jour (carrière commencée avant),
// `sans` (S.courrierSansLimite, version 2 des carrières nouvelles). Recevoir un courrier ne change rien au monde : seule la règle distingue les deux boîtes. La carrière
// reprend ensuite sa propre boîte, sa mémoire du club et son marqueur. À appeler chaque jour, le jour venu : rend null si le jour
// est déjà passé dans les boîtes, sinon { jour, rencontre, avec: [{ type, cles }], sans: [...] } (rencontre : identifiant du match du manager ce jour-là, ou null).
// `pleine: true` ajoute pleine : ce que la boîte `sans` reçoit le même jour si chaque catégorie a déjà atteint son plafond de la semaine.
// `monde: true` ajoute ecartsMonde (clés de la carrière, hors boîte et marqueur, qui diffèrent après les deux réceptions) et memeGraine : plus lent.
// Un type par catégorie (de préférence sans décision), en autant d'exemplaires que son plafond de la semaine.
const REMPLISSAGE = Object.entries(DATA.types).sort((a, b) => (a[1].reponses || []).length - (b[1].reponses || []).length)
  .filter(([, t], i, l) => l.findIndex(x => x[1].categorie === t.categorie) === i).map(([type, t]) => [type, DATA.cadence.semaine[t.categorie] ?? 2]);

function recevoirDeuxBoites(jeu, jour, { monde = false, pleine = false } = {}) {
  const graine = monde ? jeu.bridge.vm.seed() : null;
  const r = JSON.parse(jeu.bridge.vm.run(`(()=>{
    const d=${JSON.stringify(jour)},boites=globalThis.boitesDuTest??={};if(boites.jour===d)return 'null';boites.jour=d;
    const boite=S.clubMail,memoire=S.memoireClub,marque=S.courrierSansLimite,copie=x=>x===undefined?undefined:JSON.parse(JSON.stringify(x)),
      poser=(cle,v)=>{if(v===undefined)delete S[cle];else S[cle]=v;},mondes=[],
      out={jour:d,rencontre:(S.worldMode?.fixtures||[]).find(f=>f.date===d&&(f.homeId===S.club||f.awayId===S.club))?.id??null};
    if(${pleine}&&boites.sans){
      const b=boites.pleine=copie(boites.sans),j=new Date(d+'T00:00:00Z');j.setUTCDate(j.getUTCDate()-(j.getUTCDay()+6)%7);
      for(const [type,n] of ${JSON.stringify(REMPLISSAGE)})for(let i=0;i<n;i++)b.mails.push({id:'mail-'+(++b.seq),type,date:j.toISOString().slice(0,10),f:0,vars:{},player:null,status:'lu',choice:null});
    }
    try{for(const nom of ['avec','sans',...(${pleine}?['pleine']:[])]){
      poser('clubMail',boites[nom]);poser('memoireClub',copie(memoire));poser('courrierSansLimite',nom==='avec'?undefined:{version:2});
      const dernier=S.clubMail?.seq??0;nativeSystems.domain('clubMail').recevoir(S,d);boites[nom]=S.clubMail;
      const cles=Object.keys(S.clubMail.sent).filter(k=>S.clubMail.sent[k]===d);
      out[nom]=S.clubMail.mails.filter(m=>Number(m.id.slice(5))>dernier).map(m=>({type:m.type,cles:cles.filter(k=>k.startsWith(m.type+':'))}));
      if(${monde})mondes.push(Object.fromEntries(Object.keys(S).filter(k=>k!=='clubMail'&&k!=='courrierSansLimite').map(k=>[k,JSON.stringify(S[k])])));
    }}finally{poser('clubMail',boite);poser('memoireClub',memoire);poser('courrierSansLimite',marque);}
    if(${monde})out.ecartsMonde=Object.keys({...mondes[0],...mondes[1]}).filter(k=>mondes[0][k]!==mondes[1][k]);
    return JSON.stringify(out);})()`));
  if (r && monde) r.memeGraine = jeu.bridge.vm.seed() === graine;
  return r;
}
module.exports = { recevoirDeuxBoites };
