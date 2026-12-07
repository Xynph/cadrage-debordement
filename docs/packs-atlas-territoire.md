# Photos de territoire des packs Monde

Depuis Windows 0.7.6, le registre Monde + Champ reçoit aussi un pack de
présentation `cd-identity-pack-v3`. Les packs v1/v2 et les carrières des
éditions précédentes gardent leur format et leurs contraintes. Le pack v3
n’ajoute aucun champ à une sauvegarde : il projette des images et des crédits
sur la fiche du club piloté, sous l’identifiant déjà utilisé pour ses noms et
son blason.

Dans `clubs`, la clé facultative `photos` contient `city` ou `stadium`.
Chaque photo référence un identifiant déclaré dans `assets` et fournit un
crédit en texte simple. Une photo de stade créée par l’utilisateur peut
omettre ensemble `source` et `license`. Si l’un des deux champs est
présent, les deux adresses HTTPS sont obligatoires. Pour une photo de ville,
les deux adresses HTTPS sont toujours obligatoires.

```json
{
  "id": 30,
  "photos": {
    "stadium": {
      "asset": "atlas-30-stadium",
      "credit": "Vue de l’enceinte · auteur · licence",
      "source": "https://example.org/photo",
      "license": "https://example.org/licence"
    }
  }
}
```

Les images sont bornées à 2 Mio chacune, au moins 320 × 160 et au plus
2 400 px sur chaque côté. Les empreintes, les chemins ZIP, les fichiers
installés et les champs d’attribution sont validés. La limite globale
d’archive et le nombre maximal d’entrées restent ceux des packs Monde.
L’activation ou le retrait ne change ni les identifiants, ni la progression,
ni les résultats. Une photo altérée rend le pack indisponible et la carrière
reste chargeable dans sa présentation de base.

Le jeu de base utilise des illustrations photoréalistes générées pour les stades
et les villes. Leur [provenance](../native/godot/art/territories/provenance.json)
donne les prompts, les empreintes et l’ordre des clubs dans les planches.

Les photos du pack actif prennent la priorité à la création, dans Club →
Territoire et dans les aperçus du Bureau. Club → Territoire affiche les crédits,
ainsi que les pages sources et les licences lorsqu’elles sont fournies. Le ZIP privé Rugby Réel complet fournit les
deux photos pour chacun des 116 clubs. L’ancienne version qui omettait les
30 premiers clubs retrouve leurs photographies dans l’atlas d’archives intégré
uniquement quand Rugby Réel est actif. Une vue d’archive peut précéder des travaux
ou le déménagement d’un club. Les manifestes privés en gardent le détail.

`tests/world-venue-media.cjs` couvre la projection, le retrait, la reprise,
les refus et l’altération d’une photo. Les contrôles Windows utilisent un
pack privé en profil jetable. Aucun média nouveau de ce pack ne fait partie
du dépôt ou de l’exécutable.


## Identités de compétition

Le schéma `cd-identity-pack-v4` conserve les médias de territoire et ajoute le tableau
`competitions`. Chaque entrée utilise l’identifiant d’une compétition de
l’édition et un `name`. Elle peut ajouter un `shortName` pour les commandes
compactes et un `logo` référant un média déclaré dans `assets`. Le lecteur
contrôle les identifiants, les références, les formats et les empreintes.
Les packs précédents utilisent les noms fictifs pour leurs compétitions.

Le nom et le logo suivent la sélection de création et le pack lié à la
carrière. Les calendriers, les résultats et les identifiants de compétition
restent indépendants de ces éléments visuels. Les logos du pack privé
Rugby Réel sont fournis avec le pack local.

### Schéma `cd-identity-pack-v5` : internationales, jeunes, équipe invitée, trophée

Le v5 reprend le v4 et accepte en plus, dans `competitions`, les identifiants
suivants (liste `HORS_CLUBS` de `native/engine/competition-identities.cjs`) :

- internationales : les identifiants sans année de la table `EXTRA`
  (`six-nations`, `rugby-world-cup`, `lions-tour`…), sauf `amical`,
  `test-matches` et `tournee-ete`, qui restent génériques ;
- jeunes : les identifiants de la table `YOUTH` (`u20-six-nations`,
  `fr-crabos`…) ;
- `lions` : l’équipe invitée de la tournée (`TEAMS.lions`) ;
- `trophy` : le trophée des clubs français (`TROPHY`).

