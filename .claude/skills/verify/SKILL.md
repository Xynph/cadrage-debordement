---
name: verify
description: Vérifier un changement de Rugby Legacy 27 avant de passer la PR en prête - choisir les suites d'après les fichiers touchés, lancer le vrai jeu en ligne, essayer de le casser, rendre un verdict preuve à l'appui. À utiliser avant toute mise en prête et après toute correction d'écran ou de moteur.
---

# Vérifier avant de fusionner

But : que la batterie de nuit n'apprenne rien. Une PR prête ne passe que les suites courtes ; ce qui est partagé (coque,
composants, moteur) casse ailleurs, et on ne le voit que le lendemain (24/12/2026 : le plancher de 12 px, 139 fichiers,
une quinzaine de suites d'écran rouges ; un bouton fermé, deux de plus).

## 1. Dire ce qui peut casser

`git diff --name-only origin/main...HEAD`, puis classer :

| Fichier touché | À rejouer en plus des suites modifiées |
| --- | --- |
| Un seul écran (`native/godot/ui/**`) | les suites `tests/godot-*` qui citent ses noms de nœuds (`grep -rl "<NomDuNoeud>" tests`), et `godot-plancher-tous-ecrans-720` |
| Brique partagée (`components.gd`, `primitives.gd`, `shell*.gd`, `charte.gd`, `ferme.gd`, `*_kit.gd`, `petites_pieces.gd`, `pastille_action.gd`) | une suite par écran qui s'en sert, et les trois `godot-plancher-tous-ecrans-*` |
| Moteur (`native/engine/**`, `dist/**`) | les suites `tests/*.cjs` qui citent la fonction ou le champ ; une suite de rejeu (`effets-simules-rejeu-main`, `reprise-base-dettes-monde`, `banc-ancienne-carriere-calendrier`) |
| Règle nouvelle marquée au journal | `journal-marques`, un rejeu, et la marque sur les **deux** lignes de `worker.cjs` (commande et jour différé) ; aucune valeur calculée sous l'ancien drapeau ne doit rester en mémoire |
| Match (`dist/rugby.js`, `match-*.cjs`) | `opposition`, `homme-du-match-postes`, `match-niveau-poste`, `match-consignes-direct` |

## 2. Lancer le vrai jeu

- Godot : `bash ci/en-ligne.sh --ref <branche> --suites "a b c"`, **un seul lancement** avec toutes les suites (un second sur
  la même branche annule le premier ; 80 min au plus, soit une vingtaine de suites).
- Moteur : `node tests/<suite>.cjs` en local, avec les variables du harnais données dans `CLAUDE.md`.
- Changement visible : une capture (`--captures <écran>`) regardée à 1280×720 et à 1920×1080.

## 3. Essayer de le casser

Au moins trois cas parmi ceux que le changement concerne :

- noms très longs (club, joueur, fonction de staff) et listes vides ou pleines ;
- 1280×720, puis retour à 1920×1080 sans relancer le jeu ;
- écran quitté puis rouvert, carrière quittée puis nouvelle création ;
- clic pendant que le moteur répond ; double clic ;
- sélectionneur sans club, manager renvoyé, saison finie, match en cours ;
- partie enregistrée avant le changement, reprise après une coupure ;
- commande refusée : rien ne doit avoir bougé.

## 4. Rendre le verdict

Une suite rouge se corrige par sa cause : ni test désactivé, ni seuil élargi sans mesure écrite. Une attente ne change que
si le jeu a changé exprès ; le dire dans la PR.

Dans la description de la PR :

```
## Vérifié
- Suites : <liste>, run <lien> : <n>/<n> vertes
- Essayé de casser : <cas> → <résultat>
- Non vérifié : <ce qui reste, et pourquoi>
```

« Non vérifié » n'est jamais vide par défaut : écrire « rien » seulement si c'est vrai. Sans ce bloc, la PR reste en brouillon.
