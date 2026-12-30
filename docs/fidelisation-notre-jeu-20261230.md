# Fidélisation : ce que notre jeu fait vraiment (30/12/2026)

Étude demandée par Léo le 30/12/2026 (conversation B ; la conversation A regarde les autres jeux).
**Étude seule : aucun fichier du jeu n'est modifié.** Carrière Monde uniquement.

« Addictif » veut dire ici : on a envie de revenir parce que c'est bon. Aucune proposition ne piège ni ne
punit (pas de perte si l'on ne joue pas, pas de fausse urgence, pas d'achat).

**Méthode.** Cinq lectures indépendantes, une par sujet : la première heure, la semaine et « Continuer »,
le jour de match, l'attachement et les récits, la durée (saisons 2 à 10). Chacune a lu le code, les textes
montrés au joueur, les mesures déjà dans `docs/` et des captures du vrai jeu.

**Vérifié / supposé.** [V] = lu dans le code, un texte du jeu, une capture ou une mesure ; [S] = déduit, à
confirmer. Six preuves ont été relues une seconde fois par la direction de l'étude (marquées [V²]).

**Limites à connaître avant de lire.**
- La série de captures lancée pour l'étude (run 52700802720, 14 séries) n'était pas terminée à la
  rédaction. Les captures regardées datent des 27 au 30/12/2026 (branche `resultats-en-ligne`) : Options de
  carrière, La reprise, Bureau et Réception en saison 2, causerie, direct, bilan d'après-match, fin de
  saison, renvoi. Non vus en image : intro, vestiaire de Gabi, conférence d'arrivée, mi-temps, Revue de
  presse, frise des sélections, Succès, Records.
- Aucune saison n'a été simulée. Une seule sonde courte : la première heure, un club, une graine.
- Personne n'a joué au clavier : les durées « ressenties » sont calculées, pas chronométrées dans Godot.

## 1. Ce qui accroche déjà (à ne pas casser)

1. **L'écran « Options de carrière » donne envie avant de jouer** : président et son objectif, rivalités et
   derbys, « Ton vestiaire » (le cadre, le meilleur, la pépite), frise « Ta première saison » [V, capture ;
   `native/godot/ui/creation_lignes.gd:839-909`].
2. **Gabi accueille avec le vrai objectif du club**, une seule fois, sur un ton chaleureux : « Pose ton sac.
   Ici, on te demande le maintien. Et ça se gagne. » [V, `native/godot/guide/gabi_vestiaire.gd:28-47`].
3. **La conférence d'arrivée pose une promesse publique** qui sera jugée en fin de saison (7 choix) : une
   raison de revenir dès la première minute [V, `native/engine/press.cjs:28,112`].
4. **La veille de match donne un motif concret** : « Demain, réception de X : feuille de match à compléter
   (21/23), 2 blessés à remplacer. » ; le Bureau affiche « Dans 5 j », la frise de la saison, « Mon XV pour
   samedi » [V, `native/engine/continuer.cjs:352-360`, capture du Bureau].
5. **Les dilemmes sont rares et coûtent vraiment** : 5 par saison au plus, 21 jours d'écart, gain et coût
   écrits [V, `native/engine/dilemmes.json`].
6. **Pendant le match on sait ce qui se joue** : classement « si ça finit ainsi », autres matchs, bonus à
   portée, et à partir de la 65e un vrai choix « viser le bonus ou sécuriser » avec son coût
   [V, capture du direct ; `native/engine/match-bonus.cjs:31-35,79`].
7. **Le score reste incertain et diriger sans rien toucher ne punit pas** : 36 % de matchs à 7 points ou
   moins, favori vainqueur 66 % [V, `docs/realisme-matchs-20261225.md`, `docs/direct-passif-20261229.md`].
8. **La causerie répond tout de suite** : chaque joueur réagit (« 8 galvanisé · 8 indifférent · 7 vexé ») [V, capture].
9. **Le club a une vraie mémoire** : débuts des jeunes, arrivées, départs, défaites marquantes, courrier
   « Il y a un an » (« Tu te rappelles ? {moment} de {joueur}. »), mot du vestiaire après une lourde défaite,
   104 traits singuliers révélés peu à peu [V, `native/engine/memoire-club.cjs`, `club-mail.json:1474,1510`,
   `traits-singuliers.cjs`].
