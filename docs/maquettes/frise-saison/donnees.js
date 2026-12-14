/* Données factices communes aux trois maquettes (mi-saison : 14 journées jouées, J15 à venir). */
const SKIP=["2026-10-18","2026-11-15","2026-11-22","2026-12-27","2027-01-03","2027-02-07","2027-02-14","2027-03-21","2027-03-28"];
const ADV=["ROC","BER","VAN","TRC","PAU","BAY","CFV","LYC","MGX","CTR","NCX","ANG","BRI","LIM"];
const RES=["V27-14","V31-20","N18-18","V24-9","D12-19","V33-17","V28-15","V22-16","N20-20","D10-21","V35-12","V26-13","V30-24","D14-17"];
const iso=d=>d.toISOString().slice(0,10),fr=d=>d.toISOString().slice(8,10)+"/"+d.toISOString().slice(5,7);
const J=[];let d=new Date("2026-09-06T12:00:00Z");
while(J.length<26){if(!SKIP.includes(iso(d))){const n=J.length+1,i=n-1;
 J.push({n,date:new Date(d),adv:ADV[(i*5+3)%14],dom:n%2===0,res:i<14?RES[i][0]:null,score:i<14?RES[i].slice(1).replace("-","–"):null});}
 d=new Date(d.getTime()+7*864e5);}
const PH=[{k:"Barrages",date:new Date("2027-05-22T12:00:00Z")},{k:"Demi-finales",date:new Date("2027-06-05T12:00:00Z")},{k:"Finale",date:new Date("2027-06-19T12:00:00Z")}];
const MERCATOS=[{k:"Mercato d’hiver",a:new Date("2027-01-04T12:00:00Z"),b:new Date("2027-01-31T12:00:00Z")},{k:"Mercato d’été",a:new Date("2027-06-22T12:00:00Z"),b:new Date("2027-07-15T12:00:00Z")}];
const SUIVANT=J.find(x=>!x.res),AUJ=new Date(SUIVANT.date.getTime()-2*864e5);
const FIN_CONTRATS=new Date("2027-07-01T12:00:00Z"),NB_CONTRATS=23;
/* mise à l'échelle de l'écran 1280×720 dans la fenêtre */
function ajuster(){const k=Math.min(innerWidth/1280,innerHeight/720),c=document.querySelector(".cadre");c.style.transform="scale("+k+")";}
addEventListener("resize",ajuster);addEventListener("DOMContentLoaded",ajuster);