Chaque entrée porte `id`, `name`, et au besoin `shortName`, `logo` et
`article` (`"du"`, `"de la"` ou `"de l’"`, avec l’apostrophe ’). L’article est
aussi accepté sur les championnats de clubs.

```json
{ "id": "six-nations", "name": "Joutes des Clochers", "shortName": "Clochers", "article": "de la" }
```

Le nom du pack remplace à l’affichage le nom complet de base, y compris dans
« nom + année ». Les noms courts ne sont pas remplacés dans le texte libre (sauf
celui du trophée, qui n’est pas générique). Un nom de base plus long qui en
contient un renommé (le tournoi U20 d’un tournoi, par exemple) reste intact tant
que le pack ne le renomme pas lui aussi. Avec `article`, les formes « du … »,
« le … » et « au … » (et leurs équivalents féminins ou élidés) sont accordées ;
sans article, seul le nom change. Un texte déjà enregistré dans une sauvegarde
sous un nom plus ancien n’est pas converti.

La sauvegarde et le journal ne reçoivent jamais ces noms. Un jeu antérieur
refuse un pack v5 ; les packs v3 et v4 gardent leur comportement.
`tests/pack-noms-competitions-v5.cjs` couvre le schéma avec des noms inventés.

## Identités de presse

Le jeu de base présente des journalistes et des rédactions propres au jeu. Un
pack peut leur donner d’autres noms avec la rubrique facultative `press`. Elle
est acceptée par les schémas `cd-identity-pack-v1` à `v4`, dans toutes les
éditions : la presse existe dans chaque carrière, alors que les schémas v3 et
v4 sont réservés à l’édition Monde + Champ. Un pack sans rubrique `press` garde
exactement son contenu, son empreinte, son identifiant et son affichage. Un
jeu antérieur refuse un pack qui porte la rubrique (« champ non autorisé »).

```json
"press": {
  "journalists": [{ "id": "presse-0", "name": "Journaliste Test" }],
  "outlets": [{ "id": "redaction-0", "name": "Rédaction Test" }]
}
```

Les identifiants viennent de la banque de presse (`dist/press-question-bank.js`) :
`presse-0` à `presse-9` et `fiction-0` à `fiction-19` pour les journalistes,
`redaction-0` à `redaction-9` pour les rédactions (champ `outletId` de chaque
journaliste). Les dix journalistes `presse-*` écrivent pour `redaction-0` à
`redaction-3`. Un journaliste garde sa rédaction : le pack renomme la
rédaction, pas l’affectation.

Les deux listes sont facultatives, mais la rubrique doit contenir au moins une
entrée. Chaque entrée contient exactement `id` et `name`. Sont refusés : un
identifiant inconnu ou dupliqué, une clé supplémentaire (`source` comprise), un
nom vide, entouré d’espaces ou de plus de 80 caractères, un caractère de
contrôle, `< > [ ] { } \`, une adresse (`https://…`, `www.…`). Le nom reste du
texte : aucun HTML, balisage ou lien n’est interprété. Le manifeste installé
porte `meta.pressIdentityVersion: 1` et la rubrique normalisée ; il est
revalidé à chaque lecture et un pack altéré devient indisponible. L’aperçu
d’import compte les journalistes et les rédactions renommés.

La sauvegarde ne reçoit jamais ces noms. Comme pour les joueurs, les staffs et
les clubs, le pack de la carrière les applique à l’affichage du jeu natif :
questions de conférence, relations, historique et tout texte du modèle qui
cite un journaliste ou une rédaction renommés. Retirer le pack ou
revenir à la présentation de base rétablit les noms du jeu ; le reprendre les
rétablit à nouveau. Une conférence tenue sous le pack archive la signature de
base.

Les archives de conférence gardent la signature écrite le jour de l’échange
(identifiant, nom, rédaction). L’écran présente l’identité actuelle du même
identifiant : la base, ou le pack actif. Une ancienne carrière qui portait les
anciens identifiants est migrée au chargement (table d’empreintes
`legacyJournalistIds`) ; sa signature d’époque reste dans la sauvegarde, sans
réécriture, mais n’est plus affichée. Les déclarations du manager restent
citées mot pour mot. L’import d’un export ancien contrôle désormais son
empreinte avant cette migration, puis enregistre l’empreinte de l’état vérifié.