10. **La fin de saison est une cérémonie, et le renvoi n'est pas une fin** : soirée, 7 pages notées, écran
    « SAISON 2027-2028 » ; après un renvoi, lettre humaine du président et postes ouverts, « aucune fin de
    carrière » [V, captures ; `recap_saison_view.gd`, `native/engine/renvoi-manager.cjs:26-28`].
11. **Les succès sont honnêtes** : aucun caché, aucune série quotidienne [V, `succes-carriere.cjs:5-6`].

## 2. Les dix moments où l'on décroche

| # | Moment | Preuve |
| --- | --- | --- |
| 1 | **Un appui par lettre, même sans enjeu.** « Continuer » ouvre le plus ancien courrier non lu, un par appui, sans avancer le temps. 30 types de courrier sur 114 sont de la routine (« Bulletin météo », « État de la pelouse », « Affluence contre X »), sans plafond par jour depuis le 22/12, sans « tout marquer lu ». | [V²] `native/godot/ui/regle_courrier.gd:2-3` ; `club-mail.json` (`cadence`). [S] 5 à 7 arrêts et 10 à 20 appuis par semaine ordinaire : **non mesuré**. |
| 2 | **Le premier jour empile trois obligations avant que le temps bouge** : conférence (4 questions), deux décisions de pré-saison, puis 7 messages d'intendance (« Le conseil fixe le budget salaires à 47 100 € par semaine. », « 7 contrats expirent… »). | [V] sonde de la première heure (club 29, graine 4242) ; mêmes fichiers que n° 1. |
| 3 | **Quatre écrans sur soi avant de voir un club, sans suite dans le jeu** (Identité, Visage, Parcours, Personnage : « aucun effet de jeu »). Ni Gabi ni la presse d'arrivée n'en reparlent. | [V] `immersive08/creation_identite.gd:28-31`, `native/engine/identite-manager.cjs:3,15`. |
| 4 | **Le départ proposé d'office est le plus long** : 46 jours de jeu, 3 amicaux, 20 messages et 2 points médicaux bloquants avant le premier match qui compte ; sur la graine mesurée, 3 blessures en 3 amicaux dont une de 11 semaines. Puis 14 à 22 s d'attente sur un bouton « Création en cours… ». | [V, une graine] sonde ; `native/godot/ui/entry_screens.gd:596-615`. Fréquence des blessures : [S] tant que non mesurée sur plusieurs graines. |
| 5 | **On ne sait pas ce que le prochain « Continuer » apporte.** Le jeu calcule pourtant le prochain arrêt prévisible à chaque jour, mais aucun écran ne le montre ; les jours à venir n'affichent que match, séance ou repos. | [V²] `continuePlan` présent dans `native/engine/worker.cjs`, absent de tout `native/godot/**/*.gd` ; `ui/semaine_defile.gd:359-363`. |
| 6 | **Le commentaire est le même à la 5e et à la 79e**, et le rythme ne suit pas la tension : un seul gabarit (« Essai de X, transformé. 14 – 7. »), horloge constante. Le moteur calcule une « tension » et une « fin de match serrée » qui ne servent plus à rien depuis l'arrêt des temps forts 3D (08/12). | [V] `dist/rugby.js:424`, `match_temps_forts.gd:435`, `native/engine/match-highlights.cjs:131,345`. |
| 7 | **Victoire arrachée, exploit et défaite banale ont le même bilan.** La phrase qui raconte (« Ils étaient plus forts sur le papier : on les a fait tomber. ») existe mais est écartée ; Gabi n'y dit que « Chantier : composition ». Le derby disparaît au coup d'envoi ; aucun record n'est annoncé au coup de sifflet final. | [V²] `native/godot/ui/contextual/apres_match_verdict.gd:191,224` (le levier « rapport » est sauté), `native/engine/match-pourquoi.cjs:38` ; `match_avant_bandeau.gd:17`. |
| 8 | **La presse ne parle pas de mes joueurs.** Un article de match cite clubs, score et statistiques, jamais un marqueur, un jeune ou le capitaine ; citations passe-partout (« Il faudra confirmer. »). 7 répliques d'entretien sur 1 077 citent un fait ; 86 types de courrier sur 114 n'ont qu'une ou deux formulations. | [V] `immersive08/revue_de_presse_donnees.gd:896-938`, `conversations-repliques.json` (compté), `club-mail.json` (compté). |
| 9 | **La mémoire s'arrête à un an et ne garde que les défaites.** Rien sur « il y a deux ans », un titre, une montée, un record, une première sélection (« Convocations internationales : 1 joueur ») ; la fiche ne retient ni sélection ni homme du match. | [V²] `native/engine/club-mail.cjs:1069` (`an = s.season - 1`) ; `parcours-joueur.cjs:9-11` ; capture Réception S2. |
| 10 | **En saison 5, rien ne dit où l'on va.** Un seul objectif, annuel, recalculé chaque été ; succès vite épuisés (plafonds : « Trois titres », « Cinquante victoires », « Quatre saisons au club ») ; la réputation du manager n'est que celle de son club (60 %) + confiance + classement, le palmarès n'y entre pas ; aucun club n'écrit après une belle saison ; pas de bilan de carrière. | [V²] `dist/manager-mobility.js:29` ; `club-strategy.cjs:185-200`, `succes-carriere.cjs:40-84`, `renvoi-manager.cjs:217`. Capture S2 : réputation 59, 13e, « 48 clubs à l'écoute ». |

