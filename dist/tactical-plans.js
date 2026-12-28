'use strict';
// Fictional simulation policies. These coefficients are not rugby law or real-life odds.
const DEFENCES={equilibre:['Équilibrée','Un compromis entre pression, couverture et dépense physique.'],pression:['Montée agressive','Freine les attaques et provoque des erreurs, mais fatigue davantage et expose aux grands gains si la ligne est battue. Plus de risque de pénalité.'],prudente:['Glissée prudente','Cède plus facilement les premiers mètres, mais réduit les grands gains et protège la profondeur. Dépense physique et risque de pénalité réduits.']};
// Équilibrage des styles (18/11/2026, docs/top14-dispute-20261117.md §14) : à niveau égal, contre « Équilibré », l'occupation
// perdait 58 % de ses matchs (pluie comprise) et le jeu au large 56 %. Large : faute de main +0,065 → +0,03 ; conquête −0,045 → −0,035. Occupation :
// coup de pied plus long (kickBonus mètres, plafond kickMax) et récupéré par le camp qui botte (recup, kick-chase, ballon
// disputé) ; mesuré ensuite à 46-52 % pour chaque style (±3 de bruit à 1 200 matchs), l'occupation meilleure sous la pluie.
const ATTACK_EFFECTS={equilibre:{gain:[12,25],error:0,load:.40,finish:0},conquete:{gain:[8,18],error:-.035,load:.46,finish:-.015},large:{gain:[14,29],error:.03,load:.53,finish:.025},occupation:{gain:[10,21],error:0,load:.34,finish:0,kickBonus:12,kickMax:55,recup:.25}};
const TACTICAL_STAT_KEYS=['carries','advances','metres','handErrors','kicks','recoveries','longGains'];
function tacticalRules(l){return l.tacticalVersion===1&&l.restartVersion===1&&l.balanceVersion===2}
// Essais réalistes (docs/essais-realistes-20261114.md) : rencontres créées avec `essaisVersion` (les
// matchs commencés avant gardent leurs coefficients). Coefficients de jeu étalonnés sur la mesure d'une
// saison Monde contre les championnats réels 2024-25, pas des probabilités mesurées du rugby.
let ESSAIS_RULES=1;
// Finition 0,47 → 0,51 avec les pénalités réalistes (plus de temps de jeu arrêtés, docs/hierarchie-penalites-20261114.md).
// Écart de niveau : 1 = pas d'amplification supplémentaire (la courbe de niveau commune du 14/11, matchLevelEdge, la fournit désormais).
var ESSAIS={porte:.63,ecart:1,finition:.51,but:.6};
function essaisRules(l){return tacticalRules(l)&&l.essaisVersion===1}
// Jeu au pied réaliste (docs/jeu-au-pied-20261125.md), rencontres aux essais réalistes. Invariant : par zone, la possession
// change par action à peu près autant qu'avec l'ancien moteur (sinon l'équipe qui attaque dans le camp adverse ne perd plus
// le ballon, les points arrivent par séries et les matchs serrés deviennent rares) ; seule la forme change. L'ancien
// « poussé en touche » à 12 % par action devient surtout un coup de pied raté ou perdu (même effet de terrain), le vrai poussé
// en touche devient rare ; le jeu au pied choisi garde les fréquences de l'ancien moteur (×3 depuis ses 22) mais raconte
// des dégagements en touche, des chandelles, des coups de pied longs, rasants, par-dessus ou croisés. Coefficients de jeu calés
// sur des matchs Monde (une action couvre plusieurs temps de jeu). JEU_PIED_RULES=0 : ancien jeu au pied (comparaisons).
// pousse : porteur poussé en touche par action (base + bord : près de son en-but ou de la ligne adverse, à moins de 10 m).
// perdu : part de l'ancien poussé gardée par action, poussé compris ; le reste est un coup de pied raté ou perdu
// (jeuAuPiedPerdu). perdus : formes de cette perte dans ses 22, dans son camp (touche courte, touche directe sans gain,
// contré, rendu au milieu, chandelle trop longue, capté puis relancé) et dans le camp adverse (touche trouvée de peu, rasant
// ou par-dessus ramassé, chandelle ou croisé captés, ballon mort dans l'en-but) ; la touche directe sans gain, rare au haut
// niveau (0,3-0,5 par match), garde 2 % (26/11 : à 80 % dans son camp, elle faisait 4,1 touches directes par match).
// perduMetres : terrain rendu à l'adversaire, petit comme avec le poussé, qui rendait le ballon sur place (touche courte
// gagnant 6 à 14 m : points −1 par match, matchs serrés −2 points sur 3 600 matchs).
// zone : probabilité de taper par action, selon la zone (ses 22, son camp, camp adverse, 22 adverses) ; style : par plan
// (occupation : table à part, comme l'ancien moteur) ; score : à partir de la 60e (mène, mené de 16+, mené à portée).
// types : répartition des coups de pied par zone (touche, long, chandelle, rasant = rasant ou par-dessus dans le dos, croisé).
// touche : touche trouvée ; directe22 : touche directe depuis ses 22 ; cinquante : 50:22 (loi 18), sur un coup de pied en touche
// depuis son camp : tentative (`tente`, par zone : depuis ses 22, il faut ~60 m), réussite ; tentative ratée : sortie directe
// (`directe`, touche adverse sans gain hors de ses 22), sortie après rebond avant les 22 adverses (`courte`, touche adverse),
// sinon ballon resté dans le champ et rendu. 26/11 : 0,03 de tentative donnait 0,03 50:22 par match (réel d'élite 0,3-0,5) ;
// 0,4 depuis son camp, 0,1 depuis ses 22, réussite 0,42 : ~0,33 par match (une tentative sur quatre réussie : botteur, pluie,
// ballon rentré dans son camp), points, essais et écarts inchangés (3 championnats × 600 matchs × 2 jeux de graines).
// pluie : jeu au pied en plus par niveau de pluie (au lieu de METEO_MATCH.piedJeu, fait pour l'ancien jeu au pied rare).
// recup : ballon repris par l'équipe qui botte (chandelle, rasant, croisé) ; enAvant : en-avant du receveur sous la chandelle ;
// enButDefense : rasant ou par-dessus qui file vers l'en-but, couvert par la défense devant sa ligne ; croiseTouche : croisé
// directement en touche ; longueur : facteur sur la longueur des coups de pied (dégagements comme occupation).
// zone.own22 0,25 et longueur 0,7 (25/11) : avec 0,35 et 0,85, les dégagements gagnants depuis ses 22 changeaient la
// possession plus souvent qu'avant (0,44 contre 0,37 par action) et creusaient l'écart moyen (+1 point) ; 3 600 matchs
// URC / Premiership / Top 14 : matchs à 7 points ou moins +0,3 point, écart moyen +0,4 par rapport à l'ancien moteur.
// pluie 0,3 (26/11) : sous la pluie forte, ~20 % de coups de pied en plus (tests/meteo-match.cjs : 15,6 contre 12,8 par temps sec).
// qualite : poids de la qualité du botteur (longueur, touche trouvée, 50:22, reprises) et de la chasse sous la chandelle.
// 0,5 (25/11) : à 1, le jeu au pied amplifiait l'écart de niveau (banc de la courbe de niveau, URC, 3 × 2 700 matchs : pente
// 0,324 contre 0,313 avec l'ancien moteur ; 0,5 : 0,309 ; 0 : 0,307), le meilleur botteur s'ajoutant au niveau déjà compté.
// 26/11 (8e passage) : qualite 0,3 ; plus de touches trouvées dans les dégagements de son camp (types own22/ownHalf, touche 0,85,
// perdus touche 0,85 : touche courte plutôt que ballon rendu dans le champ) et poussé 1,2 % (le reste devient un coup de pied
// perdu, même lancer adverse au même endroit) : 7,2 touches au pied par match en Top 14 (6,1 avant ; réel 12-18), même terrain.
let JEU_PIED_RULES=1;
var JEU_PIED={
 pousse:{base:.012,bord:.02},
 perdu:{own22:.12,ownHalf:.12,oppHalf:.12,opp22:.12},perduMetres:{camp:[2,8],adverse:[2,8],touche:[1,5],chandelle:[5,10],relance:[22,32]},
 perdus:{own22:{touche:.85,contre:.05,court:.08,chandelle:.07},ownHalf:{touche:.85,directe:.02,contre:.04,court:.06,chandelle:.05,relance:.05},adverse:{directe:.02,touche:.28,rasant:.28,chandelle:.14,croise:.16,enBut:.12}},
 zone:{own22:.25,ownHalf:.1,oppHalf:.025,opp22:.01},
 style:{equilibre:1,conquete:.5,large:.75},occupation:{own22:.85,ownHalf:.65,oppHalf:.35,opp22:.08},pluie:.3,
 score:{mene:1.2,menePlus:.5,meneMoins:.8},
 types:{own22:{touche:.9,long:.06,chandelle:.04,rasant:0,croise:0},ownHalf:{touche:.78,long:.12,chandelle:.1,rasant:0,croise:0},oppHalf:{touche:.3,long:.15,chandelle:.15,rasant:.25,croise:.15},opp22:{touche:0,long:0,chandelle:.2,rasant:.55,croise:.25}},
 touche:.85,directe22:.8,directeHors22:.04,cinquante:{tente:{own22:.1,ownHalf:.4},reussite:.42,directe:.2,courte:.25},
 recup:{chandelle:.28,rasant:.32,croise:.35},enAvant:.07,adverseTape:12,
 enButDefense:.5,croiseTouche:.12,longueur:.7,qualite:.3,
 // Rencontres `realismeVersion` : ballon qui file plus souvent dans l'en-but (coup de pied perdu dans le camp adverse, rasant
 // que la défense ne couvre plus devant sa ligne, long qui roule jusqu'à `roule` m) et tir au but manqué presque toujours mort.
 renvois:{adverse:{directe:.02,touche:.28,rasant:.22,chandelle:.1,croise:.1,enBut:.28},enButDefense:.25,roule:20,tirManque:{mort:.85,touche:.9}}
};
function jeuPiedPerdu(l,side){return jeuPiedRules(l)?Math.max(0,JEU_PIED.perdu[jeuPiedZone(l,side)]-poussEnTouche(l,side))*(typeof qualitesPerdu==='function'?qualitesPerdu(l,side):1):0}
function jeuPiedScore(l,side,zone){
 const J=JEU_PIED,m=Number(l.minute)||0,d=l.score?l.score[side]-l.score[1-side]:0,g=typeof GESTION_SCORE==='object'?GESTION_SCORE:{debut:60,portee:15};
 // Fin de match (logique de la gestion du score, dist/rugby.js) : l'équipe menée à portée ne dégage pas, sauf depuis ses 22.
 return m<g.debut||d===0?1:d>0?J.score.mene:d<-g.portee?J.score.menePlus:zone==='ownHalf'?0:J.score.meneMoins;
}
function jeuPiedRules(l){return !!JEU_PIED_RULES&&essaisRules(l)}
function jeuPiedZone(l,side){const d=Math.abs(ownGoal(side)-l.territory);return d<=22?'own22':d<50?'ownHalf':d<78?'oppHalf':'opp22'}
function poussEnTouche(l,side){if(!jeuPiedRules(l))return .12;const d=Math.abs(ownGoal(side)-l.territory);return JEU_PIED.pousse.base+(d<10||d>90?JEU_PIED.pousse.bord:0)}
// Pénalités réalistes (docs/hierarchie-penalites-20261114.md) : rencontres créées avec `penalitesVersion`.
// Le moteur ne sifflait qu'une faute de défenseur dans le jeu courant (~10 par match, réel ~20) : on ajoute
// les fautes de l'attaquant au sol (`attaque`, par temps de jeu), les pénalités de mêlée (`melee`, par
// mêlée disputée, plutôt pour le pack dominant) et de touche ou ballon porté (`touche`, par touche).
// `jeu` s'ajoute à la faute du défenseur dans le jeu courant. Coefficients de jeu calés sur une saison Monde.
let PENALITES_RULES=1;
var PENALITES={jeu:.01,attaque:.035,melee:.3,meleeDominant:.015,touche:.07};
// Pénaltouche contre tir au but (docs/penaltouche-20261125.md), rencontres avec pénalités réalistes. Réglages de jeu calés
// sur la mesure scripts/mesure-buteurs.cjs (XV identiques, consignes figées), pas des probabilités mesurées du rugby.
// risque : touche sur pénalité dans le camp adverse, la défense conteste chaque lancer ; sauteurs : par point d'écart de touche
// (talonneur et deuxième ligne des deux camps), en plus de l'écart commun. porte : essai direct sur ballon porté (au lieu de
// 0,18) ; porteAvants : par point d'écart entre la puissance des avants qui poussent et la défense des avants adverses
// (puissance et plaquage) ; porteMin : plancher.
// ligne, risqueLigne, sauteursLigne : touche près de la ligne (à moins de `ligne` m, plein effet à 5 m), la défense
// regroupée met tous ses sauteurs au contre : risque et écart de touche s'ajoutent, à proportion de la proximité.
var PENALTOUCHE={risque:.08,sauteurs:.012,porte:.14,porteAvants:.012,porteMin:.04,ligne:22,risqueLigne:.06,sauteursLigne:.012};
function penaltoucheRisque(l,side,a,b){if(!penalitesRules(l))return 0;if(!(side===0?l.territory>50:l.territory<50))return 0;const d=side===0?100-l.territory:l.territory,P=PENALTOUCHE,pr=Math.max(0,Math.min(1,(P.ligne-d)/(P.ligne-5)));return (a-b)*(P.sauteurs+pr*P.sauteursLigne)-P.risque-pr*P.risqueLigne+(typeof equilibrePenaltouche==='function'?equilibrePenaltouche(l,side):0)}
function ballonPorteBase(l,side){if(!penalitesRules(l))return null;const av=p=>p.fam<=3,defense=(unit(l,1-side,'power',av)+unit(l,1-side,'tackle',av))/2;return {base:PENALTOUCHE.porte+(unit(l,side,'power',av)-defense)*PENALTOUCHE.porteAvants,min:PENALTOUCHE.porteMin}}
// Défense regroupée en fin de match (26/11/2026, docs/ia-decisions-match-20261126.md), rencontres `iaDecisionsVersion` : sur
// la touche gagnée après une pénaltouche et la séquence qui suit (même camp au ballon, aucun point marqué entre-temps),
// à partir de la `debut`e minute de jeu (plein effet à la 80e), l'équipe qui mène défend sa ligne à quinze, sans plus rien
// craindre au large : ballon porté plus souvent arrêté (`porte`, essai direct sur porté ou mêlée) et finition près de la
// ligne plus dure (`finition`, retrait sur la réussite de la séquence dans les 22). Le choix de la touche reste le même ;
// sans ce terme, l'équipe menée de 11 à 14 points à la 75e finissait à 7 points ou moins deux fois plus souvent qu'avant
// (la poussée de fin de match, GESTION_SCORE, doublait l'efficacité d'une pénaltouche tardive). Réglages de jeu calés sur
// des saisons Monde contre les écarts réels, aucun tirage ajouté.
// `deuxScores` (27/11/2026, docs/remontees-tardives-20261127.md) : devant d'au moins `ecart` points (plus qu'un essai
// transformé et une pénalité), l'équipe qui mène défend ainsi sur TOUTE action adverse à partir de la `debut`e minute
// (plein effet `rampe` minutes plus tard) : elle peut concéder une pénalité sans danger et garde tout son monde près de sa
// ligne. Sans ce terme, l'équipe menée de 11 à 14 points à la 75e revenait à 7 points ou moins dans 30 à 34 % des matchs
// (réel 20-25 %) : la poussée de GESTION_SCORE (+0,3 en attaque) passait aussi bien en jeu courant que sur pénaltouche.
// `force` : intensité (×`porte`, ×`finition`) ; `championnats` : part de cette force selon le championnat, calée sur les
// saisons Monde (Top 14 20-25 % ; URC, plus sensible, sans perdre de fins serrées).
// `avance` (25/12/2026, docs/remontees-tardives-20261225.md), rencontres `avanceVersion` : à l'abri de deux scores, l'équipe qui
// mène gère, recule un peu et concède du terrain : il ne reste que `part` de cette défense à `ecart` points d'avance, `parPoint` de
// moins par point d'avance en plus, jamais moins de `min`. La consigne « Fin de match » du banc qui mène prime (`consignes`) :
// « Jouer la montre » ferme le jeu (défense entière), « Tout tenter » continue d'attaquer (défense plus ouverte, et son attaque ne
// lève plus le pied : gestionScore, dist/rugby.js). Même règle pour les deux équipes, aucun tirage ajouté, rien à l'écran.
var DEFENSE_REGROUPEE={debut:70,porte:.12,finition:.45,deuxScores:{ecart:11,debut:72,rampe:5,force:1.3,championnats:{elite:.85,urc:.7},
 avance:{part:.9,parPoint:.05,min:.65,consignes:{montre:1,tout:.3}}}};
