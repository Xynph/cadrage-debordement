'use strict';
// Mots du bandeau sous le terrain 2D (30/12/2026) : phrases des essais, tirs au but, cartons et pénalités selon le moment
// du match, et enjeu des dix dernières minutes serrées. Réécriture à l'AFFICHAGE : lecture seule du journal déjà montré,
// aucun tirage, aucune écriture ; le texte du journal, le match et son rejeu ne changent pas.
//
// Variété (demande de Léo) : chaque situation a ses tournures ; une tournure ne revient pas dans un match tant que
// d'autres conviennent, et le point de départ avance d'un match à l'autre (`numero` : rang du match dans la carrière).
// Une phrase ne dépend que des faits qui la précèdent : même partie rechargée, même texte ; elle ne change plus ensuite.
//
// Une tournure est un texte, ou [texte, condition] quand elle n'est vraie que dans certains cas. Repères : {n} auteur,
// {dn} « de » + auteur, {c} son équipe, {dc} « de » + équipe, {a} l'autre ({da}), {p} l'autre joueur, {q} celui qui joue vite, {g} distance, {e} écart, {s} points de chacun à égalité, {quand} moment de la fin.
const MINUTE_FIN=70,ECART_SERRE=7,SIRENE=80;

const ESSAIS={
 ouvre:{pas:1,mots:['Essai {dn} : {c} ouvre le score','{n} marque les premiers points du match','Premier essai de la rencontre, signé {n}','{n} débloque le tableau d’affichage',
  '{n} va marquer et lance {c}','Les premiers points sont pour {c}, essai {dn}',['{c} frappe d’entrée avec {n}',f=>f.m<=10],['Enfin des points ! {n} aplatit',f=>f.m>=18],'0 à 0 jusque-là : {n} trouve la ligne']},
 devant:{pas:2,mots:['Essai {dn} : {c} passe devant','{c} prend les commandes grâce à {n}',['{n} renverse le score',f=>f.avant<0],['L’avantage change de camp avec {n}',f=>f.avant<0],'{n} marque, {a} est mené',
  ['{c} repasse devant avec {n}',f=>f.dejaMene],'Cette fois {c} mène : essai {dn}','{n} donne l’avantage aux siens',['{a} menait, {n} a tout changé',f=>f.avant<0],'{e} d’avance pour {c} après l’essai {dn}','{n} aplatit et {c} vire en tête','Essai {dn}, et c’est {c} qui mène','{a} passe derrière sur un essai {dn}','{c} est devant, {n} a marqué']},
 devantFin:{pas:1,mots:['{n} fait passer {c} devant {quand} !','Quel moment ! {n} marque et {c} mène','{c} arrache l’avantage {quand}, essai {dn}','{n} marque {quand} : {c} est devant','Il restait si peu de temps : {n} marque, {c} mène']},
 egal:{pas:1,mots:['Essai {dn} : les deux équipes à égalité','{n} remet {c} à hauteur','{c} revient à {s} partout avec {n}','Tout est à refaire : {n} égalise','{n} marque, plus rien ne sépare les deux équipes','Égalité ! {n} a trouvé la ligne']},
 egalFin:{pas:1,mots:['{n} égalise {quand} !','{c} s’accroche jusqu’au bout : essai {dn}, égalité','Égalité {quand} : {n} a marqué','{s} partout {quand}, essai {dn}']},
 creuse:{pas:3,mots:[['Essai {dn} : {c} prend le large',f=>f.apres>=15],'{c} mène maintenant de {e}, essai {dn}',['{n} enfonce le clou',f=>f.apres>=13],['{n} donne de l’air à {c}',f=>f.avant<=7],['Nouvel essai pour {c}, signé {n}',f=>f.essais>=1],
  '{n} marque, l’écart passe à {e}',['{c} ne s’arrête plus : {n} marque à son tour',f=>f.essais>=3],['{a} cède encore, {n} aplatit',f=>f.essais>=1],'{n} creuse l’écart',['Encore {c} ! {n} va au bout',f=>f.suite],'{e} d’avance : {n} a marqué pour {c}','{n} alourdit la marque','Essai {dn}, {a} est à {e}',['{c} se met à l’abri d’un essai transformé grâce à {n}',f=>f.avant<=7&&f.apres>7],'Au tour {dn} d’aplatir pour {c}','{n} perce la défense, {c} s’envole un peu plus']},
 reduit:{pas:3,mots:['Essai {dn} : {c} revient à {e}',['{n} relance {c}',f=>f.avant>=-21],['{c} n’a pas dit son dernier mot, essai {dn}',f=>f.m>=25],'{n} réduit l’écart','{c} se rapproche grâce à {n}','{n} marque, {c} garde {e} de retard',['{c} réagit : {n} aplatit',f=>f.reponse],
  ['{n} sauve l’honneur',f=>f.essais===0&&f.apres<=-20&&f.m>=60],['{c} tient enfin son essai avec {n}',f=>f.essais===0&&f.m>=30],['{a} voit revenir {c} : essai {dn}',f=>f.apres>=-10],['{n} redonne espoir à {c}',f=>f.apres>=-14&&f.m>=50],'{n} trouve la ligne, {c} à {e}','Essai pour {c} : {n} raccourcit la distance','{a} encaisse un essai {dn}','{n} fait remonter {c} à {e}']},
 // Faits propres à l'essai : pour varier aussi ce que l'on raconte.
 jeune:{pas:1,mots:['Premier essai officiel {dn} avec nous !','{n} n’oubliera pas cette minute : premier essai officiel','Formé chez nous, {n} marque son premier essai officiel','{age} ans, formé au club : premier essai officiel {dn}']},
 bonus:{pas:1,mots:['L’essai du bonus pour {c}, signé {n}','{n} apporte le bonus offensif à {c}','{c} tient le bonus offensif grâce à {n}','Essai {dn} : {c} entre dans le bonus offensif','Avec {n}, {c} a le bonus offensif en main','{n} marque : bonus offensif, si {c} tient']},
 double:{pas:1,mots:['Doublé {dn}','{n} remet ça : deuxième essai','Encore {n} ! Deux essais pour lui','Et de deux pour {n}','{n} récidive pour {c}','{n} marque son deuxième essai du match']},
 triple:{pas:1,mots:['Triplé {dn} !','{n} marque pour la troisième fois','Et de trois pour {n}','Trois essais à lui seul : {n}']},
 course:{pas:1,mots:['{n} s’échappe sur {d} mètres et marque','Parti de loin, {n} va au bout','{d} mètres de course et l’essai pour {n}','Personne ne rattrape {n}',['{n} traverse le terrain et aplatit',f=>f.d>=60],'{n} prend tout le monde de vitesse','{n} file à l’essai, {a} est pris de court','Une percée de {d} mètres, conclue par {n}','{n} voit l’espace et ne s’arrête qu’à la ligne']},
 maul:{pas:1,mots:['{c} avance groupé, {n} aplatit','{c} fait parler son ballon porté, essai {dn}','Essai du paquet : {n} à la conclusion','{n} marque derrière un ballon porté','Les avants poussent, {n} marque pour {c}','{a} recule sur le ballon porté, essai {dn}','Personne n’arrête le ballon porté, {n} conclut','Porté par ses avants, {n} aplatit']},
 melee:{pas:1,mots:['La mêlée avance, {n} marque','{n} marque au sortir de la mêlée','{c} transforme sa mêlée en essai avec {n}','Mêlée, départ, essai : {n} a marqué']}
};
const penal=f=>!f.drop;
const BUTS={
 ouvre:{pas:1,mots:['{n} ouvre le score au pied',['Pénalité {dn}, {c} débloque le score',penal],'Premiers points du match, au pied, pour {n}',['Trois points d’entrée pour {n}',f=>f.m<=12],'Trois points pour commencer : {n}','{c} mène 3 à 0, merci {n}','{n} met {c} sur les rails','{c} marque en premier, par le pied {dn}','Le compteur est ouvert : {n} a visé juste']},
 devant:{pas:2,mots:['{n} fait passer {c} devant',['Pénalité {dn} : {c} prend l’avantage',penal],'{c} mène grâce au pied {dn}','{n} ne tremble pas, {c} est devant','Trois points et la tête pour {c}, par {n}','{n} fait passer {a} derrière','{n} ajuste les poteaux, {c} mène de {e}',['{c} reprend l’avantage, tir réussi {dn}',f=>f.dejaMene],'C’est bon pour {n}, et {c} vire en tête']},
 devantFin:{pas:1,mots:['{n} donne l’avantage à {c} {quand} !','Sang-froid {dn} : {c} mène {quand}','{c} passe devant {quand}, au pied, par {n}','Entre les poteaux ! {n} met {c} devant','Tout reposait sur {n} : {c} est devant']},
 egal:{pas:1,mots:['{n} égalise au pied','{s} partout après le tir {dn}','Égalité : {n} a visé juste','{n} ramène {c} à hauteur','Trois points {dn}, les deux équipes à {s}']},
 egalFin:{pas:1,mots:['{n} égalise {quand} !','{s} partout {quand} : {n} n’a pas tremblé','Au pied, {n} arrache l’égalité {quand}','Égalité {quand}, et c’est {n} qui l’offre à {c}']},
 creuse:{pas:3,mots:['{n} ajoute trois points',['{c} prend ses distances : {n} réussit son tir',f=>f.apres>=8],'Trois points de plus pour {c}, par {n}','{n} porte l’avance à {e}',['{n} punit la faute, {c} mène de {e}',penal],'{c} engrange, {n} fait le travail au pied',['{c} prend les points avec {n}',penal],
  ['{n} met {c} à plus d’un essai transformé',f=>f.avant<=7&&f.apres>7],'Tir réussi {dn}, {e} d’écart','{n} trouve la cible','Le pied {dn} fait avancer {c}','{c} compte {e} d’avance après le tir {dn}','Tir réussi, {n} ne laisse rien passer','{n} fait monter l’addition pour {c}']},
 reduit:{pas:3,mots:['{n} ramène {c} à {e}','Trois points de repris par {n}','{c} grignote son retard : tir réussi {dn}',['{n} garde {c} dans le match',f=>f.apres>=-10],'{n} réduit l’écart au pied',['{c} reste en embuscade avec {n}',f=>f.apres>=-7],'Au pied, {n} rapproche {c}','{n} fait mouche, {c} à {e}','Encore {e} à refaire après le tir {dn}',
  ['{n} remet {c} à portée d’un essai transformé',f=>f.avant<-7&&f.apres>=-7],'{n} vise juste, {a} garde {e} d’avance','Tir réussi {dn}, {c} recolle un peu','{c} prend ce qui vient : trois points {dn}']},
 drop:{pas:1,mots:['Drop {dn} !','{n} tente le drop et le réussit','Un drop {dn}, trois points pour {c}','{n} claque un drop','En plein jeu, {n} passe un drop']}
};
const AUTRES={
 jaune:{pas:2,mots:['Carton jaune pour {n}',['{n} sort pour dix minutes',f=>f.m<=69],'{n} voit jaune','L’arbitre sort le jaune : {n} est puni',['Dix minutes sans {n} pour {c}',f=>f.m<=69],'{c} devra tenir sans {n}','{n} prend le chemin du banc','{n} laisse ses partenaires, carton jaune','{c} perd {n} sur carton jaune','{n} doit sortir, carton jaune','Le jaune pour {n}, {c} doit se réorganiser','{n} paie sa faute d’un carton jaune']},
 rouge:{pas:1,mots:['Carton rouge pour {n}','{n} est exclu','C’est fini pour {n}, carton rouge','{c} perd {n} sur carton rouge','Rouge ! {n} rentre au vestiaire']},
 manque:{pas:1,mots:['{n} manque la cible','Le tir {dn} ne passe pas','{c} laisse filer trois points, {n} a manqué','Pas de points pour {c} : {n} échoue','{n} ne trouve pas les poteaux','{a} respire, {n} a manqué son tir','Occasion gâchée au pied par {n}','Trois points envolés pour {n}','{n} avait trois points au bout du pied','Raté pour {n}, le score ne bouge pas','La tentative {dn} est manquée','{n} échoue face aux poteaux']},
 essaiPenalite:{pas:1,mots:['Essai de pénalité accordé à {c}, 7 points','{a} a fauté devant sa ligne : essai de pénalité pour {c}','L’arbitre va sous les poteaux : essai de pénalité pour {c}','7 points d’un coup pour {c}, essai de pénalité']}
};
// Faits qui reviennent dix fois par match : [fin du texte du journal, tournures]. Un autre texte reste tel quel.
const ROUTINES={
 touche:{pas:9,lu:/ conserve sa touche(?: · (.+))?\.$/u,mots:['{c} conserve sa touche','Touche gagnée par {c}','{c} capte son lancer','{c} s’impose dans l’alignement','Ballon bien capté en touche par {c}','{c} garde la main sur sa touche','L’alignement fonctionne pour {c}','{c} assure son lancer','{a} ne peut rien sur ce lancer','Le lancer est bon, ballon pour {c}','Le sauteur est au rendez-vous, {c} joue']},
 melee:{pas:9,lu:/ conserve sa mêlée et avance(?: · (.+))?\.$/u,mots:['{c} conserve sa mêlée et avance','La mêlée pousse dans le bon sens pour {c}','{c} avance et sort sa mêlée','Mêlée solide, {c} repart','{c} prend le dessus en mêlée','Bonne poussée, {c} garde le ballon','{a} recule en mêlée','{c} s’appuie sur sa mêlée','Ballon sorti de mêlée pour {c}','Les piliers tiennent, {c} avance']},
 reception:{pas:9,lu:/ récupère le ballon à la réception\.$/u,mots:['{n} récupère le ballon à la réception','{n} est bien placé et capte','Ballon pour {n}, {c} repart','{n} est dessous et réceptionne','{n} récupère pour {c}','{n} sécurise la réception','Réception assurée par {n}','C’est {n} qui capte pour {c}','{n} couvre bien et récupère','{n} attendait ce ballon','Dans les bras {dn}']},
 enAvant:{pas:9,lu:/ commet un en-avant\.$/u,mots:['{c} commet un en-avant','Le ballon échappe à {c}','Faute de main côté {c}','{c} laisse tomber le ballon vers l’avant','Mauvaise prise, {c} commet l’en-avant','{c} perd le ballon en avant','Maladresse côté {c}, en-avant','Le ballon glisse des mains, en-avant côté {c}','{c} gâche ce ballon d’un en-avant','En-avant : {c} n’a pas tenu le ballon']},
 enAvantMelee:{pas:5,lu:/ commet un en-avant : introduction adverse\.$/u,mots:['{c} commet un en-avant : introduction pour {a}','En-avant côté {c}, mêlée pour {a}','Le ballon échappe à {c}, {a} aura l’introduction','Faute de main : {a} récupère une mêlée','{a} hérite d’une mêlée sur un en-avant','{c} lâche le ballon, mêlée {a}','Mêlée pour {a} après un en-avant','Ballon mal maîtrisé par {c}, introduction {a}']},
 penaltouche:{pas:9,lu:/ trouve la pénaltouche et conserve le lancer\.$/u,mots:['{c} trouve la pénaltouche et conserve le lancer','Pénaltouche trouvée, lancer pour {c}','{c} préfère la touche et garde le lancer','Le ballon file en touche, {c} lancera','{c} gagne du terrain en pénaltouche','Pénaltouche réussie pour {c}','{c} joue la pénalité en touche','{c} va chercher la touche sur pénalité','Bon coup de pied en touche, {c} au lancer','{a} recule : pénaltouche pour {c}']},
 renvoi:{pas:7,lu:/ effectue le renvoi au centre après les points encaissés\.$/u,mots:['{n} effectue le renvoi au centre','{n} remet le ballon en jeu','Renvoi {dn}, le jeu repart','{c} relance la partie par {n}','{n} botte le renvoi','Ça repart avec {n} au renvoi','Renvoi pour {c}, {n} à la botte','{n} renvoie après les points encaissés','Le match reprend, renvoi {dn}','{c} renvoie, {n} au pied']},
 // Faits de jeu jusque-là toujours dits de la même façon (31/12/2026). Groupes nommés du texte : `p` l'autre joueur, `g` la distance.
 // Ballon volé : {c} et {n} le volent, {p} de {a} le perd.
 vol:{pas:12,lu:/^(?<p>.+?) \([^)]+\) est arrêté (?<geste>.+?) : .+ le ballon après le plaquage pour \S+\.$/u,mots:['{n} vole le ballon à {p}','{p} est arrêté, {n} récupère pour {c}','Ballon volé par {n} après le plaquage sur {p}','{n} arrache le ballon à {p}',
  'Plaquage sur {p}, et {n} prend le ballon','{c} récupère : {n} a gratté au sol','Le ballon change de camp, {n} est passé par là','{p} tombe, {n} ne laisse pas passer l’occasion','{a} perd le ballon au contact, {n} en profite','Beau travail au sol {dn}, ballon pour {c}',
  '{n} surgit et prend le ballon à {p}','Ballon perdu par {p}, récupéré par {n}','{c} vole le ballon grâce à {n}',['{p} est isolé, {n} gratte',f=>/isolé/.test(f.geste)],['Personne avec {p}, {n} se sert',f=>/isolé/.test(f.geste)],['{p} est stoppé net, ballon pour {n}',f=>f.geste==='net'],['Au ruck, {n} passe avant tout le monde',f=>/ruck/.test(f.geste)]]},
 toucheCourte:{pas:4,lu:/ trouve une touche courte, (?<g>\d+ mètres?) gagnés?\.$/u,mots:['{n} trouve une touche courte, {g} de mieux','Touche courte {dn} : {g}','{n} tape court, {g} seulement','Petit coup de pied {dn}, {g} et la touche','{c} ne gagne que {g} au pied','Le pied {dn} ne rapporte que {g}','Peu de terrain au pied pour {n} : {g}','{n} sort le ballon, {g} plus loin']},
 toucheLigne:{pas:3,lu:/ trouve la touche à (?<g>\d+ mètres) de la ligne adverse\.$/u,mots:['{n} trouve la touche à {g} de la ligne adverse','Touche trouvée par {n}, à {g} de la ligne','Bien tapé : {n} met le ballon dehors à {g} de la ligne','Le ballon sort à {g} de la ligne {da}','{n} vise la touche et la trouve, à {g} de la ligne','{n} botte en touche, à {g} de la ligne {da}']},
 toucheLongue:{pas:4,lu:/ (?:dégage en touche|trouve la touche(?: après rebond)?), (?<g>\d+ mètres) gagnés\.$/u,mots:['{n} trouve la touche, {g} gagnés','{g} au pied pour {n}, le ballon sort','{c} se donne de l’air : {g} au pied avec {n}','Coup de pied {dn} en touche, {g} de mieux','{n} soulage {c} de {g}','Le ballon file en touche, {g} gagnés par {n}','{n} allonge : {g} et la touche','{c} gagne {g} grâce au pied {dn}']},
 pousse:{pas:5,lu:/ est poussé en touche\.$/u,mots:['{c} est poussé en touche','Le porteur {dc} est poussé dehors','{a} pousse {c} en touche','Plus de place pour {c}, le ballon sort','{c} finit en touche sous la pression','{a} défend bien son couloir, {c} sort','Trop près de la ligne : {c} est en touche','{a} ferme le couloir et sort {c}']},
 coupFranc:{pas:3,lu:/^(?<q>.+?) \([^)]+\) joue vite le coup franc ; (?<p>.+) avance de (?<g>\d+ mètres?)\.$/u,mots:[['{q} joue vite le coup franc, {p} avance de {g}',f=>f.q!==f.p],'Coup franc joué à la main : {g} pour {p}',['{q} n’attend pas, {p} gagne {g}',f=>f.q!==f.p],'Vite joué : {p} avance de {g} après le coup franc','{c} repart aussitôt, {g} de mieux avec {p}',['{q} surprend tout le monde, {p} prend {g}',f=>f.q!==f.p],'Pas de temps mort pour {c} : {p} avance de {g}']},
 maulBloque:{pas:3,lu:/^(?<p>.+?) \([^)]+\) est pris dans un maul arrêté, ballon injouable : mêlée pour \S+\.$/u,mots:['{p} est pris dans un maul arrêté : mêlée pour {c}','{p} reste enfermé debout, mêlée pour {c}','Le maul n’avance plus, {c} aura l’introduction','{c} tient {p} debout et obtient la mêlée','Ballon bloqué dans le maul, introduction pour {c}','{p} ne peut plus sortir le ballon, mêlée pour {c}','{a} s’enferme dans le maul, mêlée pour {c}']},
 volTouche:{pas:3,lu:/ récupère le lancer adverse en touche !$/u,mots:['{c} vole la touche !','Le lancer {da} finit chez {c}','{a} perd sa touche, ballon pour {c}','Touche volée par {c}','{c} monte plus haut et prend le lancer {da}','{c} a lu l’alignement et vole le ballon','{c} chipe le ballon sur le lancer {da}']},
 volMelee:{pas:2,lu:/ récupère le ballon en mêlée !$/u,mots:['{c} vole la mêlée !','{a} perd sa mêlée, ballon pour {c}','{c} récupère sur introduction adverse','La mêlée tourne à l’avantage {dc}','{c} arrache le ballon en mêlée']},
 passeAvant:{pas:3,lu:/ commet une passe en avant\.$/u,mots:['{c} commet une passe en avant','Passe en avant côté {c}','La passe {dc} part vers l’avant','L’arbitre a vu la passe en avant {dc}','Ballon gâché par {c}, passe en avant','{c} se précipite : passe en avant']},
 passeAvantMelee:{pas:2,lu:/ commet une passe en avant : introduction adverse\.$/u,mots:['{c} commet une passe en avant : introduction pour {a}','Passe en avant {dc}, mêlée pour {a}','La passe {dc} part vers l’avant, mêlée pour {a}','{a} aura l’introduction après la passe en avant {dc}']},
 renvoi22:{pas:3,lu:/ effectue le renvoi aux 22 mètres\.$/u,mots:['{n} effectue le renvoi aux 22 mètres','{c} repart de ses 22 mètres avec {n}','Renvoi aux 22 mètres, {n} au pied','{n} remet le ballon en jeu depuis ses 22 mètres','{n} tape le renvoi des 22 mètres','Le jeu repart des 22 mètres, par {n}','{c} relance depuis ses 22 mètres : {n} s’en charge']},
 renvoiLigne:{pas:2,lu:/ effectue le drop de renvoi sur la ligne d’essai\.$/u,mots:['{n} effectue le drop de renvoi sur sa ligne d’essai','{c} repart de sa ligne d’essai, {n} au pied','Renvoi depuis la ligne d’essai pour {n}','{n} dégage depuis sa ligne par un drop de renvoi','Drop de renvoi {dn}, {c} sort de son en-but']},
 tropLong:{pas:2,lu:/ botte le ballon au-delà de l’en-but adverse\.$/u,mots:['{c} botte le ballon au-delà de l’en-but adverse','Trop long : le ballon {dc} traverse l’en-but','{c} dose mal son coup de pied, ballon mort','Ballon mort derrière l’en-but, {c} a tapé trop fort','Le coup de pied {dc} dépasse l’en-but {da}']},
 aplati:{pas:2,lu:/^Le coup de pied de l’attaque de .+ est aplati par la défense dans son en-but\.$/u,mots:['{a} aplatit dans son en-but le coup de pied {dc}','Le coup de pied {dc} va trop loin, {a} aplatit chez lui','Bien couvert : {a} aplatit derrière sa ligne','{a} éteint le danger dans son en-but','{c} cherche l’en-but au pied, {a} y est le premier']},
 rasant:{pas:2,lu:/ glisse un rasant, trop long ; (?<p>.+) récupère pour \S+\.$/u,mots:['{n} glisse un rasant trop long, {p} récupère','Le rasant {dn} file jusqu’à {p}','{p} ramasse le rasant {dn}','Trop appuyé, le rasant {dn} revient à {p}','{n} tente le ballon au ras du sol, {p} veille']}
};
// Enjeu vu de notre banc : ce que le prochain score changerait. Toujours vrai au score montré.
const ENJEUX={
 egal:{pas:1,mots:['Égalité : le prochain score peut tout décider','{s} partout, le match est à prendre','Une pénalité suffirait à faire la différence','Plus rien ne sépare les deux équipes','Un drop, une pénalité : tout peut se jouer au pied','À égalité, la moindre faute peut coûter le match']},
 m1:{pas:1,mots:['Une pénalité nous ferait passer devant','Menés de {e} : trois points au pied suffisent','{e} de retard, un coup de pied peut tout renverser','Il nous manque {e} : un tir réussi et nous menons','{a} ne tient qu’à {e}','Une faute à portée de tir, voilà ce qu’il nous faut']},
 m3:{pas:1,mots:['Une pénalité pour égaliser, un essai pour passer devant','Menés de 3 points : un tir réussi et c’est l’égalité','Un essai, et nous sommes devant','3 points à refaire : au pied pour égaliser, à la main pour mener','{a} n’a que 3 points d’avance, un essai renverse tout']},
 m4:{pas:1,mots:['Il nous faut un essai pour passer devant','4 points de retard : une pénalité ne suffira pas','Un essai, même sans la transformation, nous met devant','{a} mène de 4 points, un essai renverse tout','Trois points ne suffisent plus, il faut viser la ligne']},
 m5:{pas:1,mots:['Un essai égalise, la transformation nous met devant','5 points de retard : un essai transformé et nous menons','{a} mène de 5 points, un essai transformé renverse tout','Marquer un essai, puis le transformer : le compte y est','L’essai pour revenir, la transformation pour mener']},
 m6:{pas:1,mots:['Un essai transformé nous met devant d’un point','Deux pénalités pour égaliser, un essai transformé pour mener','{a} mène de 6 points : l’essai seul ne suffira pas','6 points de retard, un essai transformé et nous menons','Il faudra l’essai et la transformation pour passer devant']},
 m7:{pas:1,mots:['Un essai transformé pour égaliser','7 points de retard : l’essai et la transformation, pas moins','{a} a tout juste un essai transformé d’avance','Un essai et sa transformation : le prix de l’égalité','Menés de 7 points, l’égalité est à une action']},
 p1:{pas:1,mots:['Pas de faute : un tir réussi et {a} passe devant','Notre avance tient à {e}','{e} d’avance, {a} peut nous dépasser au pied','{a} n’est qu’à {e}','Une pénalité nous ferait passer derrière','Devant de {e} : la discipline avant tout']},
 p3:{pas:1,mots:['Une pénalité ramènerait {a} à égalité','3 points d’avance : un essai nous ferait passer derrière','{a} peut égaliser au pied','Nous menons de 3 points, rien n’est fait','Tenir 3 points, sans faute devant nos poteaux']},
 p4:{pas:1,mots:['Si {a} marque un essai, nous passons derrière','4 points d’avance : une pénalité ne suffirait pas à {a}','{a} va chercher l’essai : à nous de défendre notre ligne','Nous menons de 4 points, un essai renverserait tout']},
 p5:{pas:1,mots:['Si {a} marque et transforme, nous passons derrière','5 points d’avance, moins qu’un essai transformé','Un essai et {a} égalise : notre ligne à défendre','Devant de 5 points, un seul essai peut nous rattraper']},
 p6:{pas:1,mots:['{a} doit marquer et transformer pour passer devant','6 points d’avance : l’essai seul ne suffirait pas à {a}','Une pénalité de plus, et {a} devrait marquer deux fois','Devant de 6 points, à un essai transformé d’être dépassés']},
 p7:{pas:1,mots:['{a} est à un essai transformé de l’égalité','7 points d’avance, trois de plus nous mettraient à l’abri d’un essai transformé','Un essai transformé, et tout serait à refaire','Nous tenons 7 points, {a} peut encore égaliser']},
 bonus:{pas:1,mots:['Encore un essai et le bonus offensif est pour nous','Devant de {e}, bonus offensif à un essai','Un essai de plus vaudrait le bonus offensif','Le bonus offensif se joue sur un essai']},
 menesSirene:{pas:1,mots:['La sirène a sonné : garder le ballon, coûte que coûte','Temps écoulé, {e} de retard : dernière chance','Plus de chrono : il faut marquer maintenant','La sirène est passée, {e} à refaire sans perdre le ballon']},
 devantSirene:{pas:1,mots:['La sirène a sonné : un ballon mort et nous gagnons','Temps écoulé, {e} d’avance : encore une action à tenir','Plus de chrono, il reste à finir proprement','Sortir le ballon, et la victoire est à nous']},
 egalSirene:{pas:1,mots:['La sirène a sonné, {s} partout : tout sur cette action','Temps écoulé, toujours à égalité','Dernier ballon, et personne devant','À égalité après la sirène : un score, et c’est gagné']}
};
const TOURNURES=Object.freeze({essais:ESSAIS,buts:BUTS,autres:AUTRES,routines:ROUTINES,enjeux:ENJEUX});