`tests/press-identity-pack.cjs` couvre le schéma, les refus, le pack sans
rubrique, la bascule pack → base → pack, la reprise, l’altération du pack
installé et l’import d’une ancienne sauvegarde. Le pack Rugby Réel privé fournit
sa rubrique dans son dépôt de données (`pack/journalistes.json`).

## Identités des directions de club (présidents, directeurs sportifs)

Chaque club géré d'une carrière mondiale a une direction (président,
directeur sportif, entraîneur ; voir `docs/effectifs-export-20261112.md`,
section 5). Le jeu de base donne au président et au directeur sportif un nom
inventé, tiré du générateur de noms du staff (`staff-completion.cjs`, culture
de nom selon le pays du club). Un pack peut leur donner leur vrai nom avec la
rubrique facultative `boards`, acceptée dans un `pack.json` de schéma v1 à v4.
Un pack sans rubrique garde exactement son contenu, son empreinte et son
affichage ; un jeu antérieur refuse un pack qui la porte.

```json
"boards": [
  { "id": "pres-0", "name": "Prénom Nom" },
  { "id": "ds-0", "name": "Prénom Nom" },
  { "id": "coach-0", "name": "Prénom Nom" },
  { "id": "coach-12", "name": "Eloën Rivebrise", "portrait": "visage-rivebrise" },
  { "id": "coach-105", "staffId": "world:staff:champ:exemple-invente" }
]
```

- Identifiants : `pres-<club>` (président), `ds-<club>` (directeur sportif) et `coach-<club>` (entraîneur principal),
  où `<club>` est l'identifiant numérique du club dans l'édition du pack
  (`clubs[].id` du registre, le même que pour la rubrique `clubs`). Un club
  inconnu de l'édition est refusé.
- Chaque entrée contient `id` et `name`. En Monde, une entrée `coach-<club>`
  accepte aussi `staffId` à la place de `name`. Remplacer l'identifiant inventé
  de l'exemple par celui d'un membre du registre de ce club, dans la base du pack.
  L'import refuse un membre inconnu ou rattaché à un autre club, deux désignations
  pour le même club ou une entrée contenant à la fois `name` et `staffId`.
  En Monde, `portrait` est facultatif pour un entraîneur désigné par `name`.
  Sa valeur est l’identifiant d’une image déclarée dans `assets` (dans l’exemple,
  `visage-rivebrise`). L’import vérifie le chemin dans l’archive, le format
  PNG, JPEG ou WebP, les dimensions, la taille et l’empreinte comme pour le staff.
  Il refuse un portrait inconnu, un portrait associé à `staffId`, au président
  ou au directeur sportif, et toute autre clé de l’entrée.
  La liste est non vide, avec au plus deux fois le nombre de clubs de l'édition
  pour l'ensemble de la rubrique. En Monde, un pack qui renseigne déjà les 116
  présidents et les 116 directeurs sportifs occupe les 232 places. Chaque
  désignation d'entraîneur doit tenir dans ce même total.
  Mêmes refus que la presse : identifiant inconnu ou
  dupliqué, clé supplémentaire (`source`, `traits`…), nom vide, entouré
  d'espaces ou de plus de 80 caractères, caractère de contrôle,
  `< > [ ] { } \`, adresse (`https://…`, `www.…`).
- Le manifeste installé porte `meta.boardIdentityVersion: 1` et la rubrique
  normalisée, revalidée à chaque lecture.
- La sauvegarde ne reçoit jamais ces noms : le pack actif remplace, à
  l'affichage, le nom inventé de base (nouvelles, profil de direction).
- Seuls les dirigeants de départ sont concernés : un successeur arrivé en cours
  de carrière (`pres-<club>-s<saison>`, `ds-<club>-s<saison>`) garde un nom
  inventé.
