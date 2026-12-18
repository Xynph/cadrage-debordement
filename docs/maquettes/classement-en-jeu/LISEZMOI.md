# Maquettes « certitudes du classement » sur les vrais écrans (#1837)

Captures 1280 × 720 du vrai jeu (Godot 4.7.2, carrière Monde jetable, division d'accession, journée 29 sur 30,
club Valence Romans Drôme XV). `avant-*.png` : le même écran sans rien changer.

| Image | Écran réel | Proposition |
| --- | --- | --- |
| `A.png` (`avant-A.png`) | Compétitions › Classements | liseré et pastille par ligne : Qualifié, Maintenu, Non qualifié, Relégué |
| `B.png` (`avant-B.png`) | Avant-match | pour les deux clubs : Phase finale et Maintien (Acquis / En jeu), rang et points possibles |
| `C.png` (`avant-C.png`) | Réception › courrier ouvert | article de presse (coupure réelle du courrier) quand un club est fixé |

Rien n'est branché dans le jeu : `outil-jetable/` contient seulement ce qui a servi à produire les images.
Les certitudes viennent du module de la branche de #1837 (`native/engine/classement-certitudes.cjs`).

- `patch-jeu.diff` + `maquette_certitudes.gd` : habillage jetable des écrans, actif seulement avec `CD_MAQUETTE` et
  `CD_MAQUETTE_CERT` (sans ces variables le jeu est inchangé) ; jetons de `charte.gd`, aucun nouvel aplat doré.
- `preparer.cjs` : joue une carrière Monde jusqu'à 2 journées de la fin et écrit export + certitudes
  (`CERT_MODULE=<module de #1837>`), `finir-sidecar.cjs` : ajoute l'article, `capture.sh` : prise de vue via
  `tools/ecrans-filmes/visite.gd`.