function suitePenaltouche(l,side){if(l.iaDecisionsVersion===1&&l.score)l.suitePenaltouche={side,points:l.score[0]+l.score[1]}}
function consigneAvance(l,side){return avanceRules(l)&&typeof finDeMatch==='function'?finDeMatch(l,side):null}
function gestionAvance(l,side){
 if(!avanceRules(l))return 1;
 const Z=DEFENSE_REGROUPEE.deuxScores,A=Z.avance,c=A.consignes[consigneAvance(l,side)];if(c!==undefined)return c;
 return Math.max(A.min,A.part-A.parPoint*(l.score[side]-l.score[1-side]-Z.ecart));
}
function defenseRegroupee(l,side){
 const s=l.suitePenaltouche,D=DEFENSE_REGROUPEE;if(l.iaDecisionsVersion!==1||!l.score||l.score[1-side]<=l.score[side])return 0;
 const m=typeof matchMinute==='function'?matchMinute(l):Number(l.minute)||0,Z=D.deuxScores;
 const large=Z&&l.score[1-side]-l.score[side]>=Z.ecart&&m>=Z.debut?Z.force*(Z.championnats?.[l.worldContext?.competitionId]??1)*Math.min(1,(m-Z.debut)/Z.rampe)*gestionAvance(l,1-side):0;
 if(!s||s.side!==side||s.points!==l.score[0]+l.score[1])return large;
 return Math.max(large,m<D.debut?0:Math.min(1,(m-D.debut)/(80-D.debut)));
}
const PENALITES_INCIDENTS={scrum:{id:'scrum',label:'faute en mêlée',weight:0,serious:false},maul:{id:'maul',label:'faute en touche ou sur ballon porté',weight:0,serious:false},'not-release':{id:'not-release',label:'ballon non libéré au sol',weight:0,serious:false},sealing:{id:'sealing',label:'scellement du ballon dans le ruck',weight:0,serious:false}};
function penalitesRules(l){return essaisRules(l)&&l.penalitesVersion===1}
// Culture du championnat sur pénalité (consigne automatique seulement) : part des tirs au but changés en
// pénaltouche. Réel 2024-25 : les pénalités font ~25 % des points en Top 14 et en PRO D2, ~13-15 % en
// Premiership, URC, Super Rugby, Championship et au Japon, où l'on joue la touche. Temps réglementaire seulement
// (en prolongation, on prend les points).
const TOUCHE_CHAMPIONNATS={urc:.4,prem:.45,srp:.45,champ:.4,'jlo-d1':.4,'jlo-d2':.4,champions:.15,challenge:.25};
// Consigne « Ballon porté » du banc (dist/match-pilotage.js, pilotagePenaltouche) : part de pénaltouche plus ou moins grande.
function pretereTouche(l,side){if(!(penalitesRules(l)&&l.minute<80&&(l.penaltyPolicies?.[side]||'auto')==='auto'))return false;const c0=TOUCHE_CHAMPIONNATS[l.worldContext?.competitionId]||0,c=l.pilotage&&typeof pilotagePenaltouche==='function'?pilotagePenaltouche(l,side,c0):c0;return Math.random()<(l.iaDecisionsVersion===1?partToucheChampionnat(l,side,c):c)}
// Pénalité (ou coup franc, dist/restarts.js) obtenue sur sa propre introduction ou son propre lancer (marque
// `conqueteObtenue`) : conquête gagnée. Compté à part aussi (`…Obtenues`) : le staff, lui, réagit aux mêmes ballons
// qu'avant. Aucun tirage ajouté.
function compterConqueteObtenue(l,side,melee){
 if(l.conqueteVersion!==CONQUETE_VERSION)return false;
 const st=l.stats[side],c=melee?'scrums':'lineouts';st[c+'Won']++;st[c+'Obtenues']=(st[c+'Obtenues']||0)+1;
 // Relevé des lancers joués (native/engine/performance-analysis.cjs) : un lancer compté gagné est aussi compté joué.
 if(!melee&&Number.isInteger(st.lineoutThrows))st.lineoutThrows++;
 return true;
}
// Pénalité de mêlée ou de touche, tirée avant la conquête : rend vrai si la phase s'arrête sur une pénalité.
function penaliteConquete(l,side,kind,a,b){
 // Pas de pénalité de conquête à la minute d'un coup d'envoi : une pénalité réussie dans la même minute fermerait
 // une prolongation à mort subite sans durée (play-offs du Japon, finales Monde).
 if(!penalitesRules(l)||l.restartLog?.some(r=>r.kind==='kickoff'&&r.minute===l.minute))return false;
 const melee=kind==='scrum';
 const pm=melee&&l.pilotage&&typeof pilotageMelee==='function'?pilotageMelee(l,side,a,b):{freq:1,biais:0};
 if(Math.random()>=(melee?PENALITES.melee*(typeof pilotageScrumPenalty==='function'?pilotageScrumPenalty(l):1)*pm.freq:PENALITES.touche))return false;
 const pourLanceur=melee?clamp(.55+(a-b)*PENALITES.meleeDominant+pm.biais+(typeof combiBiaisMelee==='function'?combiBiaisMelee(l,side):0)+(typeof fraicheurMelee==='function'?fraicheurMelee(l,side):0),.2,.9):.65;
 const beneficiaire=Math.random()<pourLanceur?side:1-side;
 const obtenue=beneficiaire===side&&compterConqueteObtenue(l,side,melee),depuis=l.events.length;
 awardPenalty(l,beneficiaire,{phase:melee?'melee':'touche',incident:melee?'scrum':'maul',lanceur:side});
 if(obtenue){const e=l.events.slice(depuis).find(e=>e.type==='penalty')||l.events[depuis];if(e)e.obtenue=melee?'melees':'touches'}
 return true;
}
const OUVERTURE_CHAMPIONNATS={elite:-.055,accession:-.055,nationale:-.015,urc:-.035,champions:.02,challenge:.03,prem:.02,srp:.025,champ:.125,'jlo-d1':.085,'jlo-d2':.11};
// Marqueur selon le poste occupé (maillot 1 à 15) et l'origine de l'essai : talonneur et troisième
// ligne sur ballon porté, numéro 8 et demi de mêlée sur mêlée, ailiers, arrière et centres dans le jeu
// courant. Un seul tirage, comme l'ancien tirage uniforme ; le joueur doit être en jeu.
const FINISSEURS={open:[.3,.8,.3,.5,.5,1.2,1.3,1.8,1.8,1.2,4.1,2,2.4,4.1,3],maul:[.6,6,.6,.8,.8,1.5,1.5,1.5,0,0,0,0,0,0,0],scrum:[.3,1,.3,.5,.5,1.5,1.5,4,2,0,0,0,0,0,0]};
function finisseurEssai(l,side,origin){
 const poids=FINISSEURS[origin]||FINISSEURS.open,sh=l.sheets[side],enJeu=new Set(activePlayers(l,side).map(p=>p.id));
 const liste=sh.on.map((id,n)=>[id,poids[n]||0]).filter(([id,w])=>id&&w>0&&enJeu.has(id)),total=liste.reduce((a,[,w])=>a+w,0);
 let r=Math.random()*total;for(const [id,w] of liste){r-=w;if(r<0)return matchPlayer(l,side,id)}
 return liste.length?matchPlayer(l,side,liste.at(-1)[0]):null;
}
function ouvertureJeu(l){return essaisRules(l)?OUVERTURE_CHAMPIONNATS[l.worldContext?.competitionId]??0:0}
function emptyTacticalStats(){return Object.fromEntries(TACTICAL_STAT_KEYS.map(k=>[k,0]))}
function chooseDefence(l,side){
 const avg=mean(activePlayers(l,side).map(p=>p.condition));
 if(difficultyLevel(l)==='expert'&&matchMinute(l)>=60){const margin=l.score[side]-l.score[1-side];if(margin>=7)return 'prudente';if(margin<=-7&&avg>65)return 'pression'}
 if(avg<68)return 'prudente';
 if(difficultyLevel(l)!=='decouverte'&&unit(l,side,'speed')>76&&unit(l,side,'tackle')>74&&avg>82)return 'pression';return 'equilibre';
}
// Complaisance du favori (18/11/2026, façon FM ; docs/top14-dispute-20261117.md §14) : en carrière Monde, un gros favori
// (écart de niveau aligné au coup d'envoi au-delà de `seuil`) peut connaître un jour sans. Probabilité parPoint par point
// au-delà du seuil (au plus `max`), modulée par le professionnalisme moyen du XV (trait caché : ×1,4 à 0 → ×0,6 à 80) ;
// ce jour-là, il joue avec `part` de son écart en moins, hors atténuation du championnat (terme direct de tacticalEdge).
// Tirage déterministe (empreinte de la rencontre, aucun tirage aléatoire consommé). Club du manager : une causerie
// d'avant-match exigeante (intentions ci-dessous) annule le jour sans (match-talks.cjs) ; Gabi prévient (avant-match.cjs).
const RELACHEMENT=Object.freeze({seuil:3,parPoint:.06,max:.35,part:.5,intentions:Object.freeze(['focus','raise_standards','respect_opposition','challenge'])});
function relachementProMoyen(players){if(!players.length)return 60;return players.reduce((t,p)=>t+(typeof nativePotentialEvolution!=='undefined'&&nativePotentialEvolution.traits?nativePotentialEvolution.traits(p).professionalism:Number(p.hiddenTraitsV2?.professionalism??60)),0)/players.length}
function relachementPro(l,side){return relachementProMoyen(activePlayers(l,side))}
// Formules partagées avec le résultat rapide (native/engine/league-detail.cjs) : probabilité, tirage déterministe, points de niveau perdus par le favori.
function relachementProbabilite(d,pro){const R=RELACHEMENT;return Math.min(R.max,R.parPoint*(d-R.seuil))*clamp(1.4-pro/100,.4,1.4)}
function relachementTire(cle,probabilite){return (seedHash(cle)%10000)/10000<probabilite}
function relachementPoints(d){return d*RELACHEMENT.part}
function relachementRisque(l){const g=teamLevel(activePlayers(l,0))-teamLevel(activePlayers(l,1)),d=Math.abs(g),fav=g>0?0:1,R=RELACHEMENT;const p=relachementProbabilite(d,relachementPro(l,fav));return {favori:fav,ecart:d,probabilite:p>0?Math.round(p*1000)/1000:0}}
function initializeRelachement(l){if(!S?.worldMode||l.relachementVersion)return;l.relachementVersion=1;l.relachement=[0,0];const r=relachementRisque(l);if(!(r.probabilite>0))return;l.relachementRisque=r;if(relachementTire('relachement:'+(l.worldContext?.id||'')+':'+l.pair.join('-')+':'+S.season+':'+S.round,r.probabilite))l.relachement[r.favori]=relachementPoints(r.ecart)*MATCH_LEVEL_CURVE.complet.parPoint}
function relachementEdge(l,side){return l.relachementVersion===1&&!l.relachementAnnule?.[side]?-(l.relachement?.[side]||0):0}
function initializeTacticalPlans(l){initializeRelachement(l);l.tacticalVersion=1;if(ESSAIS_RULES)l.essaisVersion=1;if(ESSAIS_RULES&&CONTRE_RULES)l.contreVersion=1;if(ESSAIS_RULES&&PENALITES_RULES)l.penalitesVersion=1;l.defences=['equilibre','equilibre'];l.tacticalStats=[emptyTacticalStats(),emptyTacticalStats()];for(let side=0;side<2;side++)l.defences[side]=side===l.userSide?(S.defence||'equilibre'):chooseDefence(l,side)}
// Ballon de contre (18/11/2026, dilemme du bonus en fin de match, mesure : scripts/mesure-bonus-fin-de-match.cjs) : une équipe
// qui joue au large étale ses joueurs ; quand elle perd le ballon au sol (ballon gratté, pénalité jouée vite et perdue),
// l'adversaire relance contre une défense pas encore replacée. Avantage `CONTRE.large` et `CONTRE.metres` de course en
// plus à la seule action qui suit la récupération (minute suivante), rencontres créées avec `contreVersion`. Aucun
// tirage en plus. Pas de chiffre public sur les essais marqués en contre selon le style adverse : valeur de jeu,
// étalonnée sur vingt dernières minutes à XV identiques (étalonnage initial : essais encaissés au large +24 % face au jeu au près prudent ;
// à +0,06 et 10 m l'effet ne se distinguait pas du bruit). Coût mesuré sur le banc des styles (tests/tactical-plans.cjs,
// 80 matchs) : jeu au large 0,39 → 0,35 de victoires, dans le bruit du banc ; à remesurer sur 1 200 matchs (§14 de
// docs/top14-dispute-20261117.md).
let CONTRE_RULES=1;
// Remesuré le 18/11/2026 sur 1 200 matchs (Top 14, carrière Monde, XV identiques, jeu au large contre « Équilibré ») :
// à .12 et 15 m le large tombait à 45,5 % de victoires (51,6 % sans contre, 4 écarts types) ; .06/10 m : 46,5 % ;
// .03/5 m : 49,4 %, dans le bruit d'« Équilibré » (50 %). Le risque reste visible en fin de match (viser le bonus :
// 32 % de défaites contre 14 % en sécurisant, tests/bonus-fin-de-match.cjs).
const CONTRE=Object.freeze({large:.03,metres:5});
function contreRules(l){return essaisRules(l)&&l.contreVersion===1}
// Ballon perdu au sol par `perdant` : on note la relance possible de l'adversaire (rien si l'on ne jouait pas au large).
function noterContre(l,perdant){if(!contreRules(l))return;if(effectiveAttack(l,perdant)==='large'||typeof equilibreContre==='function'&&equilibreContre(l,perdant))l.contre={side:1-perdant,minute:l.minute};else delete l.contre}
function contreEdge(l,side){return contreRules(l)&&l.contre&&l.contre.side===side&&l.contre.minute===l.minute-1&&l.possession===side?CONTRE.large:0}
function defensivePlan(l,side){return tacticalRules(l)?effectiveDefence(l,side):'equilibre'}
function tacticalEdge(l,side){
 const opp=1-side,a=effectiveAttack(l,side),d=defensivePlan(l,opp),backs=p=>p.fam>=4,forwards=p=>p.fam<=3;
 const attack=a==='large'?unit(l,side,'pass',backs)*.5+unit(l,side,'speed',backs)*.4+unit(l,side,'power')*.1:a==='conquete'?unit(l,side,'power',forwards)*.7+unit(l,side,'pass')*.15+unit(l,side,'speed')*.15:unit(l,side,'pass')*.4+unit(l,side,'speed')*.35+unit(l,side,'power')*.25;
 const defence=d==='pression'?unit(l,opp,'tackle')*.6+unit(l,opp,'speed')*.25+unit(l,opp,'mental')*.15:d==='prudente'?unit(l,opp,'tackle')*.6+unit(l,opp,'mental')*.3+unit(l,opp,'speed')*.1:unit(l,opp,'tackle')*.72+unit(l,opp,'mental')*.28;
 const pressure=d==='pression'?-.045:d==='prudente'?.025:0;
 return (attack-defence)*.004+pressure+(l.weather==='Pluie'&&a==='large'?-.075:0)+(l.weather==='Vent'&&a==='occupation'?-.025:0)+relachementEdge(l,side)+contreEdge(l,side);
}
function tacticalPenaltyAdjustment(l,defender){return !tacticalRules(l)?0:defensivePlan(l,defender)==='pression'?.045:defensivePlan(l,defender)==='prudente'?-.02*(typeof equilibreFacteur==='function'?equilibreFacteur(l,defender,'systemeDefense'):1):0}
function handFaultProbability(l,side){if(!tacticalRules(l))return .12;const a=effectiveAttack(l,side),d=defensivePlan(l,1-side);return clamp(.12+ATTACK_EFFECTS[a].error+(l.weather==='Pluie'&&a==='large'?.04:0)+(d==='pression'?.02:d==='prudente'?-.01:0)+clamp((70-unit(l,side,'pass'))*.0015,-.045,.045)+METEO_MATCH.enAvant.pluie*meteoNiveau(l,'pluie')+(typeof pilotageHandFault==='function'?pilotageHandFault(l,side):0),.04,.28)}
function failedCarryError(l,side){const base=meteoActive(l)?METEO_MATCH.ballonPerdu.base+METEO_MATCH.ballonPerdu.pluie*l.meteo.pluie:l.weather==='Pluie'?.55:.3;return tacticalRules(l)?clamp(base+ATTACK_EFFECTS[effectiveAttack(l,side)].error,.1,.8)*(typeof equilibreContact==='function'?equilibreContact(l,side):1):base}
function carryGain(l,side){const g=carryGainBase(l,side)+(contreEdge(l,side)>0?CONTRE.metres:0)+(l.pilotage&&typeof pilotageGain==='function'?pilotageGain(l,side):0);return meteoNiveau(l,'terrain')==='lourd'?Math.max(1,Math.round(g*METEO_MATCH.terrainLourd.gain)):g}
function carryGainBase(l,side){if(!tacticalRules(l))return rand(12,25);const range=ATTACK_EFFECTS[effectiveAttack(l,side)].gain,d=defensivePlan(l,1-side),shift=d==='pression'?4:d==='prudente'?Math.round(-4*(typeof equilibreFacteur==='function'?equilibreFacteur(l,1-side,'systemeDefense'):1)):0;return rand(Math.max(3,range[0]+shift),range[1]+shift)}
function tacticalFinishAdjustment(l,side){return !tacticalRules(l)?0:ATTACK_EFFECTS[effectiveAttack(l,side)].finish+(typeof equilibreFinition==='function'?equilibreFinition(l,side):0)+(typeof qualitesFinition==='function'?qualitesFinition(l,side):0)+(defensivePlan(l,1-side)==='pression'?.04:defensivePlan(l,1-side)==='prudente'?-.055*(typeof equilibreFacteur==='function'?equilibreFacteur(l,1-side,'systemeDefense'):1):0)}
function openKickProbability(l,side){const p=openKickBase(l,side)*(1+(jeuPiedRules(l)?JEU_PIED.pluie:METEO_MATCH.piedJeu.pluie)*meteoNiveau(l,'pluie'));return clamp(l.pilotage&&typeof pilotageKickProb==='function'?pilotageKickProb(l,side,p):p,0,.85)}
function openKickBase(l,side){if(!tacticalRules(l))return l.tactics[side]==='occupation'?.5:0;if(jeuPiedRules(l))return jeuPiedBase(l,side);const distance=Math.abs(attackingGoal(side)-l.territory),style=effectiveAttack(l,side);if(style==='occupation')return distance>50?.65:distance>22?.35:.08;return distance>50?(style==='conquete'?.04:style==='large'?.06:.08):distance>22?.025:.01}
function jeuPiedBase(l,side){
 const J=JEU_PIED,zone=jeuPiedZone(l,side),style=effectiveAttack(l,side);
 return (style==='occupation'?J.occupation[zone]:J.zone[zone]*(J.style[style]??1))*jeuPiedScore(l,side,zone);
}
function tacticalLoad(l,side){if(!tacticalRules(l))return l.tactics[side]==='large'?.49:l.tactics[side]==='conquete'?.44:.39;return l.possession===side?ATTACK_EFFECTS[effectiveAttack(l,side)].load:defensivePlan(l,side)==='pression'?.53:defensivePlan(l,side)==='prudente'?.31:.37}
function tacticalCount(l,side,key,n=1){if(tacticalRules(l))l.tacticalStats[side][key]+=n}
// V63: l'IA observe les courses adverses et ses erreurs, sans anticiper les tirages futurs.
// Pas de nouveau champ sauvegardé ni d'aléa ; les matchs historiques gardent leurs règles.
function opponentDefenceDecision(l,side){
 if(!l||!tacticalRules(l)||side===l.userSide||![0,1].includes(side))return null;
 const observed=l.tacticalStats?.[1-side];
 if(!observed||observed.carries<8)return null;
 const minute=matchMinute(l),remaining=Math.max(0,80-minute),margin=l.score[side]-l.score[1-side];
 const players=activePlayers(l,side),fitness=players.length?mean(players.map(p=>p.condition)):0;
 const advances=observed.advances/Math.max(1,observed.carries);
 const longGains=observed.longGains||0,errors=observed.handErrors||0;
 const attack=effectiveAttack(l,1-side),current=defensivePlan(l,side);
 // Ne pas multiplier les montées à risque quand le groupe manque de fraîcheur.
 if(fitness<66)return {plan:'prudente',reason:'ménager une ligne défensive fatiguée'};
 if(attack==='large'&&observed.carries>=10&&(longGains>=3||advances>=.65))
  return {plan:'prudente',reason:'couvrir les franchissements adverses au large'};
 // Laisser la priorité à la gestion du score en fin de rencontre.
 if(margin>=7&&remaining<=20)return {plan:'prudente',reason:'conserver une avance tardive'};
 if(margin<=-7&&remaining<=16&&fitness>=78&&errors>=3)
  return {plan:'pression',reason:'chercher une récupération en fin de rencontre'};
 // Il faut assez de signal : au moins 3 fautes sur 8 portés et une faible progression.
 if(errors>=3&&advances<=.35&&fitness>=78&&margin<7&&current!=='pression')
  return {plan:'pression',reason:'exploiter les fautes de main et les courses peu efficaces'};
 if(l.stats?.[side]?.penalties>=4&&current==='pression')
  return {plan:'equilibre',reason:'limiter les pénalités concédées'};
 return null;
}
function adaptDefence(l,side){
 if(!tacticalRules(l))return;
 if(side!==l.userSide)adaptOpponentAttack(l,side);
 const choice=side!==l.userSide?opponentDefenceDecision(l,side):null;
 const next=choice?choice.plan:chooseDefence(l,side);
 if(next===l.defences[side])return;
 l.defences[side]=next;
 addEvent(l,`${S.clubs[l.pair[side]].abbr} choisit une défense ${DEFENCES[next][0].toLowerCase()} (${choice?choice.reason:'selon le score et la fraîcheur'}).`,'tactic',{team:side});
}
function setDefence(plan){if(S.live||!Object.keys(DEFENCES).includes(plan))return;S.defence=plan;save();render()}
function setLiveDefence(plan){const l=S.live;if(!l||!tacticalRules(l)||!l.paused||l.finished||presentationPending(l)||!Object.keys(DEFENCES).includes(plan))return;l.defences[l.userSide]=plan;S.defence=plan;addEvent(l,`Ta défense : ${DEFENCES[plan][0]}. ${DEFENCES[plan][1]}`,'tactic',{team:l.userSide});syncMatchPresentation(l);save();render()}
function defencePreparation(){return `<div class="card"><div class="cardtitle"><h2>02 / Organisation défensive</h2><span class="tag">PROCHAIN MATCH</span></div><div class="options defence-options">${Object.entries(DEFENCES).map(([key,[title,desc]])=>`<button class="option ${(S.defence||'equilibre')===key?'selected':''}" onclick="setDefence('${key}')">${title}<small>${desc}</small></button>`).join('')}</div><p class="help">Ces choix modifient la réussite adverse, les mètres concédés, les risques de pénalité et la fatigue. Le même calcul s’applique aux adversaires.</p></div>`}
function liveDefenceControls(l){if(!tacticalRules(l))return '<p class="help">Cette rencontre conserve son ancien moteur tactique. Les nouvelles consignes défensives seront disponibles au prochain match.</p>';const side=l.userSide;return `<label class="eyebrow" for="live-defence">VOTRE DÉFENSE</label><select id="live-defence" ${!l.paused||l.finished?'disabled':''} onchange="setLiveDefence(this.value)">${Object.entries(DEFENCES).map(([key,[title]])=>`<option value="${key}" ${l.defences[side]===key?'selected':''}>${title}</option>`).join('')}</select><p class="help">${DEFENCES[l.defences[side]][1]}</p><p class="help">Défense adverse : <strong>${DEFENCES[l.defences[1-side]][0]}</strong>.</p>`}
function tacticalMetrics(l){if(!l.tacticalStats)return '';const a=l.tacticalStats[0],b=l.tacticalStats[1];return `<div class="matchstats"><div class="statcomparison"><b>${S.clubs[l.pair[0]].abbr}</b><span>JEU COURANT</span><b>${S.clubs[l.pair[1]].abbr}</b></div>${[['Progressions réussies',`${a.advances} / ${a.carries}`,`${b.advances} / ${b.carries}`],['Mètres gagnés en portant',Math.round(a.metres),Math.round(b.metres)],['Fautes de main',a.handErrors,b.handErrors],['Coups de pied en jeu',a.kicks,b.kicks],['Récupérations après plaquage',a.recoveries,b.recoveries]].map(([label,x,y])=>`<div class="statcomparison"><strong>${x}</strong><span>${label}</span><strong>${y}</strong></div>`).join('')}</div>`}
function halftimeAdvice(l){
 const side=l.userSide,other=1-side,a=l.tacticalStats?.[side],b=l.tacticalStats?.[other];if(!a||!b)return null;
 const tired=activePlayers(l,side).filter(p=>p.condition<70).sort((a,b)=>a.condition-b.condition).slice(0,3),notes=[],suggestions=[];
 notes.push(`${a.advances} progressions réussies sur ${a.carries} tentatives, pour ${Math.round(a.metres)} mètres gagnés en portant le ballon. ${a.handErrors} faute(s) de main.`);
 notes.push(`En face : ${b.advances} progressions sur ${b.carries}, ${Math.round(b.metres)} mètres gagnés. Ton équipe a concédé ${l.stats[side].penalties} pénalité(s).`);
 if(l.tactics[side]==='large'&&l.weather==='Pluie'&&a.handErrors>=2)suggestions.push({kind:'attack',value:'conquete',reason:`${a.handErrors} fautes de main sous la pluie : rapprocher le jeu réduit le risque de manipulation, avec des gains plus courts.`});
 else if(a.carries>=5&&a.advances/a.carries<.4){const next=unit(l,side,'power',p=>p.fam<=3)>=unit(l,side,'pass',p=>p.fam>=4)?'conquete':'large';if(next!==l.tactics[side])suggestions.push({kind:'attack',value:next,reason:`Seulement ${a.advances} attaques progressent sur ${a.carries}. Essaie un plan adapté aux qualités des joueurs présents.`})}
 if(l.defences[side]==='pression'&&(l.stats[side].penalties>=3||mean(activePlayers(l,side).map(p=>p.condition))<72))suggestions.push({kind:'defence',value:'prudente',reason:'Réduire la pression aiderait à limiter la dépense physique et le risque de pénalité ; tu accepteras davantage de petites avancées adverses.'});
 if(!suggestions.length)notes.push('Pas de changement tactique évident à recommander sur ces seules données. Le score et la fraîcheur restent à surveiller.');
 return {notes,suggestions,tired};
}
function halftimeStaff(l){if(!atHalftime(l)||!tacticalRules(l))return '';const advice=halftimeAdvice(l);return `<section class="card halftime-staff" aria-label="Bilan du staff à la mi-temps"><div class="cardtitle"><h2>Le point du staff</h2><span class="tag">MI-TEMPS</span></div>${advice.notes.map(n=>`<p>${n}</p>`).join('')}${advice.suggestions.map(s=>`<div class="staff-suggestion"><p>${s.reason}</p><button class="small" onclick="${s.kind==='attack'?'setLiveTactic':'setLiveDefence'}('${s.value}')">${s.kind==='attack'?TACTICS[s.value][0]:DEFENCES[s.value][0]} →</button></div>`).join('')}<div class="staff-fitness"><strong>La fraîcheur</strong>${advice.tired.length?advice.tired.map(p=>`<button class="small" onclick="openMatchPlayer(${l.userSide},'${p.id}')">${visualEscape(p.name)} · ${Math.round(p.condition)}% →</button>`).join(''):'<span>Aucun joueur présent sous 70% de condition.</span>'}</div><p class="help">Constats sur cette mi-temps ; les recommandations ne garantissent pas le résultat.</p></section>`}

 
// V21: conseils calculés à la lecture, jamais appliqués sans confirmation.
// Le différentiel vient des joueurs effectivement actifs, pas des compteurs de cartons.
function numericalStaffAdvice(l){
 if(!l||l.finished||l.userSide<0||l.numericalAiVersion!==1||!tacticalRules(l))return null;
 const side=l.userSide,ours=activePlayers(l,side),theirs=activePlayers(l,1-side);
 const difference=ours.length-theirs.length;
 if(difference===0)return null;
 const margin=l.score[side]-l.score[1-side],remaining=Math.max(0,80-matchMinute(l));
 const fitness=ours.length?mean(ours.map(p=>p.condition)):0;
 const pack=unit(l,side,'power',p=>p.fam<=3);
 const backs=(unit(l,side,'pass',p=>p.fam>=4)+unit(l,side,'speed',p=>p.fam>=4))/2;
 const urgent=margin<=-5&&remaining<=15;
 let attack,defence,attackWhy,defenceWhy;
 if(difference<0){
  attack=urgent&&l.weather!=='Pluie'&&backs>=67?'large':
   l.weather==='Pluie'||difference<=-2||margin>=5||pack<backs-12?'occupation':'conquete';
  defence='prudente';
  attackWhy=attack==='large'?'En retard près du terme, tenter la largeur avec les arrières disponibles : choix risqué en sous-nombre.':
   attack==='occupation'?'Privilégier le territoire et limiter les séquences de passes en sous-nombre, selon la météo et les joueurs présents.':
   'S’appuyer sur la puissance des avants disponibles pour conserver le ballon sans trop étirer le dispositif.';
  defenceWhy='Protéger la profondeur en sous-nombre, au prix de petites avancées adverses.';
 }else{
  attack=l.weather==='Pluie'||pack>backs+10?'conquete':'large';
  defence=margin>=7||fitness<65?'prudente':difference>=2&&fitness>=75?'pression':'equilibre';
  attackWhy=attack==='large'?'Exploiter les espaces laissés par les défenseurs moins nombreux avec la vitesse et les passes des arrières.':
   'Sous la pluie ou avec des avants plus performants, privilégier le jeu au près malgré la supériorité numérique.';
  defenceWhy=defence==='pression'?'La fraîcheur du groupe permet de monter plus vite, au risque de concéder des brèches et des pénalités.':
   defence==='prudente'?'Préserver l’avance ou les joueurs fatigués en limitant les risques défensifs.':
   'Garder une défense équilibrée sans surexposer la ligne malgré le joueur supplémentaire.';
 }
 const short=difference<0?side:1-side,sh=l.sheets[short];
 const yellows=(sh.cards||[]).filter(c=>c.until>l.minute).map(c=>c.until-l.minute);
 const replaceable=(sh.redCards||[]).filter(c=>!c.filled&&c.until!==null&&c.until>l.minute).map(c=>c.until-l.minute);
 let clockNote='';
 if(yellows.length)clockNote='Carton jaune : fin d’exclusion dans '+Math.min(...yellows)+' minute(s) de jeu au plus tôt.';
 else if(replaceable.length)clockNote='Rouge remplaçable : remplacement envisageable dans '+Math.min(...replaceable)+' minute(s) de jeu au plus tôt, si un joueur éligible est disponible.';
 else if((sh.redCards||[]).some(c=>c.until===null))clockNote='Rouge définitif : aucun remplacement autorisé pour cette exclusion.';
 const scoreNote=margin>0?'tu mènes de '+margin+' point(s)':margin<0?'tu es '+(typeof accordManager==='function'?accordManager('mené','menée'):'mené')+' de '+(-margin)+' point(s)':'le score est à égalité';
 const recommended=[
  {kind:'attack',value:attack,reason:attackWhy},
  {kind:'defence',value:defence,reason:defenceWhy}
 ];
 const suggestions=recommended.filter(s=>s.value!==(s.kind==='attack'?l.tactics[side]:l.defences[side]));
 // Le plan général peut déjà correspondre au conseil, sans que les zones
 // locales le suivent : le manager doit voir ces conflits même sans conseil global.
 const localZones=playbookRules(l)?l.playbooks[side].zones:null;
 const zoneSuggestions=localZones?recommended.filter(s=>Object.values(localZones).some(z=>z[s.kind]!=='inherit'&&z[s.kind]!==s.value)):[];
 return {ours:ours.length,theirs:theirs.length,difference,remaining,scoreNote,weather:l.weather,clockNote,suggestions,zoneSuggestions};
}
// V22: aperçus contrefactuels en lecture seule fondés sur les coefficients du moteur.
// Pas de simulation aléatoire, de prévision de résultat ni de changement de consigne.
function numericalAdviceModel(l,kind,plan){
 if(!tacticalRules(l))return null;
 const side=l.userSide,shadow=Object.create(l);
 shadow.tactics=[...l.tactics];shadow.defences=[...l.defences];
 if(kind==='attack'){
  if(!Object.hasOwn(TACTICS,plan))return null;
  shadow.tactics[side]=plan;shadow.possession=side;
  const actual=effectiveAttack(shadow,side),range=ATTACK_EFFECTS[actual].gain;
  const defence=defensivePlan(shadow,1-side),shift=defence==='pression'?4:defence==='prudente'?-4:0;
  return {actual,minimum:Math.max(3,range[0]+shift),maximum:range[1]+shift,
   handling:handFaultProbability(shadow,side),kicking:openKickProbability(shadow,side),
   fatigue:tacticalLoad(shadow,side)};
 }
 if(kind==='defence'){
  if(!Object.hasOwn(DEFENCES,plan))return null;
  shadow.defences[side]=plan;shadow.possession=1-side;
  const actual=effectiveDefence(shadow,side);
  return {actual,penalty:tacticalPenaltyAdjustment(shadow,side),
   fatigue:tacticalLoad(shadow,side),
   cover:actual==='prudente'?'Profondeur mieux protégée':
         actual==='pression'?'Plus de grands gains possibles si la montée est battue':
         'Compromis de couverture'};
 }
 return null;
}
function numericalAdviceComparison(l,suggestion){
 if(!suggestion||!['attack','defence'].includes(suggestion.kind))return '';
 const side=l.userSide,oldPlan=suggestion.kind==='attack'?l.tactics[side]:l.defences[side];
 const current=numericalAdviceModel(l,suggestion.kind,oldPlan);
 const proposed=numericalAdviceModel(l,suggestion.kind,suggestion.value);
 if(!current||!proposed)return '';
 const percent=x=>(x*100).toFixed(1).replace('.',',')+' %';
 const index=x=>x.toFixed(2).replace('.',',');
 const points=x=>(x>0?'+':x<0?'−':'')+Math.abs(x*100).toFixed(1).replace('.',',')+' point(s)';
 const zone=playbookRules(l)?l.playbooks[side].zones[fieldZone(side,l.territory)]:null;
 const override=zone&&zone[suggestion.kind]!=='inherit';
 const same=current.actual===proposed.actual;
 const rows=suggestion.kind==='attack'?
  [['Mètres par progression réussie',current.minimum+'–'+current.maximum+' m',proposed.minimum+'–'+proposed.maximum+' m'],
   ['Risque de faute de main par séquence',percent(current.handling),percent(proposed.handling)],
   ['Propension au jeu au pied dans cette zone',percent(current.kicking),percent(proposed.kicking)],
   ['Indice de dépense offensive',index(current.fatigue),index(proposed.fatigue)]]:
  [['Risque de pénalité : ajustement du moteur',points(current.penalty),points(proposed.penalty)],
   ['Indice de dépense défensive',index(current.fatigue),index(proposed.fatigue)],
   ['Couverture de la profondeur',current.cover,proposed.cover]];
 const oldLabel=suggestion.kind==='attack'?TACTICS[oldPlan][0]:DEFENCES[oldPlan][0];
 const newLabel=suggestion.kind==='attack'?TACTICS[suggestion.value][0]:DEFENCES[suggestion.value][0];
 return '<div class="advice-comparison" aria-label="Comparaison tactique entre la consigne actuelle et celle du staff">'
 +'<p class="help">Comparaison dans la zone actuelle : <strong>'+oldLabel+'</strong> → <strong>'+newLabel+'</strong>.</p>'
 +rows.map(([label,currentValue,proposedValue])=>'<div class="advice-comparison-row"><span>'+label+'</span><span>'+currentValue+' → <strong>'+proposedValue+'</strong></span></div>').join('')
 +(override?'<p class="help">Le carnet de jeu impose déjà un plan local dans cette zone : les effets affichés restent identiques tant que cette priorité est active.</p>':'')
 +(same&&!override?'<p class="help">Dans cette zone, le moteur conserve les mêmes effets pour ces deux choix.</p>':'')
 +'<p class="help">Valeurs et indices du moteur fictif, à situation de jeu identique : ce ne sont ni des statistiques réelles ni des prédictions de score. Une autre zone, la possession ou les qualités des joueurs peuvent changer les effets.</p>'
 +'</div>';
}
// V23 : identifier par zone les priorités locales qui neutralisent le conseil.
function numericalAdviceZoneControls(l,suggestion){
 if(!playbookRules(l)||!suggestion||!['attack','defence'].includes(suggestion.kind))return '';
 const side=l.userSide,zones=l.playbooks[side].zones;
 const options=suggestion.kind==='attack'?TACTICS:DEFENCES;
 const conflicts=Object.entries(FIELD_ZONES).filter(([zone])=>{
  const local=zones[zone][suggestion.kind];
  return local!=='inherit'&&local!==suggestion.value;
 });
 if(!conflicts.length)return '';
 const here=fieldZone(side,l.territory);
 const canApply=l.paused&&!l.finished&&!presentationPending(l);
 return `<div class="advice-local-zones" aria-label="Consignes locales prioritaires">
 <p class="help"><strong>Priorité du carnet de jeu :</strong> les zones suivantes remplacent le plan principal. Le conseil du staff ne s’y applique pas automatiquement.</p>`
 +conflicts.map(([zone,title])=>{
  const current=zones[zone][suggestion.kind],action=suggestion.kind==='attack'?'attaque':'défense';
  return `<div class="advice-local-zone"><div><strong>${title}${zone===here?' · zone actuelle':''}</strong>
   <p class="help">${action[0].toUpperCase()+action.slice(1)} locale : ${options[current][0]} ; le staff conseille ${options[suggestion.value][0]}. Cette priorité locale neutralise le conseil dans cette zone.</p></div>
   <button class="small" onclick="applyNumericalZoneAdvice('${suggestion.kind}','${zone}','${suggestion.value}')" ${canApply?'':'disabled'}>Adapter cette zone</button></div>`;
 }).join('')
 +`<p class="help">Chaque bouton modifie uniquement la consigne locale indiquée, après ton clic. Le plan principal et les autres zones ne changent pas.</p></div>`;
}
// V24 : comparaison simultanée et sans mutation des quatre zones du terrain.
// Les points repères sont au milieu de chaque secteur depuis notre propre en-but.
const FOUR_ZONE_SAMPLE={sortie:12,construction:36,pression:64,marque:90};
function fourZoneTacticalPreview(l){
 if(!l||!playbookRules(l)||![0,1].includes(l.userSide))return [];
 const side=l.userSide;
 return Object.entries(FIELD_ZONES).map(([zone,label])=>{
  const own=FOUR_ZONE_SAMPLE[zone],territory=side===0?own:100-own;
  const sample=Object.create(l);sample.territory=territory;
  const attack=numericalAdviceModel(sample,'attack',l.tactics[side]);
  const defence=numericalAdviceModel(sample,'defence',l.defences[side]);
  if(!attack||!defence)return null;
  const local=l.playbooks[side].zones[zone];
  return {zone,label,own,territory,current:fieldZone(side,l.territory)===zone,
   attack,defence,attackLocal:local.attack!=='inherit',defenceLocal:local.defence!=='inherit'};
 }).filter(Boolean);
}
function fourZoneTacticalPanel(l){
 const zones=fourZoneTacticalPreview(l);if(zones.length!==4)return '';
 const percent=n=>(n*100).toFixed(1).replace('.',',')+' %';
 const index=n=>n.toFixed(2).replace('.',',');
 const points=n=>(n>0?'+':n<0?'−':'')+Math.abs(n*100).toFixed(1).replace('.',',')+' pt';
 return `<div class="four-zone-preview" aria-label="Comparaison tactique des quatre zones">
 <h3>Ton plan sur les quatre zones</h3>
 <p class="help">Aperçu comparatif en lecture seule, calculé à 12, 36, 64 et 90 m de ton en-but. Une consigne locale prioritaire est signalée. Les chiffres proviennent du moteur fictif, sans prédire le résultat.</p>
 <div class="four-zone-scroll"><table><thead><tr><th scope="col">Zone</th><th scope="col">Attaque</th><th scope="col">Défense</th></tr></thead><tbody>
 ${zones.map(z=>`<tr class="${z.current?'four-zone-current':''}">
  <th scope="row">${z.label}${z.current?' · ballon ici':''}<small>Repère : ${z.own} m depuis ton en-but</small></th>
  <td><strong>${TACTICS[z.attack.actual][0]}</strong> <small>${z.attackLocal?'Consigne locale':'Plan général'}</small>
   <span>Gain si progression réussie : ${z.attack.minimum}–${z.attack.maximum} m</span>
   <span>Faute de main / séquence : ${percent(z.attack.handling)}</span>
   <span>Jeu au pied : ${percent(z.attack.kicking)}</span>
   <span>Indice de fatigue offensive : ${index(z.attack.fatigue)}</span></td>
  <td><strong>${DEFENCES[z.defence.actual][0]}</strong> <small>${z.defenceLocal?'Consigne locale':'Plan général'}</small>
   <span>Risque de pénalité, ajustement : ${points(z.defence.penalty)}</span>
   <span>Couverture : ${z.defence.cover}</span>
   <span>Indice de fatigue défensive : ${index(z.defence.fatigue)}</span></td>
 </tr>`).join('')}</tbody></table></div>
 ${fourZoneWhatIfPanel(l)}
 ${fourZoneDoubleWhatIfPanel(l)}
 <p class="help">Les valeurs correspondent à quatre situations représentatives indépendantes : tu attaques avec le ballon, ou tu défends face à la possession adverse. Elles peuvent varier selon le territoire exact, la météo et les joueurs. Modifier une tactique exige toujours une action explicite dans le carnet de jeu.</p>
 </div>`;
}
// V25 : sélection locale éphémère pour un scénario de comparaison, jamais sauvegardée.
let fourZonePreviewChoice={zone:'sortie',kind:'attack',plan:''};
function setFourZonePreviewChoice(field,value){
 const l=S?.live;
 if(!l||!playbookRules(l))return false;
 if(field==='zone'){
  if(!Object.hasOwn(FIELD_ZONES,value))return false;
  fourZonePreviewChoice={...fourZonePreviewChoice,zone:value,plan:''};
  if(fourZoneSecondChoice.zone===value){
   fourZoneSecondChoice={...fourZoneSecondChoice,zone:Object.keys(FIELD_ZONES).find(zone=>zone!==value),plan:''};
  }
 }else if(field==='kind'){
  if(!['attack','defence'].includes(value))return false;
  fourZonePreviewChoice={...fourZonePreviewChoice,kind:value,plan:''};
 }else if(field==='plan'){
  const plans=fourZonePreviewChoice.kind==='attack'?TACTICS:DEFENCES;
  if(value!==''&&value!=='inherit'&&!Object.hasOwn(plans,value))return false;
  fourZonePreviewChoice={...fourZonePreviewChoice,plan:value};
 }else return false;
 render();
 return true;
}
function fourZoneWhatIf(l,choice=fourZonePreviewChoice){
 if(!l||!playbookRules(l)||![0,1].includes(l.userSide)||!choice||
  !Object.hasOwn(FIELD_ZONES,choice.zone)||!['attack','defence'].includes(choice.kind))return null;
 const allowed=choice.kind==='attack'?TACTICS:DEFENCES;
 if(choice.plan===''||choice.plan!=='inherit'&&!Object.hasOwn(allowed,choice.plan))return null;
 const original=fourZoneTacticalPreview(l).find(z=>z.zone===choice.zone);
 if(!original)return null;
 const side=l.userSide,local=l.playbooks[side].zones[choice.zone];
 const shadow=Object.create(l);
 shadow.territory=original.territory;
 shadow.playbooks=[...l.playbooks];
 shadow.playbooks[side]={...l.playbooks[side],zones:{...l.playbooks[side].zones,
  [choice.zone]:{...local,[choice.kind]:choice.plan}}};
 const alternate=numericalAdviceModel(shadow,choice.kind,choice.kind==='attack'?l.tactics[side]:l.defences[side]);
 if(!alternate)return null;
 return {zone:choice.zone,label:original.label,kind:choice.kind,plan:choice.plan,
  previous:original[choice.kind],alternate,previousSource:local[choice.kind]==='inherit'?'Plan général':'Consigne locale',
  alternateSource:choice.plan==='inherit'?'Plan général':'Consigne locale',
  unchangedZones: Object.keys(FIELD_ZONES).filter(zone=>zone!==choice.zone)};
}
function fourZoneWhatIfPanel(l){
 if(!l||!playbookRules(l))return '';
 const selection=fourZonePreviewChoice;
 const zone=Object.hasOwn(FIELD_ZONES,selection.zone)?selection.zone:'sortie';
 const kind=['attack','defence'].includes(selection.kind)?selection.kind:'attack';
 const choices=kind==='attack'?TACTICS:DEFENCES;
 const plan=selection.plan==='inherit'||Object.hasOwn(choices,selection.plan)?selection.plan:'';
 const scenario=fourZoneWhatIf(l,{zone,kind,plan});
 const percent=n=>(n*100).toFixed(1).replace('.',',')+' %';
 const index=n=>n.toFixed(2).replace('.',',');
 const points=n=>(n>0?'+':n<0?'−':'')+Math.abs(n*100).toFixed(1).replace('.',',')+' point(s)';
 const rows=scenario?(kind==='attack'?[
  ['Plan réellement appliqué',TACTICS[scenario.previous.actual][0],TACTICS[scenario.alternate.actual][0]],
  ['Mètres par progression réussie',scenario.previous.minimum+'–'+scenario.previous.maximum+' m',scenario.alternate.minimum+'–'+scenario.alternate.maximum+' m'],
  ['Risque de faute de main par séquence',percent(scenario.previous.handling),percent(scenario.alternate.handling)],
  ['Propension au jeu au pied',percent(scenario.previous.kicking),percent(scenario.alternate.kicking)],
  ['Indice de fatigue offensive',index(scenario.previous.fatigue),index(scenario.alternate.fatigue)]
 ]:[
  ['Plan réellement appliqué',DEFENCES[scenario.previous.actual][0],DEFENCES[scenario.alternate.actual][0]],
  ['Risque de pénalité : ajustement du modèle',points(scenario.previous.penalty),points(scenario.alternate.penalty)],
  ['Couverture de profondeur',scenario.previous.cover,scenario.alternate.cover],
  ['Indice de fatigue défensive',index(scenario.previous.fatigue),index(scenario.alternate.fatigue)]
 ]):[];
 const same=rows.length&&rows.every(row=>row[1]===row[2]);
 return `<section class="four-zone-whatif" aria-label="Comparaison avant après d'une consigne alternative">
  <h4>Et si tu changeais une seule zone ?</h4>
  <p class="help">Compare une hypothèse pour l'attaque ou la défense, sans toucher à ton match ni à la carrière.</p>
  <div class="four-zone-whatif-selects">
   <label>Zone à comparer<select aria-label="Zone à comparer" onchange="setFourZonePreviewChoice('zone',this.value)">
    ${Object.entries(FIELD_ZONES).map(([k,label])=>`<option value="${k}" ${zone===k?'selected':''}>${label}</option>`).join('')}</select></label>
   <label>Type de consigne<select aria-label="Type de consigne" onchange="setFourZonePreviewChoice('kind',this.value)">
    <option value="attack" ${kind==='attack'?'selected':''}>Attaque</option>
    <option value="defence" ${kind==='defence'?'selected':''}>Défense</option></select></label>
   <label>Consigne alternative<select aria-label="Consigne alternative" onchange="setFourZonePreviewChoice('plan',this.value)">
    <option value="" ${!plan?'selected':''}>Choisir un scénario</option>
    <option value="inherit" ${plan==='inherit'?'selected':''}>Suivre le plan général</option>
    ${Object.entries(choices).map(([key,[label]])=>`<option value="${key}" ${plan===key?'selected':''}>${label}</option>`).join('')}</select></label>
  </div>
  ${scenario?`<p class="help">${FIELD_ZONES[zone]} : actuel (${scenario.previousSource}) contre hypothèse (${scenario.alternateSource}). Seule cette zone est modifiée dans le calcul fictif.</p>
   <div class="four-zone-scroll"><table class="four-zone-whatif-table"><thead><tr><th scope="col">Effet du moteur</th><th scope="col">Avant</th><th scope="col">Après (aperçu)</th></tr></thead><tbody>
    ${rows.map(([label,before,after])=>`<tr><th scope="row">${label}</th><td>${before}</td><td>${after}</td></tr>`).join('')}</tbody></table></div>
   ${same?'<p class="help">Aucun écart : les deux scénarios produisent les mêmes effets pour cette zone.</p>':''}`:
   '<p class="help">Choisis une consigne alternative pour afficher ses effets, sans modification réelle.</p>'}
  <p class="help">Indices et coefficients du moteur fictif, à situation identique : ce ne sont ni des statistiques observées ni une prédiction de score. Aucun scénario n'est appliqué automatiquement ; les consignes réelles se modifient dans le carnet de jeu par action explicite.</p>
 </section>`;
}
// V26 : comparer deux hypothèses dans des zones DISTINCTES sur une copie de match.
// Les coefficients de deux secteurs ne s'additionnent pas : ce sont deux situations indépendantes.
let fourZoneSecondChoice={zone:'construction',kind:'defence',plan:''};
function setFourZoneSecondChoice(field,value){
 const l=S?.live;
 if(!l||!playbookRules(l))return false;
 if(field==='zone'){
  if(!Object.hasOwn(FIELD_ZONES,value)||value===fourZonePreviewChoice.zone)return false;
  fourZoneSecondChoice={...fourZoneSecondChoice,zone:value,plan:''};
 }else if(field==='kind'){
  if(!['attack','defence'].includes(value))return false;
  fourZoneSecondChoice={...fourZoneSecondChoice,kind:value,plan:''};
 }else if(field==='plan'){
  const allowed=fourZoneSecondChoice.kind==='attack'?TACTICS:DEFENCES;
  if(value!==''&&value!=='inherit'&&!Object.hasOwn(allowed,value))return false;
  fourZoneSecondChoice={...fourZoneSecondChoice,plan:value};
 }else return false;
 render();
 return true;
}
function fourZoneDoubleWhatIf(l,firstChoice=fourZonePreviewChoice,secondChoice=fourZoneSecondChoice){
 if(!l||!playbookRules(l)||![0,1].includes(l.userSide)||!firstChoice||!secondChoice
  ||firstChoice.zone===secondChoice.zone)return null;
 const first=fourZoneWhatIf(l,firstChoice),second=fourZoneWhatIf(l,secondChoice);
 if(!first||!second)return null;
 const side=l.userSide,base=fourZoneTacticalPreview(l);
 // On clone le carnet une seule fois et on applique les deux hypothèses à cette copie.
 const simulation=Object.create(l);
 simulation.playbooks=[...l.playbooks];
 const zones={...l.playbooks[side].zones};
 for(const change of [first,second]){
  zones[change.zone]={...zones[change.zone],[change.kind]:change.plan};
 }
 simulation.playbooks[side]={...l.playbooks[side],zones};
 const changes=[first,second].map(change=>{
  const zone=base.find(item=>item.zone===change.zone);
  if(!zone)return null;
  const shadow=Object.create(simulation);shadow.territory=zone.territory;
  const plan=change.kind==='attack'?l.tactics[side]:l.defences[side];
  const after=numericalAdviceModel(shadow,change.kind,plan);
  if(!after)return null;
  return {zone:change.zone,label:zone.label,kind:change.kind,plan:change.plan,
   before:zone[change.kind],after,
   beforeSource:change.previousSource,afterSource:change.alternateSource};
 });
 if(changes.some(change=>!change))return null;
 return {changes,unchangedZones:base.filter(zone=>!changes.some(change=>change.zone===zone.zone)).map(zone=>zone.zone)};
}
function fourZoneDoubleWhatIfPanel(l){
 if(!l||!playbookRules(l))return '';
 const first=fourZoneWhatIf(l);
 const selected=fourZoneSecondChoice;
 const zones=Object.keys(FIELD_ZONES).filter(zone=>zone!==fourZonePreviewChoice.zone);
 const zone=zones.includes(selected.zone)?selected.zone:zones[0];
 const kind=['attack','defence'].includes(selected.kind)?selected.kind:'defence';
 const options=kind==='attack'?TACTICS:DEFENCES;
 const plan=selected.plan==='inherit'||Object.hasOwn(options,selected.plan)?selected.plan:'';
 const combined=fourZoneDoubleWhatIf(l,fourZonePreviewChoice,{zone,kind,plan});
 const percent=value=>(value*100).toFixed(1).replace('.',',')+' %';
 const index=value=>value.toFixed(2).replace('.',',');
 const points=value=>(value>0?'+':value<0?'−':'')+Math.abs(value*100).toFixed(1).replace('.',',')+' point(s)';
 const rows=change=>change.kind==='attack'?[
  ['Plan effectif',TACTICS[change.before.actual][0],TACTICS[change.after.actual][0]],
  ['Gain par progression réussie',change.before.minimum+'–'+change.before.maximum+' m',change.after.minimum+'–'+change.after.maximum+' m'],
  ['Faute de main par séquence',percent(change.before.handling),percent(change.after.handling)],
  ['Jeu au pied',percent(change.before.kicking),percent(change.after.kicking)],
  ['Indice de fatigue offensive',index(change.before.fatigue),index(change.after.fatigue)]
 ]:[
  ['Plan effectif',DEFENCES[change.before.actual][0],DEFENCES[change.after.actual][0]],
  ['Pénalité : ajustement du modèle',points(change.before.penalty),points(change.after.penalty)],
  ['Couverture défensive',change.before.cover,change.after.cover],
  ['Indice de fatigue défensive',index(change.before.fatigue),index(change.after.fatigue)]
 ];
 const tradeoffs=combined?combined.changes.map(change=>{
  if(change.kind==='attack'){
   const before=change.before,after=change.after;
   const gain=after.maximum>before.maximum?'plus de mètres possibles':after.maximum<before.maximum?'moins de mètres possibles':'même plafond de mètres';
   const hands=after.handling>before.handling?'risque de faute de main accru':after.handling<before.handling?'risque de faute de main réduit':'risque de faute de main inchangé';
   const effort=after.fatigue>before.fatigue?'fatigue offensive accrue':after.fatigue<before.fatigue?'fatigue offensive réduite':'fatigue offensive inchangée';
   return `${change.label} : ${gain}, ${hands}, ${effort}.`;
  }
  const before=change.before,after=change.after;
  const penalty=after.penalty>before.penalty?'ajustement de pénalité accru':after.penalty<before.penalty?'ajustement de pénalité réduit':'ajustement de pénalité inchangé';
  const effort=after.fatigue>before.fatigue?'fatigue défensive accrue':after.fatigue<before.fatigue?'fatigue défensive réduite':'fatigue défensive inchangée';
  return `${change.label} : ${penalty}, ${effort} ; couverture : ${after.cover}.`;
 }):[];
 return `<section class="four-zone-double" aria-label="Aperçu de deux ajustements tactiques combinés">
  <h4>Deux ajustements, deux zones</h4>
  <p class="help">Choisis d’abord la première hypothèse ci-dessus, puis une deuxième zone distincte. Les deux consignes sont évaluées ensemble sur une copie temporaire du carnet de jeu.</p>
  <div class="four-zone-whatif-selects">
   <label>Deuxième zone<select aria-label="Deuxième zone" onchange="setFourZoneSecondChoice('zone',this.value)">
    ${zones.map(key=>`<option value="${key}" ${zone===key?'selected':''}>${FIELD_ZONES[key]}</option>`).join('')}</select></label>
   <label>Deuxième type de consigne<select aria-label="Deuxième type de consigne" onchange="setFourZoneSecondChoice('kind',this.value)">
    <option value="attack" ${kind==='attack'?'selected':''}>Attaque</option>
    <option value="defence" ${kind==='defence'?'selected':''}>Défense</option></select></label>
   <label>Deuxième consigne alternative<select aria-label="Deuxième consigne alternative" onchange="setFourZoneSecondChoice('plan',this.value)">
    <option value="" ${!plan?'selected':''}>Choisir un scénario</option>
    <option value="inherit" ${plan==='inherit'?'selected':''}>Suivre le plan général</option>
    ${Object.entries(options).map(([key,[label]])=>`<option value="${key}" ${plan===key?'selected':''}>${label}</option>`).join('')}</select></label>
  </div>
  ${combined?`<div class="four-zone-double-grid">
   ${combined.changes.map((change,i)=>`<article class="four-zone-double-item">
    <h5>${i+1}. ${change.label} — ${change.kind==='attack'?'attaque':'défense'}</h5>
    <p class="help">Avant : ${change.beforeSource}. Après : ${change.afterSource}.</p>
    <div class="four-zone-scroll"><table class="four-zone-whatif-table"><thead><tr><th scope="col">Effet du moteur</th><th scope="col">Avant</th><th scope="col">Après (aperçu)</th></tr></thead><tbody>
     ${rows(change).map(([label,before,after])=>`<tr><th scope="row">${label}</th><td>${before}</td><td>${after}</td></tr>`).join('')}</tbody></table></div>
   </article>`).join('')}</div>
   <div class="four-zone-double-tradeoffs"><strong>Compromis dans les deux secteurs</strong>
    ${tradeoffs.map(line=>`<p class="help">${line}</p>`).join('')}</div>`:
   `<p class="help">${!first?'Choisis d’abord une première consigne alternative.':'Choisis une deuxième consigne alternative pour voir le scénario à deux zones.'}</p>`}
  <p class="help">Les zones sont distinctes : les risques et indices de fatigue ne sont pas additionnés en une probabilité ou un résultat global. Les valeurs proviennent du moteur fictif à des positions représentatives. Aucune sélection ne modifie tes tactiques ni ta sauvegarde.</p>
 </section>`;
}
function numericalAdvicePanel(l){
 const advice=numericalStaffAdvice(l);if(!advice)return '';
 const canApply=l.paused&&!presentationPending(l),text=advice.difference<0?'INFÉRIORITÉ':'SUPÉRIORITÉ';
 return `<section class="card numerical-advice" aria-label="Conseils tactiques en déséquilibre numérique">
  <div class="cardtitle"><h2>Le conseil du staff</h2><span class="tag">${text} · ${advice.ours} CONTRE ${advice.theirs}</span></div>
  <p>Sur le terrain : <strong>${advice.ours} contre ${advice.theirs}</strong> · ${advice.scoreNote} · ${advice.weather} · ${advice.remaining} min restantes au temps réglementaire.</p>
  ${advice.clockNote?`<p class="help">${advice.clockNote}</p>`:''}
  ${advice.suggestions.length?advice.suggestions.map(s=>`<div class="staff-suggestion">
   <div><strong>${s.kind==='attack'?'Attaque':'Défense'} : ${s.kind==='attack'?TACTICS[s.value][0]:DEFENCES[s.value][0]}</strong><p>${s.reason}</p>${numericalAdviceComparison(l,s)}${numericalAdviceZoneControls(l,s)}</div>
   <button class="small" onclick="applyNumericalAdvice('${s.kind}','${s.value}')" ${canApply?'':'disabled'}>Appliquer cette consigne</button>
  </div>`).join(''):'<p class="help">Tes consignes générales correspondent déjà aux recommandations du staff.</p>'}
  ${(advice.zoneSuggestions||[]).filter(s=>!advice.suggestions.some(a=>a.kind===s.kind)).map(s=>`<div class="staff-suggestion"><div><strong>${s.kind==='attack'?'Attaque':'Défense'} : ton plan principal correspond au conseil du staff.</strong>${numericalAdviceZoneControls(l,s)}</div></div>`).join('')}
  <p class="help">${canApply?'À toi de choisir.':'Mets le match en pause pour appliquer une recommandation.'} Les consignes par zone du carnet de jeu restent prioritaires. Aucun ajustement automatique.</p>
 </section>`;
}
function applyNumericalAdvice(kind,value){
 const l=S?.live;
 if(!l||!l.paused||l.finished||presentationPending(l))return false;
 const advice=numericalStaffAdvice(l);
 if(!advice||!advice.suggestions.some(s=>s.kind===kind&&s.value===value))return false;
 if(kind==='attack')setLiveTactic(value);
 else if(kind==='defence')setLiveDefence(value);
 else return false;
 return true;
}

