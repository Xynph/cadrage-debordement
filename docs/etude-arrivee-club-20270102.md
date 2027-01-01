# Arrivée dans un club : étude et contrat (02/01/2027)

Décision de Léo : ces mails viennent **en plus**, aucun mail actuel n'est retiré ni modifié. Maquettes = vraies captures Godot d'un prototype (branche `claude/j02-arrivee-club`), données d'une vraie carrière : `/home/claude/ag/images/arrivee-{president,effectif,vestiaire,visite,promesse}-1080.jpg`.

## 1. Ce que le jeu envoie aujourd'hui (relevé en ligne, runs 53210145262)
| Cas | Jour 1 | Semaine 1 |
| --- | --- | --- |
| Nouvelle carrière, été (13/07) : 8 messages | Service de presse « Présentation à la presse » (à faire) · Secrétariat : 2 entretiens (un joueur, un membre du staff) · Direction : propriétaire et déficit couvert, « 8 contrats expirent » · Centre : « accueille 45 jeunes de plus », « Quinze nouveaux Espoirs » · Staff : « Le vestiaire t'attend » | **rien de plus** : l'été se vit avant l'ouverture du courrier du jour |
| Nouvelle carrière, veille du 1er match (27/08) : 12. C'est le départ le plus tardif : le jeu ne propose pas de commencer plus loin dans la saison | les mêmes + postes de sélectionneur, recrue du staff, fin de préparation, 2 cracks du centre | météo, mouvements dans le staff, nouvelles du centre |
| Nouveau club l'été (16/08) : 43 dans la boîte, dont une vingtaine du même jour | Presse · « Tu rejoins … » · propriétaire · 22 contrats · masse salariale · descente · amicaux · nouvelle génération · blessés. **Aucun entretien, aucune présentation** | séance, échos, capitaine (moral), anniversaire, kiné |
| Après un renvoi, en saison (31/08) : 25, presque tous de l'**ancien** club | seul « Tu rejoins Bourg Bresse XV. » parle du nouveau. Pas de conférence d'arrivée relevée ce jour-là | séance, commotion, analyste, agent, capitaine, météo, arbitre, plan adverse |

Sources : `dist/manager-mobility.js`, `dist/development.js`, `native/engine/{world-career,club-budget,academy-groups,scene-invitations,press,renvoi-manager,club-mail}.cjs`. Doublons actuels : les deux messages du centre ; « recrue du staff » et « mouvements dans le staff » ; « masse salariale » deux fois. Le manque est net : personne ne présente le club, et c'est pire quand on change de club.

