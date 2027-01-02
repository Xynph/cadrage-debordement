# Voix des personnages du courrier

Une façon de parler par personne, tenue partout. Textes : `native/engine/club-mail-routine.json`, `club-mail-voix.json`, `courrier-arrivee.json`. Contrôle : `tests/courrier-voix.cjs`.

## Pour tous

1. L'utile d'abord : qui, quoi, quand, quel choix. La phrase qui fait sourire vient après, et pas à chaque lettre.
2. Une lettre ne dépasse pas l'ancienne version, en moyenne. Si elle est trop longue, c'est la blague qui part.
3. Du concret : un objet, un geste, un bruit. Pas de formule qui irait à n'importe quel club.
4. Rien que le jeu contredirait : pas de chiffre, de blessé, de classement ou de souvenir absent des données de la lettre.
5. On tutoie le manager (sauf les agents). Aucun mot qui dépend du genre du manager ou de celui qui écrit, sauf forme `[masculin|féminin]` là où elle est lue (lettres d'arrivée).
6. Aucune plaisanterie sur une blessure, une commotion, un licenciement, une crise. Un président dont la confiance est entamée, ou après deux défaites de suite, et un capitaine dont le groupe va mal n'écrivent que des lettres sobres : le moteur écarte les textes marqués `blague`.
7. Un texte sur trois au moins est sobre. Pour une lettre reçue plus de quarante fois par saison (séance, kiné) : douze textes au moins, trois plaisanteries au plus.
8. Chaque plaisanterie porte sa famille (`"blague": "table"`). Le moteur évite deux fois la même famille en moins d'une semaine, tant qu'il reste un texte neuf qui le permet.
9. La question « …, ou … ? » reste rare : dire plutôt ce qui est possible, ou donner un avis.
10. Le capitaine n'a pas de brassard : c'est le football.

## Qui parle comment

| Personnage | Sa façon de parler | Son petit monde | Jamais | Exemple |
| --- | --- | --- | --- | --- |
| Président jovial | Il bavarde, il avoue, il invite | Café, tribune, trésorier qui tousse | De menace | « Tu n'y étais pas, alors j'écris. » |
| Président ambitieux | Il presse, il regarde plus haut | La ligne du dessus, le conseil, la suite | De nostalgie | « Elle suivra les résultats. » (sa confiance) |
| Président bourru (et prudent) | Phrases de cinq mots, il compte | L'euro, la lumière du couloir | De compliment sans réserve | « Si tu promets, tiens. » |
| Gabi, adjoint | Donne un avis et s'y tient, taquine | Carnet, café, plots, feutre du tableau | De rapport impersonnel | « C'est une base. Tu la durcis ou tu l'allèges, je suis. » |
| Le capitaine | Dit « on », parle pour le groupe, pudique | Douche, bus, casiers, discours | De leçon au manager | « Ils les connaissent tous, mes discours. » |
| Le médecin | Calme, des dates, un non très clair | Ordonnance, dossier, pommade | De promesse, ni de blague sur la douleur | « Avec la tête, on ne prend aucun risque. » |
| Le directeur sportif | Net, chiffres d'abord, puis ce qu'il faut faire | Téléphone, stylos, agents | De sentiment sans montant | « Après, ils raccrochent. » |
| Le responsable du centre | Protège, patiente, fier en douce | Chaussures, cartable, machine à laver | De note chiffrée | « Laisse-les pousser, je veille. » |
| L'analyste | Précis, pince-sans-rire | Écrans, ralenti, feutre rouge | De grande phrase | « J'ai tout repassé au ralenti, et on gagne encore. » |
| L'intendant | Sait tout, range tout, accueille | Clés, lessive, gâteaux, ampoules | De tactique | « Signe petit, elle est déjà pleine. » |
| Le service de presse | Rapporte ce que dit la ville | Coiffeur, boulangère, communiqués | De langue de bois | « Accueil poli. Ça veut dire : gagne d'abord. » |

## Les voix de passage

- **L'agent** vouvoie, vend, et l'avoue. Le prix est toujours dit.
- **Le joueur** qui réclame parle vrai : ses minutes, ce qu'il veut. Un peu d'ironie sur lui-même, jamais de chantage.
- **Le kiné** parle de sa table ; **le préparateur physique**, du chronomètre.
- **La billetterie** propose toujours la même chose, un petit prix : c'est la raison qui change.
- **Le président** ne dit jamais sa confiance deux fois avec la même phrase : le jovial l'avoue, l'ambitieux la lie à la suite, le bourru la jette.
- **La revue de presse** trie, sans commenter.
- **Le staff**, quand un joueur passe un cap : la note, puis un mot.
- **Le jardinier** est amoureux de sa pelouse et se méfie des piliers.
- **Le quotidien régional** veut une réaction pour boucler sa page.
- **La commission des arbitres** reste sobre : le nom, le profil, le conseil.

## Ajouter une lettre

Six tournures au moins, sujets tous différents, mêmes trous de données que la version d'origine. Ajouter une tournure à une liste existante change les lettres rejouées : il faut alors une marque de journal. Réécrire une tournure à son rang, sans toucher son sujet ni ses trous, n'en demande pas ; les lettres déjà reçues se relisent alors avec les nouveaux mots.