**Hors classement, mais à savoir.** On ne sait pas ce que vaut le jeu après la saison 3 : la dernière mesure
sur dix saisons date du 09/11, sur l'ancien monde à 58 clubs ; le bilan du 27/12 s'arrête à trois saisons et
relève déjà un jour de « Continuer » qui passe de 1,6 à 2,9 s dès la saison 2 (moteur seul, machine lente)
[V, `docs/bilan-trois-saisons-20261227.md:8-20`].

## 3. Douze améliorations, par effet attendu

Toutes partent de l'existant. « Règle » = une règle de jeu change-t-elle ?

| # | Amélioration | Écran | Effort | Risque | Règle | Existe déjà |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | **Un après-match qui raconte** : une phrase-titre sous le score selon le scénario (renversement tardif, exploit, déroute, bonus arraché, derby gagné, série en cours), et à droite le souvenir du match (record battu ou approché, premier essai d'un jeune, 100e match). | Bilan d'après-match | petit à moyen | faible ; phrases à relire sur de vrais matchs pour qu'aucune ne soit fausse | non | phrases écartées du bilan, sujets de presse « succès arraché », records du club, pastilles d'enjeu |
| 2 | **Le courrier du matin en un geste** : la routine du jour sur une seule page ; les lettres à réponse gardent leur arrêt. Le premier jour, les 7 messages d'intendance deviennent une « note d'arrivée » de Gabi. | Réception, « Continuer » | moyen | **touche la règle du courrier voulue par Léo le 10/12 : à lui de trancher** | oui (nombre d'appuis ; la carrière ne change pas) | nature « routine », rythme Express, liste des non bloquants |
| 3 | **Dire où mène « Continuer »** : sous le bouton et sur le Bureau, « Prochain arrêt : veille du match contre X, jeudi » ; échéances visibles sur les jours à venir (fin d'un dilemme, réponse attendue, conférence, marché). Le bouton garde son libellé. | Bureau, semaine qui défile | petit | faible (cases à ne pas surcharger) | non | prochain arrêt déjà calculé, jamais montré |
| 4 | **Une presse qui parle de nous** : articles de match qui nomment marqueurs, homme du match, jeune lancé, capitaine ; titres sur les faits en mémoire (débuts, série, derby, adieux). | Revue de presse | moyen | faible (textes) | non | essais et minutes déjà lus par l'article, mémoire des débuts |
| 5 | **Un cap sur trois saisons et « Ce qui t'attend »** : le président annonce « En haut de tableau d'ici 2029 », rappelé chaque été ; en fin de soirée, trois lignes tirées de l'existant (record à portée, succès le plus proche, jeune qui monte). | Écran « SAISON 20xx », soirée de fin de saison, Club | moyen | cap injuste pour un promu | non si affichage seul ; oui s'il pèse sur la confiance | objectif annuel, « Qui s'en approche », Succès « À venir », enfouis dans Club › Histoire |
| 6 | **Une mémoire plus longue et plus heureuse** : « Il y a un an » étendu à 2, 3, 5 ans et aux bons moments (titre, montée, record, première sélection) ; pendant du récit de défaite pour une victoire marquante ; repris par « Précédemment » et Gabi. | Réception, Club › Histoire, Bureau | petit à moyen | faible | non | courrier « souvenir », récit de défaite, onglet Souvenirs |
| 7 | **Un direct qui retient son souffle** : dans les dix dernières minutes à 7 points ou moins, horloge ralentie d'un cran et bandeau qui dit l'enjeu ; trois ou quatre variantes de commentaire selon le moment (essai qui fait passer devant, essai du bonus, premier essai d'un jeune). | Direct | moyen | moyen (durée du match ; réécrire à l'affichage pour ne pas toucher au rejeu) | non | tension et « fin de match serrée » calculées, inutilisées |
| 8 | **Faire payer la création, guider le premier départ** : Gabi et la première question de presse reprennent le passé, le caractère et le club de cœur choisis ; Gabi conseille le départ court à qui découvre ; l'attente de création montre la frise « Ta première saison ». | Vestiaire de Gabi, conférence d'arrivée, Options de carrière | petit à moyen | faible | non | identité déjà dans la carrière, trois départs, bulle de Gabi |
| 9 | **Match plié : proposer d'abréger ; l'enjeu jusqu'au bout** : à plus de 21 points après la 60e, Gabi propose de finir le match ; vitesse visible ; pastilles Derby, Revanche, Maintien reportées dans le direct et le bilan. | Direct, bilan | petit | faible | non | « Confier la fin à l'adjoint » et quatre vitesses, rangés dans « Plus » |
| 10 | **Des faits marquants sur la fiche** : première sélection et nombre de capes, homme du match, caps de 50 et 100 matchs, essai en derby ; mot d'adieu pour tout joueur resté deux saisons. | Fiche joueur › Parcours, Réception | moyen | moyen (nouveaux relevés dans la sauvegarde) | non | frise du Parcours, compteur de capes, courrier d'adieux des cadres |
| 11 | **Un manager qui grandit** : succès au long cours (cent victoires, dix saisons, deux pays, sélection dirigée) ; réputation propre nourrie du palmarès, avec une échelle lisible ; un club qui écrit après une saison réussie (une lettre par été au plus). | Carrière, Club › Histoire, Réception | petit (succès) à moyen (réputation) | équilibre des offres et des renvois à remesurer | **oui** pour la réputation et les lettres ; non pour les succès | table des succès, jauge Réputation, lettres aux managers sans club |
| 12 | **Mesurer avant de régler** : dix saisons sur le moteur actuel (2 ou 3 graines) ; arrêts et appuis par semaine aux trois rythmes ; temps d'un jour sur le PC de Léo ; blessures d'amical sur plusieurs graines. | aucun | moyen (temps machine) | nul | non | outils de mesure sur dix saisons, points de reprise, sondes d'arrêts |

**Lecture du classement.** Les n° 1, 3 et 9 sont les meilleurs rapports effet/effort : tout est déjà calculé,
il reste à le montrer. Le n° 2 est sans doute le plus fort sur l'envie de « faire encore une journée », mais
il revient sur une règle que Léo a demandée : c'est sa décision, pas la nôtre. Le n° 12 ne se voit pas à
l'écran mais conditionne les n° 5 et 11 (inutile de promettre un cap sur trois saisons si le monde dérive
après la saison 3).

**Désaccord à signaler.** Le cap du projet est de consolider. Les n° 5 et 11 frôlent l'ajout de
fonctionnalité (cap pluriannuel, réputation propre) : à ne lancer qu'en affichage d'abord, et après le n° 12.

## 4. Ce qui reste supposé ou non vu

- Nombre réel d'arrêts et d'appuis par semaine (la sonde existante dépasse deux minutes : non lancée).
- Fréquence des blessures en amical et durée de la pré-saison : un club, une graine.
- Durée réelle d'un match avec ses écrans d'avant et d'après ; effet de la retouche des remontées tardives.
- Tout chiffre au-delà de la saison 3 sur le moteur actuel.
- Le « 23 » affiché en Réception sur la capture de saison 2 vient d'une carrière de test où le courrier peut
  être tenu pour lu : il illustre le volume, pas le blocage vécu.
- Les phrases d'exemple de la partie 3 (« Prochain arrêt… », « En haut de tableau d'ici 2029 ») sont des
  propositions, pas des textes du jeu.

Réglage utilisé : Fable 5.2, effort moyen, cinq sous-agents (un par sujet). Pour la suite : Sonnet 5.5
`medium` pour les n° 1, 3, 9 ; Opus 5.5 `medium` pour les n° 2, 4, 6, 8, 12 ; Opus 5.5 `high` pour les
n° 5, 7, 10, 11.
