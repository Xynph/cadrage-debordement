# Coup d'envoi figé du rejeu sans incident en première ligne

Provenance : moteur `bb703c230` (main du 3 décembre 2026), base fictive du jeu,
profil vide. Le harnais crée une carrière Monde au club 0, avance jusqu'au
premier match du manager, puis s'arrête juste après le coup d'envoi.
Le test `match-rejeu-sans-incident-frontrow.cjs` rejoue ce direct sur trois
graines et compare chaque minute aux empreintes de `bb703c230`.

`coup-envoi.json.gz` contient l'état de la carrière à cet instant, avec deux
changements :

- toute personne (joueur, staff, dirigeant, agent, arbitre, journaliste) porte
  un nom neutre, `Joueur n` ou `Personne n`, jusque dans les textes ;
- les parties de l'état que le match ne lit pas sont retirées. Seuls restent le
  direct, les deux clubs de l'affiche, leurs entraîneurs et le catalogue du Monde.
  Avec ou sans ces parties, `bb703c230` donne les mêmes empreintes sur les graines
  202, 303, 808, 404 et 505.

Depuis la racine du dépôt, avec une copie locale de `bb703c230`, exécuter en
série les deux commandes suivantes (remplacer `<base>` par son dossier).

```text
node --max-old-space-size=1500 scripts/regenerer-coup-envoi-frontrow.cjs "<base>"
node --max-old-space-size=1500 tests/match-rejeu-sans-incident-frontrow.cjs
```