const de=nom=>(/^[aeiouyàâäéèêëîïôöùûüœæ]/i.test(nom)?'d’':'de ')+nom;
const points=n=>n+(n>1?' points':' point');
// Moment d'une fin de match (75e et après).
const quand=m=>m>SIRENE?'après la sirène':m===SIRENE?'sur la sirène':'à la '+m+'e minute';
function remplir(mot,f){
 const v={n:f.n,dn:de(f.n||''),c:f.c,a:f.a,dc:de(f.c||''),da:de(f.a||''),p:f.p,q:f.q,g:f.g,e:points(Math.abs(f.apres)),s:f.s,d:f.d,age:f.age,quand:quand(f.m)};
 return mot.replace(/\{(\w+)\}/g,(_,k)=>String(v[k])).replace(/ ([:!?;])/g,' $1');
}
// Ordre d'essai des tournures pour ce match. Elles sont réparties en groupes d'environ `pas` (emplois courants par match),
// un groupe par match à tour de rôle ; s'il ne suffit pas, les groupes les plus éloignés des matchs voisins d'abord.
const ORDRES=new Map();
function ordre(n,pas,numero){
 const cle=n+'|'+pas+'|'+numero;if(ORDRES.has(cle))return ORDRES.get(cle);
 const g=Math.max(1,Math.floor(n/pas)),mien=((numero%g)+g)%g,tour=Math.floor(numero/g);
 const loin=x=>Math.min(Math.abs(x-mien),g-Math.abs(x-mien)),liste=[];
 for(const x of [mien,...Array.from({length:g},(_,k)=>k).filter(k=>k!==mien).sort((a,b)=>loin(b)-loin(a)||a-b)]){
  const groupe=[];for(let i=x;i<n;i+=g)groupe.push(i);
  const d=((tour%groupe.length)+groupe.length)%groupe.length;
  liste.push(...(x===mien?[...groupe.slice(d),...groupe.slice(0,d)]:groupe.reverse()));
 }
 ORDRES.set(cle,liste);if(ORDRES.size>400)ORDRES.delete(ORDRES.keys().next().value);
 return liste;
}
// Tournure d'une situation : la suivante de sa liste qui soit vraie ici et n'ait pas encore servi dans ce match.
function tourneur(numero){
 const emplois=new Map();
 const dire=(famille,situation,f)=>{
  const {mots,pas}=TOURNURES[famille][situation],n=mots.length,cle=famille+'.'+situation;
  const vus=emplois.get(cle)||mots.map(()=>0);
  let choix=-1;
  for(const i of ordre(n,pas,numero)){
   if(Array.isArray(mots[i])&&!mots[i][1](f))continue;
   if(choix<0||vus[i]<vus[choix])choix=i;
  }
  vus[choix]++;emplois.set(cle,vus);
  return {cle:cle+'.'+choix,texte:remplir(Array.isArray(mots[choix])?mots[choix][0]:mots[choix],f)};
 };
 return {dire,emplois:cle=>(emplois.get(cle)||[]).reduce((a,b)=>a+b,0)};
}