// Native opponent AI V65: deterministic choice from observable current-match facts.
// No new engine, random calls, or persistent schema; legacy matches keep their own plans.
function opponentAttackDecision(l,side){
 if(!l||!tacticalRules(l)||side===l.userSide||![0,1].includes(side))return null;
 const minute=matchMinute(l),remaining=Math.max(0,80-minute),margin=l.score[side]-l.score[1-side];
 const active=activePlayers(l,side),fitness=active.length?mean(active.map(p=>p.condition)):0;
 const own=l.tacticalStats?.[side],other=l.tacticalStats?.[1-side];
 const turnovers=own?.handErrors||0,attempts=own?.carries||0,advances=own?.advances||0;
 const pass=unit(l,side,'pass',p=>p.fam>=4),speed=unit(l,side,'speed',p=>p.fam>=4);
 const power=unit(l,side,'power',p=>p.fam<=3);
 let plan='equilibre',reason='équilibre entre conservation et progression';
 if(fitness<58) {plan='occupation';reason='préserver les joueurs fatigués';}
 else if(l.weather==='Pluie'&&(turnovers>=2||l.tactics[side]==='large')){plan='conquete';reason='réduire les risques de faute de main sous la pluie';}
 else if(margin<=-7&&remaining<=22&&fitness>=68&&speed+pass>power*1.65){plan='large';reason='tenter des espaces avant la fin';}
 else if(margin>=7&&remaining<=24){plan='occupation';reason='protéger le terrain et limiter le risque';}
 else if(attempts>=6&&advances/attempts<.35){plan=power>=pass?'conquete':'large';reason='corriger un manque de progression';}
 else if(other?.kicks>=(jeuPiedRules(l)?JEU_PIED.adverseTape:5)&&power>pass+7){plan='conquete';reason='reprendre la maîtrise au près';}
 return {plan,reason,remaining,margin,fitness};
}
function adaptOpponentAttack(l,side){
 const choice=opponentAttackDecision(l,side);
 if(!choice||!l.tactics||l.tactics[side]===choice.plan)return false;
 l.tactics[side]=choice.plan;
 addEvent(l,`${S.clubs[l.pair[side]].abbr} ajuste son attaque : ${TACTICS[choice.plan][0].toLowerCase()} (${choice.reason}).`,'tactic',{team:side});
 return true;
}