- Avec `staffId`, la fiche du titulaire et son portrait sont ceux du membre désigné,
  quels que soient son titre et son niveau. Son nom dans `staff` a priorité.
  Un ancien du registre peut ainsi être désigné et consulté sans créer de contrat.
  Pour une personne extérieure au registre, utiliser `name`. Avec `portrait`,
  le nom dans le rapport adverse ouvre la fiche de l’entraîneur avec son image,
  sans créer de contrat. Avec le nom seul, il s’affiche sans lien vers une fiche.
  Sans entrée `coach-<club>`, la carrière choisit
  son titulaire habituel et le pack peut renommer ce membre ou lui donner un portrait.
  Un changement de titre dans `staff` ne désigne personne.
  Le nom d'un remplaçant nommé au cours de la carrière suit son identité propre.
  Une ancienne annonce de renvoi conserve le nom enregistré si l'historique
  disponible ne permet plus d'identifier le titulaire de départ.
- Les traits (ambition, patience, prudence ; compétence, goût formation,
  préférence nationale, réseau) restent ceux du jeu. Une version 2 de la
  rubrique pourra les préciser par une clé `traits` ; elle est refusée tant
  qu'elle n'est pas définie.

Le dépôt privé `rugby-reel-donnees` porte `pack/directions.json` (format
`rugby-legacy-directions-reelles`, version 1, 116 clubs, `clubId` 0 à 115 de
l'édition mondiale v5), qui n'a pas la forme de la rubrique : un objet par club
avec `president`, `directeurSportif` et `entraineur`, chacun
`{ name, role, source?, date?, cree? }`. Le constructeur du pack le convertit
avec `boardIdentities.fromDirections(fichier)` (`native/engine/board-identities.cjs`) :
`president.name` → `pres-<clubId>`, `directeurSportif.name` → `ds-<clubId>` ;
`role`, `source`, `date`, `cree` et `notes` restent dans le fichier de collecte.
Le convertisseur extrait ces deux postes. Pour désigner aussi l'entraîneur,
ajouter son `staffId` ou son nom à la liste sous `coach-<clubId>`, dans la limite globale ci-dessus. Contrôle du 12
novembre 2026 sur le fichier fusionné : 232 entrées converties, toutes
acceptées par l'édition à 116 clubs, championnats concordants (top14 → elite,
prod2 → accession, autres identiques). `tests/board-identity-pack.cjs` couvre
le schéma, les refus, le nom de base, le remplacement et la conversion (noms
inventés).

## Talents : potentiels relevés et joueurs ajoutés (rubrique `talents`)

Rubrique facultative d'un `pack.json` d'édition Monde (refusée hors Monde),
lue à la création d'une carrière avec ce pack comme pack de création, par
identifiants seulement, comme le niveau réel compilé
(`native/engine/world-niveaux-v2.json`). Sans pack, ou avec un pack qui ne la
porte pas, les effectifs restent exactement ceux du jeu de base.

```json
"talents": {
  "potentials": { "world:prem:123": [6, 92] },
  "added": [
    { "id": "pack:ajout-001", "clubId": 39, "position": "Ailier", "birthYear": 2006,
      "nation": "ENG", "statut": "jeune", "u20": 1, "potential": [8, 92] }
  ]
}
```

- `potentials` : `[hausse, plafond]` (hausse 0 à 10, plafond 40 à 99). Le
  potentiel de départ calculé par le barème monte de `hausse` sans dépasser
  `plafond`, jamais ne baisse ; la note actuelle ne bouge pas. La variation de
  carrière s'applique ensuite, comme pour tous les joueurs.
- `added` : joueurs créés dans l'effectif de départ de leur club (au plus 12 par
  club, 300 en tout). Identifiant `pack:` + 1 à 40 caractères `[a-z0-9-]`,
  poste du jeu (11 postes, « Demi d’ouverture » avec l'apostrophe ’), année de
  naissance (âge = 2026 − année), nation en code à trois lettres facultative
  (fiche du joueur), `statut` (`titulaire`, `rotation`, `reserviste`, `jeune`)
  et `u20` (0 ou 1) qui entrent dans le barème comme pour un joueur de la base,
  `potential` facultatif. Contrat de 2 à 3 saisons, salaire fixé par le barème
  des salaires à la création.
- Nom et portrait d'un joueur ajouté : rubrique `players` du même pack, avec
  son identifiant. La sauvegarde garde un nom inventé (prénom et nom de deux
  coéquipiers), le pack actif le présente.
- Le manifeste installé porte `meta.talentsVersion: 1`, les compteurs
  `talentPotentials` et `talentAdditions`, et la rubrique normalisée,
  revalidée à chaque lecture. `tests/pack-talents.cjs` couvre la rubrique avec
  un pack d'exemple fictif.