const acquis=(regle,score,essais,u)=>{
 const o=regle?.offensif;if(!o)return false;const v=1-u;
 return (o.type==='ecart'?essais[u]-essais[v]>=o.n:essais[u]>=o.n)&&(!o.victoire||score[u]>score[v]);
};
const serre=l=>l.periode===2&&l.minute>=MINUTE_FIN&&Math.abs(l.scoreApres[0]-l.scoreApres[1])<=ECART_SERRE;
// Faits de routine : l'enjeu peut prendre leur place dans le bandeau. Pénalité, ballon perdu, tir, essai, carton : jamais.
const ROUTINE=new Set(['carry','kick','kickoff','drop22','goalLine','touch','setpiece-win','reception']);

// `lignes` : journal montré (match-highlights.normaliser), `events` : journal du moteur ; `options` : {numero, sigles, camp,
// bonus (barème, match-bonus.cjs), jeunes ({id: âge} : formés au club sans essai officiel), nom(id), eliminatoire}.
// Rend {phrases: Map(indice → {cle, texte}), enjeux: Map(indice → {cle, texte}), serres: Set(indices)}.
function commenter(lignes,events,{numero=0,sigles=['',''],camp=-1,bonus=null,jeunes=null,nom=()=>'',eliminatoire=false}={}){
 const t=tourneur(numero),phrases=new Map(),enjeux=new Map(),serres=new Set();
 const parJoueur=new Map(),mene=[false,false];let dernier=null,partie=null;
 for(const l of lignes){
  const scene=events[l.i]?.scene,loi=l.loi||(l.kind==='message'?scene?.loi:null),u=l.equipe,id=scene?.actor==null?null:String(scene.actor);
  const marque=l.kind==='try'||l.kind==='goal'||loi==='essai-penalite'||loi==='drop-reussi';
  if(u!==null&&(marque||l.kind==='card'&&l.incident||l.kind==='miss'&&l.type==='miss')){
   const v=1-u,f={m:l.minute,n:id?nom(id):'',c:sigles[u],a:sigles[v],avant:l.scoreAvant[u]-l.scoreAvant[v],apres:l.scoreApres[u]-l.scoreApres[v],s:l.scoreApres[u],
    essais:l.essaisAvant[u],dejaMene:mene[u],suite:dernier===u,reponse:dernier===v,drop:loi==='drop-reussi'};
   const issue=f.avant===0&&l.scoreAvant[u]===0?'ouvre':f.apres===0?'egal':f.apres<0?'reduit':f.avant<=0?'devant':'creuse';
   const fin=f.m>=75&&(issue==='devant'||issue==='egal')?issue+'Fin':issue;
   let dit=null;
   if(!f.c||!f.a)dit=null;
   else if(loi==='essai-penalite')dit=t.dire('autres','essaiPenalite',f);
   else if(l.kind==='try'&&f.n){
    const rang=(parJoueur.get(id)||0)+1;parJoueur.set(id,rang);
    f.d=Number.isFinite(l.x)&&Number.isFinite(l.depuis)?Math.round(Math.abs(l.x-l.depuis)):0;
    const faits=[];
    if(rang===2)faits.push('double');
    if(scene.origin==='maul')faits.push('maul');else if(scene.origin==='scrum')faits.push('melee');else if(f.d>=35)faits.push('course');
    let sit=fin;
    if(u===camp&&rang===1&&jeunes&&jeunes[id]!==undefined){f.age=jeunes[id];sit='jeune';}
    else if(fin!==issue)sit=fin;
    else if(rang===3)sit='triple';
    else if(!eliminatoire&&f.m>=30&&acquis(bonus,l.scoreApres,l.essaisApres,u)&&!acquis(bonus,l.scoreAvant,l.essaisAvant,u))sit='bonus';
    else if(!(f.m>=50&&(issue==='devant'||issue==='egal')))for(const x of faits)if(t.emplois('essais.'+x)<=t.emplois('essais.'+sit)){sit=x;break;}
    dit=t.dire('essais',sit,f);
   }
   else if(marque&&f.n)dit=t.dire('buts',f.drop&&fin===issue?'drop':fin,f);
   else if(l.kind==='card'&&f.n)dit=t.dire('autres',l.cause==='red'?'rouge':'jaune',f);
   else if(l.kind==='miss'&&f.n)dit=t.dire('autres','manque',f);
   if(dit)phrases.set(l.i,dit);
   if(marque)dernier=u;
  }
  else if(u!==null&&sigles[u]&&sigles[1-u]&&(!l.bandeau||scene?.loi==='injouable')){
   const f={n:id?nom(id):'',c:sigles[u],a:sigles[1-u],apres:0,m:l.minute},texte=String(events[l.i]?.text||'');
   for(const [sit,{lu,mots}] of Object.entries(ROUTINES)){
    const m=lu.exec(texte);if(!m||!f.n&&mots.some(x=>/\{d?n\}/.test(String(x))))continue;
    if(m.groups)Object.assign(f,m.groups);
    // Une combinaison choisie reste dite ; « équilibré » est le cas courant.
    const dit=t.dire('routines',sit,f);
    phrases.set(l.i,!m.groups&&m[1]&&!/équilibrée?$/u.test(m[1])?{...dit,texte:dit.texte+' · '+m[1]}:dit);
    break;
   }
  }
  for(const k of [0,1])if(l.scoreApres[k]>l.scoreApres[1-k])mene[k]=true;
  // Prolongation d'un match couperet : après la 80e, l'horloge ne dit plus une fin de match.
  if(!serre(l)||l.kind==='end'||eliminatoire&&l.minute>=SIRENE){partie=null;continue;}
  serres.add(l.i);
  if(camp!==0&&camp!==1||!sigles[1-camp])continue;
  const ecart=l.scoreApres[camp]-l.scoreApres[1-camp],temps=l.minute>=SIRENE?2:l.minute>=77?1:0;
  const cle=l.scoreApres.join('-')+'|'+temps;
  if(partie?.cle!==cle)partie={cle,depuis:l.minute,dit:null};
  // L'enjeu se dit quand il est neuf (trois minutes), puis à partir de la 77e ; le reste du temps, le jeu se raconte.
  if(!ROUTINE.has(l.kind)||l.bandeau||temps===0&&l.minute-partie.depuis>2)continue;
  if(!partie.dit){
   const n=Math.abs(ecart),f={m:l.minute,a:sigles[1-camp],c:sigles[camp],apres:ecart,s:l.scoreApres[camp]};
   const unEssai=l.scoreApres.map((x,k)=>x+(k===camp?5:0)),plusUn=l.essaisApres.map((x,k)=>x+(k===camp?1:0));
   const sit=temps===2?(ecart>0?'devantSirene':ecart<0?'menesSirene':'egalSirene')
    :ecart>0&&temps===0&&!eliminatoire&&!acquis(bonus,l.scoreApres,l.essaisApres,camp)&&acquis(bonus,unEssai,plusUn,camp)?'bonus'
    :ecart===0?'egal':(ecart<0?'m':'p')+(n===2?1:n);
   partie.dit=t.dire('enjeux',sit,f);
  }
  enjeux.set(l.i,partie.dit);
 }
 return {phrases,enjeux,serres};
}

module.exports=Object.freeze({commenter,TOURNURES,MINUTE_FIN,ECART_SERRE,ROUTINE});