## 2. Ce que fait Football Manager
- [Premier jour (Passion4FM, lu en partie)](https://www.passion4fm.com/mastering-day-one-on-football-manager/) : presse, match interne, profil des supporters, vision du club à cinq ans, fins de contrat, tactique à créer, règles d'inscription ; le rapport de l'adjoint compare l'équipe au championnat.
- [Reprendre un club (FM Scout)](https://www.fmscout.com/a-managing-a-new-club-football-manager-guide.html) : finances, profondeur par poste, jeunes, recrutement, staff, installations.
- [Dix premières choses (site officiel FM26)](https://www.footballmanager.com/the-dugout/first-10-things-do-fm26) : attentes du conseil, délégation, équilibre de l'effectif.
- Non vérifié : hiérarchie du vestiaire et réunion de prise de contact (page du manuel inaccessible).
À garder : chaque mail vient d'une personne et mène à un écran. À éviter : tout le premier jour, en texte.

## 3. Les mails et leur calendrier
J = jour d'arrivée. Jamais la veille ni le jour d'un match (report au lendemain). Deux nouveaux par jour au plus.
| Jour long / court | Type | Qui écrit | Contenu vrai | Bouton | Ne pas redire |
| --- | --- | --- | --- | --- | --- |
| J0 / J0 | `arrivee_club` | Président | stade, ville, palmarès, objectif, ambition, budget, caisse | Club | le déficit couvert |
| J0 / J0 | `arrivee_effectif` | Gabi | XV type, rang de chaque ligne, patron, jeune, poste à renforcer | Effectif | le nombre de contrats |
| J1 / J1 | `arrivee_vestiaire` | Capitaine | cadres, jeunes qui poussent, moral, mécontents | Vestiaire | – |
| J1 / J3 | `arrivee_accueil` | Presse et supporters | humeur, trois attentes, ta réputation | Revue de presse | la conférence |
| J2 / J2 | `arrivee_promesse` | Président | trois engagements ; **seul mail à répondre** | – | les promesses chiffrées de la presse |
| J3 / J3 | `arrivee_predecesseur` | Lettre non signée dans le tiroir | trois conseils : un joueur, un match, une ligne | Calendrier | Gabi (autre joueur si possible) |
| J4 / J5 | `arrivee_visite` | Intendant | stade, ville, installations, infirmerie, centre | Club | le total des jeunes |
| J5 / – | `arrivee_contrats` | Directeur sportif | gros salaires, cadres à prolonger, pistes libres | Recrutement | « N contrats expirent » |
| J6 / J2 | `arrivee_sante` | Médecin et préparateur | condition, blessés, fragiles, anciens | Infirmerie | les bulletins de blessure |
| J7 / – | `arrivee_centre` | Responsable du centre | trois jeunes à voir | Formation | effectif du centre, cracks déjà cités |
| J8 / – | `arrivee_saison` | Analyste | saison passée si connue, trois prochains, voisins | Classements | le plan adverse |
| J9 / J8 | `arrivee_legende` | Un ancien, raconté par l'intendant | nom, matchs, époque (`legendesClub`) | Histoire | – |
| J32 | `arrivee_bilan` | Président | parole tenue ou non, avant / après | Club | – |

**Ne pas noyer.** Seuls J0 et la promesse retiennent « Continuer ». Les autres : `sansArret: true` dans `club-mail.json` **et** ajout à `NON_BLOQUANTS` de `regle_courrier.gd` (le mécanisme existe déjà pour `depart_suivi`). Chaque fiche se lit en dix secondes : mot de 130 signes au plus.

**Version courte** : arrivée une fois le championnat commencé. Sinon version longue.

**Ton selon le club** (4 tournures au moins par situation, une seule retenue, dans cet ordre) : retour dans un ancien club (`managerMobility.history`), relégué, promu, caisse « fragile » ou en dette, club riche ou mécène, bas de tableau, ordinaire. Retour : la visite dit ce qui a changé, la légende peut être un joueur entraîné ici.

## 4. Promesse
Trois choix ; +2 si tenue, −2 sinon, affiché avant de choisir. Sans réponse en 7 jours : rien, aucun malus.
1. **Voir les cadres** : un tête-à-tête avec les trois nommés → moral.
2. **Lancer un jeune** : un joueur du centre entre en jeu, amical compris → supporters (`fanTrust`).
3. Mutations ouvertes : **garder nos trois meilleurs** (aucun départ signé) → confiance. Mutations fermées : **gagner le prochain match à domicile** → confiance (sinon le choix serait gratuit).
Jugée à trente jours ; si aucun match n'a été joué, le lendemain du premier. Nouveau club avant l'échéance : promesse effacée, sans effet. Joueur nommé blessé longue durée ou parti avant le choix : retiré de la liste.

## 5. Contrat de données (A → B et C)
Chaque mail est un `club_mail` ordinaire (`id, type, date, expediteur, sujet, corps, ecran, categorie, status, reponses`) avec en plus **`arrivee`**, photographie figée à l'envoi. `corps` contient toujours le même message en texte (recherche, repli si la fiche manque). Exemples JSON complets, un par type : **`/home/claude/ag/arrivee-exemples.json`** (copie `docs/etude-arrivee-exemples.json`). Données réelles, sauf les textes et le résultat de `arrivee_bilan`, posé à la main.
- Personne du staff : `{id, name, age, appearanceId}`. Président et directeur sportif : `{id, nom}`.
- Joueur : `joueur` = id. **À ajouter par A partout où il y a un `joueur`** : `nom, poste, age` (le prototype ne les a pas partout), pour rester lisible s'il quitte le club. Jamais de niveau ni de potentiel dans les données : l'écran pose la lettre habituelle, « ? » si non observé.
- Toute valeur inconnue = `null`, l'écran retire la tuile.

| Type | Champs de `arrivee` |
| --- | --- |
| `arrivee_club` | `accroche, mot, stade{nom,places}, fonde, president, rang\|null, clubs, objectif{rang}, cap{court,annee}, palmares{texte,detail}, supporters{abonnes,detail}, transferts, proprietaire, sante{etiquette,libelle,caisse}` |
| `arrivee_effectif` | `mot, lignes[8]{nom,rang,clubs}, xv[15]{numero,joueur}, noms[3]{titre,joueur\|null,nom,poste,age,detail}` |
| `arrivee_vestiaire` | `capitaine, mot, cadres[≤5]{joueur,detail,alerte}, relais[≤5]` (les jeunes qui poussent)`, moral, moralCause, mecontents, mecontentsDetail, cadresFin, cadresFinDetail` |
| `arrivee_visite` | `guide, mot, stade, ville, installations, blesses, jeunes` (à remplacer par `responsableCentre`) |
| `arrivee_promesse` | `president, mot, options[3]{id,titre,mesure,joueurs[≤3],tenue,rompue}` ; `reponses[3]` mêmes `id` |
| `arrivee_bilan` | `president, choix, tenue, detail[], effet{jauge,valeur}, avant{rang,moral,confiance}, apres{…}` |
| `arrivee_contrats` | `directeur, masse, effectif{occupees,max}, fins{n,joueurs[≤4]{joueur,salaire}}, salaires[3], besoins[2], libres[3]{joueur,poste,age}` |
| `arrivee_sante` | `medecin, preparateur, condition, blesses[]{joueur,semaines}, fragiles[3]{joueur,fragilite}, anciens[]` |
| `arrivee_centre` | `responsable, total, pepites[3]{joueur,poste,age}, installations` |
| `arrivee_saison` | `analyste, passee\|null, prochains[3]{date,domicile,club,nom,rang}, voisins[2]{club,nom,rang,points}` |
| `arrivee_accueil` | `humeur, attentes[3], abonnes, reputation, journal\|null` |
| `arrivee_predecesseur` | `auteur` (null : le jeu ne connaît pas son nom, ne pas en inventer)`, conseils[3]{genre: joueur\|match\|ligne, …}` |
| `arrivee_legende` | `legende{nom,matchs,periode,poste}, autres[3]` |

## 6. Lots
**A. Moteur (gros)** : `native/engine/courrier-arrivee.cjs` + `.json`, état `S.arriveeClub {version, club, saison, jour, version longue/courte, envoyes, promesse}`. Créé à la nouvelle carrière et au changement de club (été : `managerMobilityOnSeasonStart` ; en saison : `installer` de `renvoi-manager.cjs`), sélectionneur qui reprend un club compris. Marque de journal `arriveeClub`. Pièges :
- `clubMail.observe` ne fait rien pendant l'été et `deposer` prend la mauvaise date : déposer avec `CDPreseason.pending(s)?.today`, comme `deposerFenetrePromu` ;
- `stops` lit la date du monde : vérifier l'arrêt des mails de J0 l'été ;
- aucun tirage (`hash` seulement) ; rang des lignes = moyenne des 1 à 3 meilleurs par poste dans chaque club (calcul du prototype, `scripts/etude-arrivee.cjs`, `donnees`) ;
- capitaine = `captain(F)` de `club-mail.cjs`, le même que dans ses autres lettres ;
- carrière déjà en cours : rien avant le prochain changement de club.
Tests : les quatre cas, calendrier, report autour des matchs, trois promesses tenues et rompues, rechargement identique, puis courrier-classe, courrier-types, club-mail, journal-marques, reprise-journal-barrage-japon.

**B. Président, visite, légende, promesse, bilan (moyen)** et **C. Effectif, vestiaire, contrats, santé, centre, saison, accueil, prédécesseur (gros)** : partir de `reception_arrivee.gd` du prototype (cinq fiches déjà dessinées, une ligne d'appel dans `reception_lettre.gd`). Pour éviter les conflits : outils communs dans `reception_arrivee.gd`, fiches de B dans `reception_arrivee_club.gd`, de C dans `reception_arrivee_groupe.gd`. B et C travaillent avec le fichier d'exemples sans attendre A.
Reste à soigner : en 1280×720 le mot du président et la cause du moral touchent le bas de leur carte ; bouton principal à passer en doré ; joueurs et clubs cliquables ; 2560×1440 pas encore regardé.
